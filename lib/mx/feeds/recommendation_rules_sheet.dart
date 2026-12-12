import 'dart:async';
import 'dart:convert';

import 'package:PiliPlus/mx/config/config_bus.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:PiliPlus/mx/feeds/recommendation_rules.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/widgets/switch_item.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showRecommendationRules(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: const FractionallySizedBox(
          heightFactor: .91,
          child: WeekoSheetSurface(child: _RecommendationRulesEditor()),
        ),
      ),
    );

enum _Threshold {
  views('minViews', '最低播放量', '次', [50, 100, 500, 1000]),
  seconds('minSeconds', '最短视频时长', '秒', [15, 30, 60, 120]),
  ratio('minLikeRatio', '最低点赞率', '%', [1, 2, 3, 4], '需要同时有点赞数与播放量'),
  likes('minLikes', '最低点赞数', '次', [20, 50, 100, 500], '仅 Web 和桌面推荐生效'),
  days('maxAgeDays', '最近发布', '天内', [7, 30, 90, 365], '仅 Web 和桌面推荐生效，至少 7 天');

  const _Threshold(this.key, this.label, this.unit, this.presets, [this.note]);
  final String key, label, unit;
  final List<int> presets;
  final String? note;
}

enum _RuleText {
  title('titles', '标题关键词', '正则用 /…/ 包裹'),
  zone('zones', '分区关键词', 'App 推荐、热门与分区生效，支持正则'),
  uploader('uploaders', 'UP 主昵称或 UID', '匹配完整昵称或 UID');

  const _RuleText(this.key, this.label, this.note);
  final String key, label, note;
}

const _scopeOptions = [
  ('exemptFollowed', '保留已关注用户的推荐', '首页推荐中豁免筛选条件'),
  ('hidePortrait', '过滤竖屏视频', '仅 App 推荐生效'),
  ('applyToRelated', '筛选详情页相关视频', '使用播放量、点赞率、时长和标题条件'),
];
const _displayOptions = [
  ('showShortcut', '在首页显示筛选入口', null),
  ('warnWhenStrict', '提示筛选条件过严', null),
];
final _rulesRevision = MxConfigBus.instance.revision(.recommendationRules);

Future<void> _saveRules(Map<String, Object> updates) => GStorage.putSetting(
  SettingBoxKey.personalRecommendationRules,
  {...Pref.recommendationRules.encode(), ...updates},
);

Future<void> _copyRuleTexts(Map<String, Object> values) async {
  await Clipboard.setData(
    ClipboardData(
      text: const JsonEncoder.withIndent('  ').convert({
        for (final field in _RuleText.values) field.key: values[field.key],
        'ruleNotes': values['ruleNotes'],
      }),
    ),
  );
  SmartDialog.showToast('已复制筛选规则');
}

Future<Map<String, Object>?> _pasteRuleTexts() async {
  final data = await Clipboard.getData(Clipboard.kTextPlain);
  try {
    final content = jsonDecode(data?.text ?? '');
    if (content is! Map ||
        !_RuleText.values.any((field) => content.containsKey(field.key))) {
      throw const FormatException('剪贴板中没有筛选规则');
    }
    final rules = RecommendationRules.decode(content).encode();
    return {
      for (final field in _RuleText.values)
        if (content.containsKey(field.key)) field.key: rules[field.key]!,
      'ruleNotes': rules['ruleNotes']!,
    };
  } on FormatException {
    SmartDialog.showToast('无法导入，请粘贴从本页面复制的规则');
    return null;
  }
}

Map<String, Object> _mergeImportedNotes(
  Map<String, Object> current,
  Map<String, Object> imported,
) {
  final notes = current['ruleNotes']! as Map<String, Map<String, String>>;
  final importedNotes =
      imported['ruleNotes']! as Map<String, Map<String, String>>;
  return {
    ...imported,
    'ruleNotes': {
      ...notes,
      for (final field in _RuleText.values)
        if (imported.containsKey(field.key))
          field.key: importedNotes[field.key] ?? const <String, String>{},
    },
  };
}

class _RuleList extends StatelessWidget {
  const _RuleList({
    required this.type,
    required this.values,
    required this.onChanged,
  });

  final _RuleText type;
  final Map<String, Object> values;
  final Future<void> Function(Map<String, Object>) onChanged;

  List<String> get _rules => values[type.key]! as List<String>;
  Map<String, Map<String, String>> get _notes =>
      values['ruleNotes']! as Map<String, Map<String, String>>;
  Map<String, String> get _fieldNotes => _notes[type.key] ?? const {};

