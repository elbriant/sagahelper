import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/app_sheet.dart';
import 'package:sagahelper/models/materials/material_plan.dart';
import 'package:sagahelper/providers/material_plan_provider.dart';
import 'package:sagahelper/providers/server_provider.dart' show Server;

Future<void> showMaterialPlansSheet({
  required BuildContext context,
  required Server server,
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
    builder: (BuildContext context) => MaterialPlansSheet(server: server),
  );
}

class MaterialPlansSheet extends ConsumerStatefulWidget {
  const MaterialPlansSheet({super.key, required this.server});

  final Server server;

  @override
  ConsumerState<MaterialPlansSheet> createState() => _MaterialPlansSheetState();
}

class _MaterialPlansSheetState extends ConsumerState<MaterialPlansSheet> {
  final TextEditingController _nameController = TextEditingController();

  late List<MaterialPlan> _plans;
  late bool _persistenceAvailable;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    final MaterialPlanNotifier notifier =
        ref.read(materialPlanProvider.notifier);
    _persistenceAvailable = notifier.isPersistenceAvailable;
    _plans = notifier.savedPlans(widget.server.folderLabel);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  List<MaterialPlan> _readPlans() {
    return ref
        .read(materialPlanProvider.notifier)
        .savedPlans(widget.server.folderLabel);
  }

  Future<void> _save() async {
    final String name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _message = 'Enter a plan name.';
        _messageIsError = true;
      });
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });
    final bool saved = await ref
        .read(materialPlanProvider.notifier)
        .savePlan(widget.server.folderLabel, name);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = saved ? 'Plan saved.' : 'Could not save the plan.';
      _messageIsError = !saved;
      if (saved) _plans = _readPlans();
    });
  }

  void _load(MaterialPlan plan) {
    ref.read(materialPlanProvider.notifier).loadPlan(plan);
    Navigator.of(context).pop();
  }

  Future<void> _delete(MaterialPlan plan) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final bool deleted = await ref
        .read(materialPlanProvider.notifier)
        .deletePlan(widget.server.folderLabel, plan.name);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = deleted ? 'Plan deleted.' : 'Could not delete the plan.';
      _messageIsError = !deleted;
      if (deleted) _plans = _readPlans();
    });
  }

  Future<void> _deleteAll() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Delete all plans?'),
        content: Text(
          'This removes every saved plan for ${widget.server.serverString}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _message = null;
    });
    final bool deleted = await ref
        .read(materialPlanProvider.notifier)
        .deleteAllPlans(widget.server.folderLabel);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = deleted ? 'All plans deleted.' : 'Could not delete the plans.';
      _messageIsError = !deleted;
      if (deleted) _plans = _readPlans();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Saved plans',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2.0),
            Text(
              'Server ${widget.server.serverString}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (!_persistenceAvailable) ...[
              const SizedBox(height: 6.0),
              Text(
                'Storage is unavailable: plans are kept only for this session.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 14.0),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameController,
                    enabled: !_busy,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Plan name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _save(),
                  ),
                ),
                const SizedBox(width: 8.0),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: const Text('Save'),
                ),
              ],
            ),
            if (_message != null) ...[
              const SizedBox(height: 8.0),
              Text(
                _message!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _messageIsError
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                ),
              ),
            ],
            const SizedBox(height: 10.0),
            if (_plans.isEmpty)
              Text(
                'No saved plans for this server.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              )
            else ...[
              for (final MaterialPlan plan in _plans)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8.0),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12.0, 10.0, 12.0, 2.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan.name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${plan.entries.length} '
                          '${plan.entries.length == 1 ? 'operator' : 'operators'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: _busy ? null : () => _load(plan),
                              child: const Text('Load'),
                            ),
                            TextButton(
                              onPressed: _busy ? null : () => _delete(plan),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _busy ? null : _deleteAll,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: const Text('Delete all'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
