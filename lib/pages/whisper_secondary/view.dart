import 'package:PiliPlus/common/skeleton/whisper_item.dart';
import 'package:PiliPlus/common/sliver_single_child_delegate.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/grpc/bilibili/app/im/v1.pb.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/mx/design/mx_floating_island.dart';
import 'package:PiliPlus/mx/design/mx_popover_menu.dart';
import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/pages/whisper/widgets/item.dart';
import 'package:PiliPlus/pages/whisper_secondary/controller.dart';
import 'package:PiliPlus/utils/extension/three_dot_ext.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class WhisperSecPage extends StatefulWidget {
  const WhisperSecPage({
    super.key,
    required this.name,
    required this.sessionPageType,
  });

  final String name;
  final SessionPageType sessionPageType;

  @override
  State<WhisperSecPage> createState() => _WhisperSecPageState();
}

class _WhisperSecPageState extends State<WhisperSecPage> {
  late final WhisperSecController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(
      WhisperSecController(sessionPageType: widget.sessionPageType),
      tag: widget.sessionPageType.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MxProgressiveScaffold(
      title: Text(widget.name),
      actions: [
        Obx(() {
          final threeDotItems = _controller.threeDotItems.value;
          if (threeDotItems != null && threeDotItems.isNotEmpty) {
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Builder(
                builder: (buttonContext) => MxCircleIsland(
                  tooltip: MaterialLocalizations.of(buttonContext)
                      .showMenuTooltip,
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => showMxPopoverMenu<int>(
                    context: buttonContext,
                    anchor: mxAnchorFromContext(buttonContext),
                    items: [
                      for (final (index, item) in threeDotItems.indexed)
                        MxMenuOption(
                          value: index,
                          label: item.title,
                          leading: item.type.icon,
                          onTap: () => item.type.action(
                            context: context,
                            controller: _controller,
                            item: item,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }
          return const SizedBox.shrink();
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
                bottom: MediaQuery.viewPaddingOf(context).bottom + 100,
              ),
              sliver: Obx(() => _buildBody(_controller.loadingState.value)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(LoadingState<List<Session>?> loadingState) {
    switch (loadingState) {
      case Loading():
        return const SliverPrototypeExtentList(
          prototypeItem: WhisperItemSkeleton(),
          delegate: SliverSingleChildDelegate(
            count: 12,
            child: WhisperItemSkeleton(),
          ),
        );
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
                onSetTop: (isTop, talkerId) =>
                    _controller.onSetTop(item, index, isTop, talkerId),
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
}
