import 'package:PiliPlus/common/skeleton/whisper_item.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/grpc/bilibili/app/im/v1.pb.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_popover_menu.dart';
import 'package:PiliPlus/mx/design/mx_press_motion.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/pages/whisper/controller.dart';
import 'package:PiliPlus/pages/whisper/widgets/item.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/extension/three_dot_ext.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class WhisperPage extends StatefulWidget {
  const WhisperPage({super.key});

  @override
  State<WhisperPage> createState() => _WhisperPageState();
}

class _WhisperPageState extends State<WhisperPage> {
  final _controller = Get.put(WhisperController());
  Animation<double>? _entry;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = ModalRoute.of(context)?.animation;
    _entry?.removeStatusListener(_finishEntry);
    _entry =
        animation != null &&
            animation.status == AnimationStatus.forward &&
            !MediaQuery.disableAnimationsOf(context)
        ? animation
        : null;
    _entry?.addStatusListener(_finishEntry);
  }

  void _finishEntry(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _entry!.removeStatusListener(_finishEntry);
    setState(() => _entry = null);
  }

  @override
  void dispose() {
    _entry?.removeStatusListener(_finishEntry);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padding = MediaQuery.viewPaddingOf(context);
    return MxProgressiveScaffold(
      title: const Text('消息'),
      actions: [
        Obx(() {
          final outsideItem = _controller.outsideItem.value;
          final threeDotItems = _controller.threeDotItems.value;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 14),
            child: MxCapsuleIsland(
              children: [
                MxIslandAction(
                  tooltip: '新增粉丝',
                  onPressed: () => Get.toNamed(
                    '/webview',
                    parameters: {
                      'url':
                          'https://www.bilibili.com/h5/follow/newFans?navhide=1&${ThemeUtils.themeUrl(theme.isDark)}',
                    },
                  ),
                  icon: const Icon(Icons.account_circle_outlined),
                ),
                if (_entry == null &&
                    outsideItem != null &&
                    outsideItem.isNotEmpty)
                  for (final e in outsideItem)
                    MxIslandAction(
                      tooltip: e.hasTitle() ? e.title : null,
                      onPressed: () => e.type.action(
                        context: context,
                        controller: _controller,
                        item: e,
                      ),
                      icon: e.type.icon,
                    ),
                if (_entry == null &&
                    threeDotItems != null &&
                    threeDotItems.isNotEmpty)
                  Builder(
                    builder: (btnContext) => MxIslandAction(
                      tooltip: MaterialLocalizations.of(btnContext)
                          .showMenuTooltip,
                      icon: const Icon(Icons.more_vert),
                      onPressed: () {
                        showMxPopoverMenu<int>(
                          context: btnContext,
                          anchor: mxAnchorFromContext(btnContext),
                          items: [
                            for (var i = 0; i < threeDotItems.length; i++)
                              MxMenuOption(
                                value: i,
                                label: threeDotItems[i].title,
                                leading: threeDotItems[i].type.icon,
                                onTap: () => threeDotItems[i].type.action(
                                  context: context,
                                  controller: _controller,
                                  item: threeDotItems[i],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        }),
      ],
      body: refreshIndicator(
        onRefresh: _controller.onRefresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.only(
                top: MxProgressiveScaffold.topInsetOf(context),
              ),
            ),
            _buildTopItems(padding),
            SliverPadding(
              padding: EdgeInsets.only(bottom: padding.bottom + 100),
              // Requests run in parallel with entry. Keep avatar decoding and
              // the first list layout out of the slide, even on a fast response.
              sliver: _entry == null
                  ? Obx(() => _buildBody(_controller.loadingState.value))
                  : const WhisperItemSkeleton(shimmer: false),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(LoadingState<List<Session>?> loadingState) {
    switch (loadingState) {
      case Loading():
        return const WhisperItemSkeleton();
      case Success(:final response):
        if (response != null && response.isNotEmpty) {
          final divider = Divider(
            indent: 72,
            endIndent: 20,
            height: 0,
            color: Colors.grey.withValues(alpha: 0.1),
          );
          return SliverList.separated(
            itemCount: response.length,
            itemBuilder: (context, index) {
              if (index == response.length - 1) {
                _controller.onLoadMore();
              }
              final item = response[index];
              return WhisperSessionItem(
                item: item,
                onSetTop: (isTop, id) =>
                    _controller.onSetTop(item, index, isTop, id),
                onSetMute: (isMuted, talkerUid) =>
                    _controller.onSetMute(item, isMuted, talkerUid),
                onRemove: (talkerId) => _controller.onRemove(index, talkerId),
              );
            },
            separatorBuilder: (context, index) => divider,
          );
        }
        return HttpError(onReload: _controller.onReload);
      case Error(:final errMsg):
        return HttpError(
          errMsg: errMsg,
          onReload: _controller.onReload,
        );
    }
  }

  Widget _buildTopItems(EdgeInsets padding) {
    return SliverPadding(
      padding: EdgeInsets.only(left: padding.left, right: padding.right),
      sliver: SliverToBoxAdapter(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(_controller.msgFeedTopItems.length, (index) {
            final item = _controller.msgFeedTopItems[index];
            return Expanded(
              child: MxPressMotion(
                child: InkWell(
                  borderRadius: const BorderRadius.all(Radius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Obx(
                          () {
                            final count = _controller.unreadCounts[index];
                            return Badge(
                              isLabelVisible: count > 0,
                              label: Text(" $count "),
                              alignment: Alignment.topRight,
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: MxIslandSurface(
                                  shape: const CircleBorder(),
                                  child: Icon(
                                    item.icon,
                                    size: 20,
                                    color: ColorScheme.of(context).onSurface,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.name,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  onTap: () {
                    if (!item.enabled) {
                      SmartDialog.showToast('已禁用');
                      return;
                    }
                    _controller.unreadCounts[index] = 0;
                    Get.toNamed(item.route);
                  },
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
