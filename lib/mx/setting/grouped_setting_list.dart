import 'package:PiliPlus/common/widgets/g2_shape_border.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/setting/setting_layout_config.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:material_ui/material_ui.dart';

typedef MxSettingCard = WeekoCard;

class MxSettingRow extends StatelessWidget {
  const MxSettingRow({super.key, required this.type, required this.model});

  final SettingType type;
  final SettingsModel model;

  @override
  Widget build(BuildContext context) => WeekoRowStyle(
    showLeading: false,
    titleBadge: settingNeedsRestart(type, model)
        ? const WeekoInlineBadge('需重启')
        : null,
    child: model.widget,
  );
}

class MxGroupedSettingList extends StatelessWidget {
  const MxGroupedSettingList({
    super.key,
    required this.type,
    required this.groups,
    required this.padding,
    this.highlightKey,
  });

  final SettingType type;
  final List<MxSettingGroup> groups;
  final EdgeInsets padding;
  final String? highlightKey;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: padding,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: WeekoStyle.sectionSpacing,
          children: [
            for (final group in groups) _buildGroup(context, group),
          ],
        ),
      ),
    ),
  );

  Widget _buildGroup(BuildContext context, MxSettingGroup group) {
    final keys = [for (final item in group.items) settingKey(type, item)];
    final target = keys.indexOf(highlightKey ?? '');
    final rows = [
      for (final (index, item) in group.items.indexed)
        if (index == target)
          MxSettingHighlight(
            child: MxSettingRow(type: type, model: item),
          )
        else
          MxSettingRow(type: type, model: item),
    ];
    if (group.spec.isAdvanced) {
      final colors = ColorScheme.of(context);
      final theme = Theme.of(context);
      return WeekoCard(
        child: ListTileTheme.merge(
          contentPadding: WeekoStyle.rowPadding,
          subtitleTextStyle: theme.textTheme.bodySmall!.copyWith(
            color: colors.onSurfaceVariant,
          ),
          child: ExpansionTile(
            key: ValueKey((group.spec.title, target)),
            title: Text(group.spec.title, style: theme.textTheme.titleSmall),
            subtitle: Text(
              '展开查看 ${rows.length} 项进阶设置',
              style: theme.textTheme.bodySmall!.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            tilePadding: WeekoStyle.rowPadding,
            shape: const Border(),
            collapsedShape: const Border(),
            initiallyExpanded: target >= 0,
            children: rows,
          ),
        ),
      );
    }
    return WeekoSection(
      title: group.spec.title,
      child: Column(crossAxisAlignment: .stretch, children: rows),
    );
  }
}

/// Retains each page's existing control and scrolls the matching row into view.
class MxSettingHighlight extends StatefulWidget {
  const MxSettingHighlight({super.key, required this.child});

  final Widget child;

  @override
  State<MxSettingHighlight> createState() => _MxSettingHighlightState();
}

class _MxSettingHighlightState extends State<MxSettingHighlight> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, alignment: .12);
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = ColorScheme.of(context).primary;
    Widget surface(double strength, Widget? child) => Material(
      type: .canvas,
      color: accent.withValues(alpha: .14 * strength),
      animationDuration: Duration.zero,
      shape: const G2ShapeBorder(radius: WeekoStyle.controlRadius),
      child: child,
    );
    return Semantics(
      label: '已定位',
      child: MediaQuery.disableAnimationsOf(context)
          ? surface(1, widget.child)
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: const Duration(milliseconds: 1800),
              curve: Curves.easeInOut,
              builder: (context, strength, child) => surface(strength, child),
              child: widget.child,
            ),
    );
  }
}

Widget mxSettingTarget(String? highlightKey, String key, Widget child) =>
    highlightKey == key ? MxSettingHighlight(child: child) : child;

String? mxSettingRouteTarget(BuildContext context) {
  final arguments = ModalRoute.of(context)?.settings.arguments;
  return arguments is String ? arguments : null;
}

class MxSettingLocationList extends StatelessWidget {
  const MxSettingLocationList({
    super.key,
    required this.padding,
    required this.children,
    required this.highlightKey,
  });

  final EdgeInsetsGeometry padding;
  final List<Widget> children;
  final String? highlightKey;

  @override
  Widget build(BuildContext context) {
    final key = highlightKey;
    if (key == null) return ListView(padding: padding, children: children);
    return SingleChildScrollView(
      padding: padding,
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          for (final child in children)
            if (child.key == ValueKey(key))
              MxSettingHighlight(child: child)
            else
              child,
        ],
      ),
    );
  }
}
