import 'package:PiliPlus/common/widgets/advanced_materials.dart';
import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/player/fullscreen_control_preview.dart';
import 'package:PiliPlus/mx/player/fullscreen_panel_config.dart';
import 'package:PiliPlus/plugin/pl_player/models/bottom_control_type.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showFullscreenPanel(
  BuildContext context, {
  bool inPlayer = false,
}) async {
  const panel = FullscreenPanelEditor();
  if (inPlayer) {
    await PageUtils.showVideoBottomSheet(
      context,
      maxWidth: 780,
      landscapeWidthFactor: .96,
      child: Builder(
        builder: (context) => Theme(
          data: AdvancedMaterials.playerTheme(
            Theme.of(context),
            enabled: AdvancedMaterials.isEnabled(context),
          ),
          child: panel,
        ),
      ),
    );
  } else {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxWidth: 620,
        maxHeight: MediaQuery.sizeOf(context).height * .94,
      ),
      builder: (_) => panel,
    );
  }
}

class FullscreenPanelEditor extends StatefulWidget {
  const FullscreenPanelEditor({super.key});

  @override
  State<FullscreenPanelEditor> createState() => _FullscreenPanelEditorState();
}

class _FullscreenPanelEditorState extends State<FullscreenPanelEditor> {
  late var _bottom = FullscreenPanelConfig.bottom;
  late var _positions = FullscreenControlPositions.current;
  late var _quick = FullscreenPanelConfig.quick;
  BottomControlType? _selected;
  bool _editingQuick = false;
  bool _saving = false;

  void _place(
    BottomControlType control,
    FullscreenControlPosition position,
    BottomControlType? before,
  ) {
    setState(() {
      _bottom
        ..setVisible(control, true)
        ..insertBefore(control, before);
      _positions.move(control, position);
      _selected = null;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await GStorage.setting.putAll({
        SettingBoxKey.fullscreenBottomControls: _bottom.encode(),
        SettingBoxKey.showFsScreenshotBtn: _bottom.isVisible(.screenshot),
        SettingBoxKey.fullscreenControlPositions: _positions.encode(),
        SettingBoxKey.fullscreenQuickActions: _quick.encode(),
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    MxConfigBus.instance.notifyKey(SettingBoxKey.fullscreenBottomControls);
    if (mounted) Navigator.of(context).pop();
  }

  void _hide(BottomControlType control) => setState(() {
    _bottom.setVisible(control, false);
    _selected = null;
  });

  @override
  Widget build(BuildContext context) {
    final preview = FullscreenControlPreview(
      config: _bottom,
      positions: _positions,
      selected: _selected,
      onSelect: (control) => setState(
        () => _selected = _selected == control ? null : control,
      ),
      onPlace: _place,
    );
    final hidden = _bottom
        .order(BottomControlType.values)
        .where((type) => !_bottom.isVisible(type));
    final tray = DragTarget<BottomControlType>(
      onWillAcceptWithDetails: (details) => _bottom.isVisible(details.data),
      onAcceptWithDetails: (details) => _hide(details.data),
      builder: (context, candidates, _) => Material(
        color: candidates.isEmpty
            ? Colors.transparent
            : ColorScheme.of(context).primaryContainer,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    candidates.isNotEmpty ? '松手隐藏' : '已隐藏',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                if (_selected case final item? when _bottom.isVisible(item))
                  TextButton(
                    onPressed: () => _hide(item),
                    child: const Text('隐藏'),
                  )
                else
                  TextButton(
                    onPressed: () => setState(() {
                      _bottom = FullscreenPanelConfig.defaultBottom;
                      _positions = FullscreenControlPositions.decode(null);
                      _selected = null;
                    }),
                    child: const Text('恢复默认'),
                  ),
              ],
            ),
            Wrap(
              children: [
                for (final control in hidden)
                  FullscreenControlToken(
                    control: control,
                    selected: _selected == control,
                    onTap: () => setState(() {
                      _selected = _selected == control ? null : control;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _selected == null
                  ? '长按拖动排序，拖到此处隐藏。也可点选控件，再点目标位置。'
                  : '已选 ${_selected!.label}，点区域放入或点按钮插入。',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
    return PopScope(
      canPop: !_saving,
      child: Align(
        alignment: MediaQuery.isPortraitOf(context) ? .bottomCenter : .center,
        heightFactor: 1,
        child: WeekoSheetSurface(
          expand: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              mainAxisSize: .min,
              children: [
                Row(
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('取消'),
                    ),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          children: [
                            for (final quick in [false, true])
                              TextButton(
                                onPressed: () =>
                                    setState(() => _editingQuick = quick),
                                style: TextButton.styleFrom(
                                  backgroundColor: quick == _editingQuick
                                      ? ColorScheme.of(context)
                                            .secondaryContainer
                                      : null,
                                  foregroundColor: quick == _editingQuick
                                      ? ColorScheme.of(context)
                                            .onSecondaryContainer
                                      : ColorScheme.of(context)
                                            .onSurfaceVariant,
                                ),
                                child: Text(quick ? '快捷项' : '控件布局'),
                              ),
                          ],
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _saving ? null : _save,
                      child: const Text('完成编辑'),
                    ),
                  ],
                ),
                Flexible(
                  child: _editingQuick
                      ? ListView(
                          shrinkWrap: true,
                          children: [
                            _quickActions(),
                            TextButton(
                              onPressed: () => setState(
                                () =>
                                    _quick = FullscreenPanelConfig.defaultQuick,
                              ),
                              child: const Text('恢复默认'),
                            ),
                          ],
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth >= 580;
                            return SingleChildScrollView(
                              padding: const EdgeInsets.only(
                                top: 6,
                                bottom: 12,
                              ),
                              child: wide
                                  ? Row(
                                      crossAxisAlignment: .start,
                                      spacing: 12,
                                      children: [
                                        Expanded(child: preview),
                                        SizedBox(width: 164, child: tray),
                                      ],
                                    )
                                  : Column(children: [preview, tray]),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickActions() {
    final items = _quick.order(
      FullscreenQuickAction.values.where(
        (value) => value.supported(desktop: PlatformUtils.isDesktop),
      ),
    );
    return WeekoSection(
      title: '更多设置中的快捷项',
      child: Column(
        children: [
          for (final (index, item) in items.indexed)
            ListTile(
              title: Text(item.label),
              trailing: Row(
                mainAxisSize: .min,
                children: [
                  IconButton(
                    tooltip: '上移${item.label}',
                    onPressed: index == 0
                        ? null
                        : () => setState(
                            () => _quick.swap(item, items[index - 1]),
                          ),
                    icon: const Icon(Icons.keyboard_arrow_up),
                  ),
                  IconButton(
                    tooltip: '下移${item.label}',
                    onPressed: index + 1 == items.length
                        ? null
                        : () => setState(
                            () => _quick.swap(item, items[index + 1]),
                          ),
                    icon: const Icon(Icons.keyboard_arrow_down),
                  ),
                  Switch(
                    value: _quick.isVisible(item),
                    onChanged: (value) =>
                        setState(() => _quick.setVisible(item, value)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class FullscreenSendDanmaku extends StatelessWidget {
  const FullscreenSendDanmaku({
    super.key,
    required this.available,
    required this.onTap,
  });

  final bool available;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!available) return const SizedBox.shrink();
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        minimumSize: const Size(48, 40),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        tapTargetSize: .shrinkWrap,
      ),
      onPressed: onTap,
      child: const Text('发弹幕', style: TextStyle(fontSize: 12)),
    );
  }
}
