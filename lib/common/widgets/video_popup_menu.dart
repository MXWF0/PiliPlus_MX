import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/home_video_menu_action.dart';
import 'package:PiliPlus/models/home/rcmd/result.dart';
import 'package:PiliPlus/models/model_video.dart';
import 'package:PiliPlus/models_new/space/space_archive/item.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/mx_popover_menu.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/pages/common/common_intro_controller.dart';
import 'package:PiliPlus/pages/search/widgets/search_text.dart';
import 'package:PiliPlus/pages/video/ai_conclusion/view.dart';
import 'package:PiliPlus/pages/video/download_panel/view.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/share_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class _VideoCustomAction {
  final String title;
  final Widget icon;
  final VoidCallback onTap;
  final bool destructive;
  const _VideoCustomAction(
    this.title,
    this.icon,
    this.onTap, {
    this.destructive = false,
  });
}

class VideoPopupMenu extends StatelessWidget {
  final double? iconSize;
  final double menuItemHeight;
  final BaseSimpleVideoItemModel videoItem;
  final VoidCallback? onRemove;
  final bool isHomeFeed;

  const VideoPopupMenu({
    super.key,
    required this.iconSize,
    required this.videoItem,
    this.onRemove,
    this.isHomeFeed = false,
    this.menuItemHeight = 38,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (isHomeFeed) MxConfigScope.watch(context, .feeds);
    final enabled = isHomeFeed
        ? Pref.homeVideoMenuActions
        : HomeVideoMenuAction.values;
    final item = videoItem;
    final bvid = item.bvid;
    final cid = item.cid;
    final mid = item.owner.mid;
    final ownerName = item.owner.name?.trim();
    final blockName = (ownerName != null && ownerName.isNotEmpty)
        ? ownerName
        : '该 UP 主';
    final available = <HomeVideoMenuAction?, _VideoCustomAction>{
      if (bvid != null && bvid.isNotEmpty) ...{
        if (isHomeFeed && enabled.contains(HomeVideoMenuAction.copyLink))
          HomeVideoMenuAction.copyLink: _VideoCustomAction(
            HomeVideoMenuAction.copyLink.label,
            const Icon(Icons.link),
            () => Utils.copyText('https://www.bilibili.com/video/$bvid'),
          ),
        if (enabled.contains(HomeVideoMenuAction.watchLater) &&
            Accounts.main.isLogin)
          HomeVideoMenuAction.watchLater: _VideoCustomAction(
            isHomeFeed ? HomeVideoMenuAction.watchLater.label : '稍后再看',
            const Icon(MdiIcons.clockTimeEightOutline),
            () => UserHttp.toViewLater(bvid: bvid),
          ),
        if (isHomeFeed &&
            enabled.contains(HomeVideoMenuAction.favorite) &&
            Accounts.main.isLogin)
          HomeVideoMenuAction.favorite: _VideoCustomAction(
            HomeVideoMenuAction.favorite.label,
            const Icon(Icons.star_border),
            () {
              final aid = switch (item) {
                BaseVideoItemModel(:final aid?) when aid > 0 => aid,
                _
                    when IdUtils.bvRegexExact.hasMatch(bvid) &&
                        bvid.codeUnits
                            .skip(3)
                            .every(IdUtils.invData.containsKey) =>
                  IdUtils.bv2av(bvid),
                _ => null,
              };
              if (aid == null) {
                SmartDialog.showToast('无法识别视频');
                return;
              }
              PageUtils.showFavBottomSheet(
                context: context,
                ctr: _HomeVideoFavorite(aid),
              );
            },
          ),
        if (isHomeFeed && enabled.contains(HomeVideoMenuAction.share))
          HomeVideoMenuAction.share: _VideoCustomAction(
            HomeVideoMenuAction.share.label,
            const Icon(Icons.share_outlined),
            () => ShareUtils.shareText(
              '${item.title} '
              '${ownerName == null || ownerName.isEmpty ? '' : 'UP主: $ownerName - '}'
              'https://www.bilibili.com/video/$bvid',
            ),
          ),
        if (isHomeFeed && enabled.contains(HomeVideoMenuAction.download))
          HomeVideoMenuAction.download: _VideoCustomAction(
            HomeVideoMenuAction.download.label,
            const Icon(Icons.download_outlined),
            () => DownloadPanel.fromHome(context, bvid),
          ),
        if (enabled.contains(HomeVideoMenuAction.aiSummary) &&
            cid != null &&
            Pref.enableAi)
          HomeVideoMenuAction.aiSummary: _VideoCustomAction(
            'AI总结',
            const Icon(CustomIcons.ai_circle),
            () async {
              final res = await UgcIntroController.getAiConclusion(
                bvid,
                cid,
                mid,
              );
              if (res != null && context.mounted) {
                showDialog(
                  context: context,
                  builder: (context) => Dialog(
                    child: Padding(
                      padding: const .symmetric(vertical: 14),
                      child: AiConclusionPanel.buildContent(
                        context,
                        Theme.of(context),
                        res,
                        tap: false,
                      ),
                    ),
                  ),
                );
              }
            },
          ),
      },
      if (videoItem is! SpaceArchiveItem) ...{
        if (!isHomeFeed && mid != null && mid > 0)
          null: _VideoCustomAction(
            '访问主页',
            const Icon(MdiIcons.accountCircleOutline),
            () => Get.toNamed('/member?mid=$mid'),
          ),
        if (enabled.contains(HomeVideoMenuAction.dislike) &&
            (item is RcmdVideoItemAppModel || bvid != null && bvid.isNotEmpty))
          HomeVideoMenuAction.dislike: _VideoCustomAction(
            '不感兴趣',
            const Icon(MdiIcons.thumbDownOutline),
            () {
              final rcmd = Accounts.get(.recommend);
              if (rcmd.accessKey == null || rcmd.accessKey == "") {
                SmartDialog.showToast(
                  rcmd.isLogin ? '请退出账号后重新登录' : '账号未登录',
                );
                return;
              }
              if (item is RcmdVideoItemAppModel) {
                final id = item.param;
                final target = item.goto;
                if (id == null || target == null || target.isEmpty) {
                  SmartDialog.showToast('无法识别视频');
                  return;
                }
                final tp = item.threePoint;
                if (tp == null) {
                  SmartDialog.showToast("未能获取threePoint");
                  return;
                }
                if (tp.dislikeReasons == null && tp.feedbacks == null) {
                  SmartDialog.showToast(
                    "未能获取dislikeReasons或feedbacks",
                  );
                  return;
                }
                Widget actionButton(
                  BuildContext dialogContext,
                  Reason? r,
                  Reason? f,
                ) {
                  return SearchText(
                    text: r?.name ?? f?.name ?? '未知',
                    onTap: (_) async {
                      Navigator.of(dialogContext).pop();
                      SmartDialog.showLoading(msg: '正在提交');
                      final res = await VideoHttp.feedDislike(
                        reasonId: r?.id,
                        feedbackId: f?.id,
                        id: id,
                        goto: target,
                      );
                      SmartDialog.dismiss();
                      if (res.isSuccess) {
                        SmartDialog.showToast(
                          r?.toast ?? f?.toast ?? '已提交反馈',
                        );
                        if (context.mounted) onRemove?.call();
                      } else {
                        res.toast();
                      }
                    },
                  );
                }

                showDialog(
                  context: context,
                  builder: (dialogContext) {
                    return WeekoDialog(
                      title: const Text('不感兴趣'),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: .min,
                          crossAxisAlignment: .start,
                          children: [
                            if (tp.dislikeReasons != null) ...[
                              Text(
                                '我不想看',
                                style: WeekoStyle.sectionTitle(
                                  dialogContext,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8.0,
                                runSpacing: 8.0,
                                children: tp.dislikeReasons!
                                    .map(
                                      (reason) => actionButton(
                                        dialogContext,
                                        reason,
                                        null,
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                            if (tp.dislikeReasons != null &&
                                tp.feedbacks != null)
                              const SizedBox(height: 16),
                            if (tp.feedbacks != null) ...[
                              Text(
                                '反馈',
                                style: WeekoStyle.sectionTitle(
                                  dialogContext,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8.0,
                                runSpacing: 8.0,
                                children: tp.feedbacks!
                                    .map(
                                      (feedback) => actionButton(
                                        dialogContext,
                                        null,
                                        feedback,
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                      actions: WeekoActionRow(
                        cancelLabel: '取消',
                        confirmLabel: '撤销反馈',
                        onCancel: () => Navigator.of(dialogContext).pop(),
                        onConfirm: () async {
                          Navigator.of(dialogContext).pop();
                          SmartDialog.showLoading(msg: '正在提交');
                          final res = await VideoHttp.feedDislikeCancel(
                            id: id,
                            goto: target,
                          );
                          SmartDialog.dismiss();
                          SmartDialog.showToast(
                            res.isSuccess ? '成功' : res.toString(),
                          );
                        },
                      ),
                    );
                  },
                );
              } else if (bvid != null) {
                showDialog(
                  context: context,
                  builder: (dialogContext) => WeekoDialog(
                    title: const Text('不感兴趣'),
                    content: const Text(
                      'Web 端暂不支持精细反馈，可选择直接点踩或撤销。',
                    ),
                    actions: WeekoActionRow(
                      cancelLabel: '撤销点踩',
                      confirmLabel: '点踩',
                      onCancel: () async {
                        Navigator.of(dialogContext).pop();
                        SmartDialog.showLoading(msg: '正在提交');
                        final res = await VideoHttp.dislikeVideo(
                          bvid: bvid,
                          type: false,
                        );
                        SmartDialog.dismiss();
                        SmartDialog.showToast(
                          res.isSuccess ? '取消踩' : res.toString(),
                        );
                      },
                      onConfirm: () async {
                        Navigator.of(dialogContext).pop();
                        SmartDialog.showLoading(msg: '正在提交');
                        final res = await VideoHttp.dislikeVideo(
                          bvid: bvid,
                          type: true,
                        );
                        SmartDialog.dismiss();
                        if (res.isSuccess) {
                          SmartDialog.showToast('点踩成功');
                          if (context.mounted) onRemove?.call();
                        } else {
                          res.toast();
                        }
                      },
                    ),
                  ),
                );
              }
            },
          ),
        if (mid != null &&
            mid > 0 &&
            enabled.contains(HomeVideoMenuAction.block))
          HomeVideoMenuAction.block: _VideoCustomAction(
            '拉黑：$blockName',
            const Icon(MdiIcons.cancel),
            destructive: true,
            () => showDialog(
              context: context,
              builder: (dialogContext) {
                final colors = ColorScheme.of(dialogContext);
                return WeekoDialog(
                  title: const Text('拉黑 UP 主'),
                  content: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    children: [
                      Text(
                        '确定拉黑 $blockName（$mid）？\n被账号拉黑后可在「隐私设置 - 黑名单管理」中解除。',
                      ),
                      const SizedBox(height: 14),
                      Material(
                        color: colors.surfaceContainerHighest.withValues(
                          alpha: .55,
                        ),
                        shape: const G2ShapeBorder(
                          radius: WeekoStyle.controlRadius,
                        ),
                        clipBehavior: .antiAlias,
                        child: ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          leading: Icon(
                            Icons.visibility_off_outlined,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                          title: const Text('仅本地屏蔽'),
                          subtitle: const Text(
                            '仅在本地隐藏其内容，不写入账号黑名单',
                          ),
                          onTap: () {
                            Navigator.of(dialogContext).pop();
                            Pref.setBlackMid(mid);
                            if (context.mounted) onRemove?.call();
                          },
                        ),
                      ),
                    ],
                  ),
                  actions: WeekoActionRow(
                    cancelLabel: '取消',
                    confirmLabel: '确认拉黑',
                    destructive: true,
                    onCancel: () => Navigator.of(dialogContext).pop(),
                    onConfirm: () async {
                      Navigator.of(dialogContext).pop();
                      final res = await VideoHttp.relationMod(
                        mid: mid,
                        act: 5,
                        reSrc: 11,
                      );
                      if (res.isSuccess) {
                        if (context.mounted) onRemove?.call();
                      } else {
                        res.toast();
                      }
                    },
                  ),
                );
              },
            ),
          ),
      },
    };
    final actions = isHomeFeed
        ? [for (final action in enabled) ?available[action]]
        : available.values.toList();
    if (actions.isEmpty) {
      return const SizedBox.shrink();
    }
    return Builder(
      builder: (btnContext) => IconButton(
        padding: EdgeInsets.zero,
        icon: Icon(
          Icons.more_vert_outlined,
          color: colorScheme.outline,
          size: iconSize,
        ),
        onPressed: () {
          final anchor = mxAnchorFromContext(btnContext);
          showMxPopoverMenu<int>(
            context: btnContext,
            anchor: anchor,
            minWidth: 148,
            maxWidth: 216,
            itemHeight: menuItemHeight,
            itemPadding: const EdgeInsets.symmetric(horizontal: 14),
            dismissOnScroll: true,
            items: [
              for (var i = 0; i < actions.length; i++)
                MxMenuOption<int>(
                  value: i,
                  label: actions[i].title,
                  leading: actions[i].icon,
                  destructive: actions[i].destructive,
                  child: Text(
                    actions[i].title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
            ],
          ).then((index) {
            if (index != null && btnContext.mounted && context.mounted) {
              actions[index].onTap();
            }
          });
        },
      ),
    );
  }
}

class _HomeVideoFavorite with FavMixin {
  _HomeVideoFavorite(this.aid);

  final int aid;

  @override
  final RxBool hasFav = false.obs;

  @override
  (Object, int) get getFavRidType => (aid, 2);

  @override
  void updateFavCount(int count) {}
}
