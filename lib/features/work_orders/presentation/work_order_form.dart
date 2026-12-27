import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/models.dart';
import '../../../core/state/field_ops_store.dart';

Future<void> showWorkOrderForm(
  BuildContext context,
  WidgetRef ref, {
  WorkOrder? existing,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, _, _) =>
        Center(child: _WorkOrderFormDialog(existing: existing)),
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _WorkOrderFormDialog extends ConsumerStatefulWidget {
  const _WorkOrderFormDialog({this.existing});
  final WorkOrder? existing;

  @override
  ConsumerState<_WorkOrderFormDialog> createState() =>
      _WorkOrderFormDialogState();
}

class _WorkOrderFormDialogState extends ConsumerState<_WorkOrderFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _description = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late Priority _priority = widget.existing?.priority ?? Priority.medium;
  late String? _assetId = widget.existing?.assetId;
  late String? _assignee = widget.existing?.assignee;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(fieldOpsProvider.notifier);
    final existing = widget.existing;
    if (existing == null) {
      notifier.createWorkOrder(
        title: _title.text.trim(),
        description: _description.text.trim(),
        assetId: _assetId!,
        priority: _priority,
        assignee: _assignee,
      );
    } else {
      notifier.editDetails(
        existing.id,
        title: _title.text.trim(),
        description: _description.text.trim(),
        priority: _priority,
      );
      if (_assignee != null && _assignee != existing.assignee) {
        notifier.assign(existing.id, _assignee!);
      }
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fieldOpsProvider);
    final editing = widget.existing != null;
    final width = MediaQuery.sizeOf(context).width;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width < 560 ? width - 32 : 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  editing ? 'Edit ${widget.existing!.id}' : 'New work order',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  key: const Key('wo-title'),
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: (v) => (v == null || v.trim().length < 4)
                      ? 'Enter a short title'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _assetId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Asset'),
                  items: [
                    for (final a in state.assets)
                      DropdownMenuItem(
                        value: a.id,
                        child: Text(
                          '${a.tag} · ${a.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: editing
                      ? null
                      : (v) => setState(() => _assetId = v),
                  validator: (v) => v == null ? 'Choose an asset' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<Priority>(
                        initialValue: _priority,
                        decoration: const InputDecoration(
                          labelText: 'Priority',
                        ),
                        items: [
                          for (final p in Priority.values)
                            DropdownMenuItem(
                              value: p,
                              child: Text(
                                '${p.label} (${p.slaWindow.inHours}h SLA)',
                              ),
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => _priority = v ?? _priority),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _assignee,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Technician'),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('Unassigned'),
                    ),
                    for (final t in state.technicians)
                      DropdownMenuItem(value: t.name, child: Text(t.name)),
                  ],
                  onChanged: (v) => setState(() => _assignee = v),
                ),
                if (!state.online)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off_outlined,
                          size: 16,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'Offline. This change will be queued for sync.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('wo-save'),
                      onPressed: _save,
                      child: Text(
                        editing ? 'Save changes' : 'Create work order',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
