import 'package:PiliPlus/mx/design/mx_progressive_app_bar.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:material_ui/material_ui.dart';

class MxOrderPage extends StatelessWidget {
  const MxOrderPage({
    super.key,
    required this.title,
    required this.actionLabel,
    required this.onSave,
    required this.body,
    this.onReset,
  });

  final String title;
  final String actionLabel;
  final VoidCallback? onSave;
  final VoidCallback? onReset;
  final Widget Function(EdgeInsets padding) body;

  @override
  Widget build(BuildContext context) {
    final safeArea = MediaQuery.viewPaddingOf(context);
    return MxProgressiveScaffold(
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [
        MxToolbarActions(
          children: [
            if (onReset != null)
              TextButton(
                onPressed: onReset,
                style: WeekoStyle.actionStyle(context),
                child: const Text('重置'),
              ),
            TextButton(
              onPressed: onSave,
              style: WeekoStyle.actionStyle(context),
              child: Text(actionLabel),
            ),
          ],
        ),
      ],
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: body(
            EdgeInsets.fromLTRB(
              safeArea.left + WeekoStyle.pageInset,
              MxProgressiveScaffold.topInsetOf(context) + 8,
              safeArea.right + WeekoStyle.pageInset,
              safeArea.bottom + WeekoStyle.pageInset,
            ),
          ),
        ),
      ),
    );
  }
}

class MxOrderHint extends StatelessWidget {
  const MxOrderHint({super.key, this.detail});

  final String? detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
    child: Text(
      [
        ?detail,
        '长按右侧把手拖动，轻点可上移或下移',
      ].join('\n'),
      style: Theme.of(context).textTheme.bodySmall!.copyWith(
        color: ColorScheme.of(context).onSurfaceVariant,
      ),
    ),
  );
}

class MxOrderList extends StatelessWidget {
  const MxOrderList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.onReorderItem,
    this.padding = EdgeInsets.zero,
    this.physics,
    this.header = const MxOrderHint(),
    this.footer,
    this.firstMovableIndex = 0,
    this.reorderEnabled = true,
    this.shrinkWrap = false,
    this.onReorderStart,
    this.onReorderEnd,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ReorderCallback onReorderItem;
  final EdgeInsets padding;
  final ScrollPhysics? physics;
  final Widget header;
  final Widget? footer;
  final int firstMovableIndex;
  final bool reorderEnabled;
  final bool shrinkWrap;
  final ValueChanged<int>? onReorderStart;
  final ValueChanged<int>? onReorderEnd;

  @override
  Widget build(BuildContext context) => ReorderableListView.builder(
    buildDefaultDragHandles: false,
    onReorderItem: (oldIndex, newIndex) {
      if (oldIndex >= firstMovableIndex && newIndex >= firstMovableIndex) {
        onReorderItem(oldIndex, newIndex);
      }
    },
    onReorderStart: onReorderStart,
    onReorderEnd: onReorderEnd,
    padding: padding,
    physics: physics,
    header: header,
    footer: footer,
    shrinkWrap: shrinkWrap,
    primary: false,
    itemCount: itemCount,
    proxyDecorator: (child, _, animation) => AnimatedBuilder(
      animation: animation,
      builder: (context, row) => Material(
        color: Colors.transparent,
        elevation: MediaQuery.disableAnimationsOf(context)
            ? 0
            : 4 * animation.value,
        borderRadius: BorderRadius.circular(WeekoStyle.smallCardRadius),
        child: row,
      ),
      child: child,
    ),
    itemBuilder: (context, index) {
      final child = itemBuilder(context, index);
      assert(child.key != null, 'Ordering rows need a stable key.');
      final fixed = index < firstMovableIndex;
      final canMove = reorderEnabled && itemCount - firstMovableIndex > 1;
      final colors = ColorScheme.of(context);
      return Padding(
        key: child.key,
        padding: const EdgeInsets.only(bottom: 8),
        child: WeekoCard(
          radius: WeekoStyle.smallCardRadius,
          child: Row(
            children: [
              Expanded(child: child),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: fixed
                    ? Tooltip(
                        message: '固定位置',
                        child: SizedBox.square(
                          dimension: WeekoStyle.minActionHeight,
                          child: Icon(
                            Icons.lock_outline,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ReorderableDelayedDragStartListener(
                        index: index,
                        enabled: canMove,
                        child: TooltipTheme(
                          data: const TooltipThemeData(
                            triggerMode: TooltipTriggerMode.manual,
                          ),
                          child: PopupMenuButton<int>(
                            tooltip: '调整顺序',
                            shape: WeekoStyle.dialogShape,
                            enabled: canMove,
                            onSelected: (next) => onReorderItem(index, next),
                            itemBuilder: (context) => [
                              if (index > firstMovableIndex)
                                PopupMenuItem(
                                  value: index - 1,
                                  child: const Text('上移'),
                                ),
                              if (index < itemCount - 1)
                                PopupMenuItem(
                                  value: index + 1,
                                  child: const Text('下移'),
                                ),
                            ],
                            child: SizedBox.square(
                              dimension: WeekoStyle.minActionHeight,
                              child: Icon(
                                Icons.drag_indicator_rounded,
                                color: canMove
                                    ? colors.onSurfaceVariant
                                    : colors.onSurface.withValues(alpha: .38),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