  Future<void> _edit(BuildContext context, [int? index]) async {
    final oldRule = index == null ? '' : _rules[index];
    final form = GlobalKey<FormState>();
    var rule = oldRule;
    var note = _fieldNotes[oldRule] ?? '';
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (dialogContext) {
        void save() {
          if (form.currentState!.validate()) {
            Navigator.of(dialogContext).pop((rule.trim(), note.trim()));
          }
        }

        return AlertDialog(
          title: Text('${index == null ? '新增' : '编辑'}${type.label}'),
          content: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: .min,
                spacing: 12,
                children: [
                  TextFormField(
                    autofocus: true,
                    initialValue: rule,
                    textInputAction: .next,
                    decoration: InputDecoration(labelText: type.label),
                    onChanged: (value) => rule = value,
                    validator: (value) {
                      final entered = value!.trim();
                      if (entered.isEmpty) return '请输入规则';
                      if (entered != oldRule && _rules.contains(entered)) {
                        return '这条规则已存在';
                      }
                      if (type != .uploader) {
                        try {
                          RecommendationRules.validatePatterns([entered]);
                        } on FormatException catch (error) {
                          return error.message;
                        }
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    initialValue: note,
                    textInputAction: .done,
                    decoration: const InputDecoration(labelText: '备注（选填）'),
                    onChanged: (value) => note = value,
                    onFieldSubmitted: (_) => save(),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: Navigator.of(dialogContext).pop,
              child: const Text('取消'),
            ),
            FilledButton(onPressed: save, child: const Text('保存')),
          ],
        );
      },
    );
    if (result == null || !context.mounted) return;
    final (newRule, newNote) = result;
    final rules = [..._rules];
    if (index == null) {
      rules.add(newRule);
    } else {
      rules[index] = newRule;
    }
    await onChanged({
      type.key: rules,
      'ruleNotes': {
        ..._notes,
        type.key: {
          for (final entry in _fieldNotes.entries)
            if (entry.key != oldRule) entry.key: entry.value,
          if (newNote.isNotEmpty) newRule: newNote,
        },
      },
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                type.label,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton.icon(
              onPressed: () => _edit(context),
              icon: const Icon(Icons.add),
              label: const Text('新增'),
            ),
          ],
        ),
        Text(type.note, style: Theme.of(context).textTheme.bodySmall),
        if (_rules.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('暂无规则'),
          ),
        for (final (index, rule) in _rules.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Text('${index + 1}'),
            title: Text(rule),
            subtitle: switch (_fieldNotes[rule]) {
              final note? => Text(note),
              null => null,
            },
            trailing: Row(
              mainAxisSize: .min,
              children: [
                IconButton(
                  tooltip: '编辑规则',
                  onPressed: () => _edit(context, index),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                IconButton(
                  tooltip: '删除规则',
                  onPressed: () => onChanged({
                    type.key: [..._rules]..removeAt(index),
                    'ruleNotes': {
                      ..._notes,
                      type.key: {..._fieldNotes}..remove(rule),
                    },
                  }),
                  icon: const Icon(Icons.delete_outline, size: 20),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

List<SettingsModel> get recommendationFilterSettings => [
  for (final field in _Threshold.values)
    WidgetSettingModel(
      title: field.label,
      subtitle: field.note,
      builder: (_) => _InlineRecommendationInput(field),
    ),
  for (final field in _RuleText.values)
    WidgetSettingModel(
      title: field.label,
      subtitle: field.note,
      builder: (_) => ListenableBuilder(
        listenable: _rulesRevision,
        builder: (_, _) => _RuleList(
          type: field,
          values: Pref.recommendationRules.encode(),
          onChanged: _saveRules,
        ),
      ),
    ),
  WidgetSettingModel(
    title: '导入与导出规则',
    builder: (context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: _ruleClipboardActions(
        paste: () async {
          final values = await _pasteRuleTexts();
          if (values == null) return;
          await _saveRules(
            _mergeImportedNotes(Pref.recommendationRules.encode(), values),
          );
          SmartDialog.showToast('已导入并应用筛选规则');
        },
        copy: () => _copyRuleTexts(Pref.recommendationRules.encode()),
      ),
    ),
  ),
  for (final (key, label, note) in [..._scopeOptions, ..._displayOptions])
    WidgetSettingModel(
      title: label,
      subtitle: note,
      builder: (_) => ListenableBuilder(
        listenable: _rulesRevision,
        builder: (_, _) => SettingsSwitchRow(
          title: label,
          subtitle: note,
          value: Pref.recommendationRules.encode()[key]! as bool,
          onChanged: (value) => _saveRules({key: value}),
        ),
      ),
    ),
];

final _fullWidthDigits = RegExp('[０-９]');
final _digits = RegExp(r'^[0-9]{1,10}$');

int? _parseThreshold(String text) {
  final normalized = text.trim().replaceAllMapped(
    _fullWidthDigits,
    (match) => String.fromCharCode(match[0]!.codeUnitAt(0) - 0xfee0),
  );
  if (normalized.isEmpty) return 0;
  return _digits.hasMatch(normalized) ? int.parse(normalized) : null;
}

Widget _thresholdInput(
  _Threshold field,
  TextEditingController controller, {
  required Key key,
  required ValueChanged<int> onPreset,
  FocusNode? focus,
  VoidCallback? onAdvance,
  ValueChanged<String>? onSubmit,
}) => TextFormField(
  key: key,
  controller: controller,
  focusNode: focus,
  keyboardType: TextInputType.number,
  textInputAction: onAdvance == null ? .done : .next,
  onEditingComplete: onAdvance,
  onFieldSubmitted: onSubmit,
  onTapOutside: focus == null ? null : (_) => focus.unfocus(),
  autovalidateMode: .onUnfocus,
  decoration: InputDecoration(
    border: const OutlineInputBorder(),
    labelText: field.label,
    floatingLabelBehavior: .always,
    hintText: '不限',
    suffixText: field.unit,
    helperText: field.note,
    helperMaxLines: 2,
    suffixIcon: PopupMenuButton<int>(
      tooltip: '${field.label}常用值',
      icon: const Icon(Icons.arrow_drop_down),
      onSelected: onPreset,
      itemBuilder: (_) => [
        const PopupMenuItem(value: 0, child: Text('不限')),
        for (final value in field.presets)
          PopupMenuItem(value: value, child: Text('$value ${field.unit}')),
      ],
    ),
  ),
  validator: (input) {
    final value = _parseThreshold(input!);
    if (value == null) return '请输入最多 10 位的整数';
    if (field == .days && value != 0 && (value < 7 || value > 36500)) {
      return '请输入 7 至 36500 天';
    }
    return null;
  },
);

Widget _ruleClipboardActions({
  required VoidCallback paste,
  required VoidCallback copy,
}) => Wrap(
  spacing: 8,
  children: [
    TextButton.icon(
      onPressed: paste,
      icon: const Icon(Icons.content_paste_outlined),
      label: const Text('粘贴导入'),
    ),
    TextButton.icon(
      onPressed: copy,
      icon: const Icon(Icons.copy_outlined),
      label: const Text('复制导出'),
    ),
  ],
);

class _InlineRecommendationInput extends StatefulWidget {
  const _InlineRecommendationInput(this.threshold);

  final _Threshold threshold;

  @override
  State<_InlineRecommendationInput> createState() =>
      _InlineRecommendationInputState();
}

class _InlineRecommendationInputState
    extends State<_InlineRecommendationInput> {
  final _field = GlobalKey<FormFieldState<String>>();
  final _focus = FocusNode();
  double _keyboardInset = 0;
  String get _key => widget.threshold.key;
  String _read() {
    final value = Pref.recommendationRules.encode()[_key]! as int;
    return value == 0 ? '' : '$value';
  }

  late String _saved = _read();
  late final _controller = TextEditingController(text: _saved);
  bool _saving = false;
  bool get _edited => _controller.text != _saved;

  @override
  void initState() {
    super.initState();
    _rulesRevision.addListener(_onRulesChanged);
    _focus.addListener(() {
      if (_focus.hasFocus) {
        _revealField();
      } else if (_field.currentState != null) {
        unawaited(_save());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final previousInset = _keyboardInset;
    _keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    if (_keyboardInset > previousInset) _revealField();
    if (previousInset > 0 && _keyboardInset == 0 && _focus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_save());
      });
    }
  }

  void _revealField() {
    if (!_focus.hasFocus || _keyboardInset == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focus.hasFocus) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: .keepVisibleAtEnd,
      );
    });
  }

  @override
  void dispose() {
    _rulesRevision.removeListener(_onRulesChanged);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onRulesChanged() {
    final saved = _read();
    if (saved == _saved) return;
    final edited = _edited;
    _saved = saved;
    if (!edited) _controller.text = saved;
  }

  Future<void> _save() async {
    if (_saving || !_edited || !_field.currentState!.validate()) return;
    final draft = _controller.text;
    final value = _parseThreshold(draft)!;
    _saving = true;
    try {
      if (value != Pref.recommendationRules.encode()[_key]) {
        await _saveRules({_key: value});
      }
      if (mounted && _controller.text == draft) _controller.text = _saved;
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
    child: _thresholdInput(
      widget.threshold,
      _controller,
      key: _field,
      focus: _focus,
      onPreset: (value) {
        _controller.text = value == 0 ? '' : '$value';
        _save();
      },
      onSubmit: (_) => _save(),
    ),
  );
}

class _RecommendationRulesEditor extends StatefulWidget {
  const _RecommendationRulesEditor();

  @override
  State<_RecommendationRulesEditor> createState() =>
      _RecommendationRulesEditorState();
}

class _RecommendationRulesEditorState
    extends State<_RecommendationRulesEditor> {
  final _form = GlobalKey<FormState>();
  late final _values = Pref.recommendationRules.encode();
  late final _numbers = {
    for (final field in _Threshold.values)
      field: TextEditingController(
        text: _values[field.key] == 0 ? '' : '${_values[field.key]}',
      ),
  };
  final _fieldKeys = {
    for (final field in _Threshold.values)
      field: GlobalKey<FormFieldState<String>>(),
  };
  final _numberFocus = {
    for (final field in _Threshold.values) field: FocusNode(),
  };
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in _numbers.values) {
      controller.dispose();
    }
    for (final focus in _numberFocus.values) {
      focus.dispose();
    }
    super.dispose();
  }

  Future<void> _apply() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) {
      final firstError = _fieldKeys.values.firstWhere(
        (key) => key.currentState!.hasError,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (firstError.currentContext case final context?) {
          Scrollable.ensureVisible(
            context,
            alignment: .35,
            duration: const Duration(milliseconds: 180),
          );
        }
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await _saveRules({
        ..._values,
        for (final entry in _numbers.entries)
          entry.key.key: _parseThreshold(entry.value.text)!,
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Widget _switches(List<(String, String, String?)> options) => WeekoRowStyle(
    child: Column(
      children: [
        for (final (key, label, note) in options)
          SettingsSwitchRow(
            title: label,
            subtitle: note,
            value: _values[key]! as bool,
            onChanged: (value) => setState(() => _values[key] = value),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      WeekoSheetHeader(
        title: '个性推荐筛选',
        trailing: IconButton(
          tooltip: '关闭',
          onPressed: Navigator.of(context).pop,
          icon: const Icon(Icons.close, size: 20),
        ),
      ),
      Expanded(
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(WeekoStyle.pageInset),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: WeekoStyle.sectionSpacing,
              children: [
                WeekoSection(
                  title: '数值筛选',
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: .stretch,
                      spacing: 14,
                      children: [
                        for (final field in _Threshold.values)
                          _thresholdInput(
                            field,
                            _numbers[field]!,
                            key: _fieldKeys[field]!,
                            focus: _numberFocus[field],
                            onAdvance: field == .days
                                ? null
                                : _numberFocus[_Threshold.values[field.index +
                                          1]]!
                                      .requestFocus,
                            onPreset: (value) => _numbers[field]!.text =
                                value == 0 ? '' : '$value',
                          ),
                      ],
                    ),
                  ),
                ),
                WeekoSection(
                  title: '排除规则',
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: .stretch,
                      spacing: 12,
                      children: [
                        for (final field in _RuleText.values)
                          _RuleList(
                            type: field,
                            values: _values,
                            onChanged: (updates) async {
                              setState(() => _values.addAll(updates));
                            },
                          ),
                        _ruleClipboardActions(
                          paste: () async {
                            final rules = await _pasteRuleTexts();
                            if (rules == null || !mounted) return;
                            setState(
                              () => _values.addAll(
                                _mergeImportedNotes(_values, rules),
                              ),
                            );
                            SmartDialog.showToast('已导入，应用后生效');
                          },
                          copy: () => _copyRuleTexts(_values),
                        ),
                      ],
                    ),
                  ),
                ),
                WeekoSection(title: '筛选范围', child: _switches(_scopeOptions)),
                WeekoSection(title: '入口与提示', child: _switches(_displayOptions)),
              ],
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
        child: WeekoActionRow(
          onCancel: Navigator.of(context).pop,
          onConfirm: _saving ? null : _apply,
          confirmLabel: '应用筛选',
        ),
      ),
    ],
  );
}
