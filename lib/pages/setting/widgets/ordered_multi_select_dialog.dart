import 'package:PiliPlus/mx/design/mx_order_list.dart';
import 'package:PiliPlus/mx/design/weeko_style.dart';
import 'package:material_ui/material_ui.dart';

class OrderedMultiSelectDialog<T> extends StatefulWidget {
  final Iterable<T> initValues;
  final Widget title;
  final Map<T, String> values;

  const OrderedMultiSelectDialog({
    super.key,
    required this.initValues,
    required this.values,
    required this.title,
  });

  @override
  State<OrderedMultiSelectDialog<T>> createState() =>
      _OrderedMultiSelectDialogState<T>();
}

class _OrderedMultiSelectDialogState<T>
    extends State<OrderedMultiSelectDialog<T>> {
  late final List<T> _selected = widget.initValues.toSet().toList();

  @override
  Widget build(BuildContext context) {
    final unselected = widget.values.keys.where(
      (item) => !_selected.contains(item),
    );
    return WeekoDialog(
      title: widget.title,
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      content: SizedBox(
        width: 360,
        child: MxOrderList(
          shrinkWrap: true,
          header: const MxOrderHint(detail: '已勾选的项目按从上到下的顺序使用'),
          itemCount: _selected.length,
          onReorderItem: (oldIndex, newIndex) => setState(() {
            _selected.insert(newIndex, _selected.removeAt(oldIndex));
          }),
          itemBuilder: (context, index) {
            final item = _selected[index];
            return CheckboxListTile(
              key: ValueKey(item),
              controlAffinity: ListTileControlAffinity.trailing,
              title: Text(widget.values[item] ?? item.toString()),
              value: true,
              onChanged: (_) => setState(() => _selected.removeAt(index)),
            );
          },
          footer: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_selected.isNotEmpty && unselected.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Text('未选择', style: WeekoStyle.sectionTitle(context)),
                ),
              for (final item in unselected)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: WeekoCard(
                    radius: WeekoStyle.smallCardRadius,
                    child: Row(
                      children: [
                        Expanded(
                          child: CheckboxListTile(
                            controlAffinity: ListTileControlAffinity.trailing,
                            title: Text(widget.values[item]!),
                            value: false,
                            onChanged: (_) =>
                                setState(() => _selected.add(item)),
                          ),
                        ),
                        const SizedBox(width: WeekoStyle.minActionHeight + 8),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: WeekoActionRow(
        onCancel: () => Navigator.of(context).pop(),
        onConfirm: () => Navigator.of(context).pop(_selected),
      ),
    );
  }
}
