import 'package:flutter/material.dart';
import 'package:sagahelper/components/operator_info_page/operator_container.dart'
    show rarityColors;
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/app_sheet.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/operator.dart';

/// Hoja para elegir operadores y añadirlos al plan.
Future<void> showOperatorPickerSheet({
  required BuildContext context,
  required List<Operator> operators,
  required void Function(Operator operator) onPick,
}) {
  return showModalBottomSheet<void>(
    context: context,
    constraints: appSheetConstraints(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    enableDrag: true,
    clipBehavior: Clip.hardEdge,
    isScrollControlled: true,
    builder: (BuildContext context) => _OperatorPickerSheet(
      operators: operators,
      onPick: onPick,
    ),
  );
}

class _OperatorPickerSheet extends StatefulWidget {
  const _OperatorPickerSheet({required this.operators, required this.onPick});

  final List<Operator> operators;
  final void Function(Operator operator) onPick;

  @override
  State<_OperatorPickerSheet> createState() => _OperatorPickerSheetState();
}

class _OperatorPickerSheetState extends State<_OperatorPickerSheet> {
  final TextEditingController _controller = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String needle = _search.trim().toLowerCase();
    final List<Operator> filtered = needle.isEmpty
        ? widget.operators
        : widget.operators
            .where(
              (Operator op) =>
                  op.name.toLowerCase().contains(needle) ||
                  op.names.any(
                    (String name) => name.toLowerCase().contains(needle),
                  ),
            )
            .toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
              child: TextField(
                controller: _controller,
                autofocus: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search operator...',
                  border: OutlineInputBorder(),
                ),
                onChanged: (String value) => setState(() => _search = value),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (BuildContext context, int index) {
                  final Operator op = filtered[index];
                  return ListTile(
                    leading: ClipOval(
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: StoredCustomImage(
                          filename: operatorAvatarCacheFilename(op.id),
                          type: CacheType.operatorAvatar,
                          imageUrl: operatorAvatarUrl(op.id),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    title: Text(op.name),
                    subtitle: Text('${op.rarity}★ · ${op.subProfessionString}'),
                    trailing: Text(
                      '${op.rarity}★',
                      style: TextStyle(
                        color: rarityColors[op.rarity],
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () {
                      widget.onPick(op);
                      Navigator.of(context).pop();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
