import 'package:PiliPlus/common/widgets/player_bar.dart';
import 'package:PiliPlus/mx/player/fullscreen_panel_config.dart';
import 'package:PiliPlus/plugin/pl_player/models/bottom_control_type.dart';
import 'package:material_ui/material_ui.dart';

Widget fullscreenControlRow(
  Iterable<BottomControlType> left,
  Iterable<BottomControlType> right,
  Widget Function(BottomControlType) buildButton,
) => PlayerBar(
  left: Row(mainAxisSize: .min, children: left.map(buildButton).toList()),
  right: Row(mainAxisSize: .min, children: right.map(buildButton).toList()),
);

class FullscreenControlPreview extends StatelessWidget {
  const FullscreenControlPreview({
    super.key,
    required this.config,
    required this.positions,
    required this.selected,
    required this.onSelect,
    required this.onPlace,
  });

  final FullscreenPanelConfig<BottomControlType> config;
  final FullscreenControlPositions positions;
  final BottomControlType? selected;
  final ValueChanged<BottomControlType> onSelect;
  final void Function(
    BottomControlType,
    FullscreenControlPosition,
    BottomControlType?,
  )
  onPlace;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff334452), Color(0xff151922)],
      ),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 6,
        children: [
          Row(
            spacing: 4,
            children: [
              const Icon(Icons.arrow_back, size: 16, color: Colors.white),
              const Expanded(
                flex: 2,
                child: Text(
                  '视频标题',
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
              Expanded(flex: 5, child: _zone(.topRight)),
              const Icon(Icons.more_vert, size: 16, color: Colors.white),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              const Expanded(
                child: LinearProgressIndicator(value: .38, minHeight: 2),
              ),
              const Text(
                '右侧',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
              if (positions.positionOf(.screenshot) == .sideRight &&
                  config.isVisible(.screenshot))
                FullscreenControlToken(
                  control: .screenshot,
                  selected: selected == .screenshot,
                  onTap: () => onSelect(.screenshot),
                )
              else
                DragTarget<BottomControlType>(
                  key: const ValueKey(FullscreenControlPosition.sideRight),
                  onWillAcceptWithDetails: (details) =>
                      details.data == .screenshot,
                  onAcceptWithDetails: (_) =>
                      onPlace(.screenshot, .sideRight, null),
                  builder: (context, candidates, _) => SizedBox(
                    width: 68,
                    height: 56,
                    child: IconButton(
                      tooltip: '将截帧放回右侧',
                      color: Colors.white,
                      disabledColor: candidates.isEmpty
                          ? Colors.white38
                          : Colors.white,
                      style: IconButton.styleFrom(
                        backgroundColor: candidates.isEmpty
                            ? Colors.white10
                            : Colors.white30,
                      ),
                      onPressed: selected == .screenshot
                          ? () => onPlace(.screenshot, .sideRight, null)
                          : null,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 20),
                    ),
                  ),
                ),
            ],
          ),
          _pair(.bottomLeft, .bottomRight),
        ],
      ),
    ),
  );

  Widget _pair(
    FullscreenControlPosition left,
    FullscreenControlPosition right,
  ) => Row(
    crossAxisAlignment: .start,
    spacing: 6,
    children: [
      Expanded(child: _zone(left)),
      Expanded(child: _zone(right)),
    ],
  );

  Widget _zone(FullscreenControlPosition position) {
    final controls = config.visibleAt(positions, position).toList();
    final reverse = position == .topRight;
    return DragTarget<BottomControlType>(
      key: ValueKey(position),
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onPlace(details.data, position, null),
      builder: (context, candidates, _) {
        final colors = ColorScheme.of(context);
        void append() => onPlace(selected!, position, null);
        return Material(
          color: candidates.isEmpty ? Colors.white10 : Colors.white24,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: candidates.isEmpty ? Colors.white24 : colors.primary,
            ),
          ),
          child: InkWell(
            onTap: selected == null ? null : append,
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 3, 8, 0),
                  child: Text(
                    position.label,
                    textAlign: reverse ? .right : .left,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
                SizedBox(
                  height: 56,
                  child: controls.isEmpty
                      ? const Center(
                          child: Text(
                            '放入控件',
                            style: TextStyle(color: Colors.white70),
                          ),
                        )
                      : ListView(
                          scrollDirection: Axis.horizontal,
                          reverse: reverse,
                          children: [
                            for (final control in controls)
                              DragTarget<BottomControlType>(
                                onWillAcceptWithDetails: (_) => true,
                                onAcceptWithDetails: (details) =>
                                    onPlace(details.data, position, control),
                                builder: (context, inserting, _) => Stack(
                                  children: [
                                    FullscreenControlToken(
                                      control: control,
                                      selected: selected == control,
                                      onTap: () {
                                        if (selected case final item?
                                            when item != control) {
                                          onPlace(item, position, control);
                                        } else {
                                          onSelect(control);
                                        }
                                      },
                                    ),
                                    if (inserting.any(
                                      (item) => item != control,
                                    ))
                                      Positioned(
                                        left: reverse ? null : 0,
                                        right: reverse ? 0 : null,
                                        top: 6,
                                        bottom: 6,
                                        width: 3,
                                        child: ColoredBox(
                                          key: const ValueKey(
                                            'fullscreen-insertion',
                                          ),
                                          color: colors.primary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            IconButton(
                              tooltip: '放到${position.label}末尾',
                              color: Colors.white,
                              disabledColor: Colors.white38,
                              onPressed: selected == null ? null : append,
                              icon: const Icon(Icons.add, size: 18),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class FullscreenControlToken extends StatelessWidget {
  const FullscreenControlToken({
    super.key,
    required this.control,
    required this.selected,
    required this.onTap,
  });

  final BottomControlType control;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final icon = switch (control) {
      .playOrPause => Icons.play_arrow_rounded,
      .time => Icons.access_time_rounded,
      .pre => Icons.skip_previous_rounded,
      .next => Icons.skip_next_rounded,
      .episode => Icons.playlist_play_rounded,
      .fit => Icons.aspect_ratio_rounded,
      .subtitle => Icons.subtitles_outlined,
      .speed => Icons.speed_rounded,
      .fullscreen => Icons.fullscreen_exit_rounded,
      .viewPoints => Icons.view_timeline_outlined,
      .superResolution => Icons.auto_awesome_outlined,
      .dmChart => Icons.show_chart_rounded,
      .qa => Icons.hd_outlined,
      .aiTranslate => Icons.translate_rounded,
      .screenshot => Icons.photo_camera_outlined,
      .sendDanmaku => Icons.edit_note_rounded,
    };
    final foreground = selected ? colors.onPrimaryContainer : Colors.white;
    final token = Material(
      color: selected ? colors.primaryContainer : const Color(0xff34434a),
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: SizedBox(
          width: 62,
          height: 50,
          child: Column(
            mainAxisAlignment: .center,
            spacing: 2,
            children: [
              Icon(icon, size: 21, color: foreground),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  control.label,
                  style: TextStyle(color: foreground, fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(3),
      child: LongPressDraggable<BottomControlType>(
        key: ValueKey('preview-${control.name}'),
        data: control,
        feedback: token,
        childWhenDragging: Opacity(opacity: .35, child: token),
        child: token,
      ),
    );
  }
}
