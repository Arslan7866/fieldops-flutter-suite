import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/domain/work_order_workflow.dart';
import '../../../core/models/models.dart';
import '../../../core/state/field_ops_store.dart';
import '../../../shared/widgets/common.dart';
import 'work_order_form.dart';
import 'work_orders_screen.dart';

class WorkOrderDetailScreen extends ConsumerWidget {
  const WorkOrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fieldOpsProvider);
    final order = state.orderById(orderId);
    if (order == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Work order $orderId was not found.'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/work-orders'),
              child: const Text('Back to work orders'),
            ),
          ],
        ),
      );
    }
    final now = ref.read(clockProvider)();
    final asset = state.assetById(order.assetId);
    final reading = slaCalculator.read(order, now);

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EntranceMotion(
          child: _SummaryCard(order: order, asset: asset),
        ),
        const SizedBox(height: 14),
        EntranceMotion(index: 1, child: _ChecklistCard(order: order)),
        const SizedBox(height: 14),
        EntranceMotion(index: 2, child: _PartsCard(order: order)),
      ],
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EntranceMotion(index: 1, child: _WorkflowCard(order: order)),
        const SizedBox(height: 14),
        EntranceMotion(
          index: 2,
          child: SectionCard(
            title: 'SLA',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SlaBadge(reading: reading),
                const SizedBox(height: 10),
                _kv(context, 'Created', formatDateTime(order.createdAt)),
                _kv(context, 'Due', formatDateTime(order.slaDueAt)),
                if (order.closedAt != null)
                  _kv(context, 'Closed', formatDateTime(order.closedAt!)),
                _kv(
                  context,
                  'Target',
                  '${order.priority.slaWindow.inHours} hours (${order.priority.label.toLowerCase()})',
                ),
              ],
            ),
          ),
        ),
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back to work orders',
                onPressed: () => context.go('/work-orders'),
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Hero(
                  tag: 'wo-${order.id}',
                  child: Material(
                    color: Colors.transparent,
                    child: Text(
                      order.id,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    showWorkOrderForm(context, ref, existing: order),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth < 900) {
                return Column(
                  children: [side, const SizedBox(height: 14), main],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: main),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: side),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            k,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ),
        Expanded(
          child: Text(
            v,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.order, required this.asset});
  final WorkOrder order;
  final Asset? asset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusBadge(order.status),
                PriorityBadge(order.priority),
              ],
            ),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                order.title,
                key: ValueKey(order.title),
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              order.description,
              style: TextStyle(color: scheme.onSurfaceVariant, height: 1.45),
            ),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 10,
              children: [
                _Meta(
                  icon: Icons.place_outlined,
                  label: 'Site',
                  value: order.site,
                ),
                _Meta(
                  icon: Icons.person_outline,
                  label: 'Technician',
                  value: order.assignee ?? 'Unassigned',
                ),
                if (asset != null)
                  InkWell(
                    onTap: () => context.go('/assets/${asset!.id}'),
                    child: _Meta(
                      icon: Icons.precision_manufacturing_outlined,
                      label: 'Asset',
                      value: '${asset!.tag} · ${asset!.name}',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
        ),
      ],
    );
  }
}

class _WorkflowCard extends ConsumerWidget {
  const _WorkflowCard({required this.order});
  final WorkOrder order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = nextStatuses(order.status);
    final scheme = Theme.of(context).colorScheme;
    return SectionCard(
      title: 'Workflow',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatusStepper(current: order.status),
          const SizedBox(height: 14),
          Text(
            'Move to',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in next)
                OutlinedButton(
                  key: Key('move-${s.name}'),
                  onPressed: () async {
                    String? assignee;
                    if (s == WorkOrderStatus.dispatched &&
                        order.assignee == null) {
                      assignee = await pickTechnician(
                        context,
                        ref.read(fieldOpsProvider).technicians,
                      );
                      if (assignee == null) return;
                    }
                    ref
                        .read(fieldOpsProvider.notifier)
                        .changeStatus(order.id, s, assignee: assignee);
                  },
                  child: Text(
                    s == WorkOrderStatus.open && order.isClosed
                        ? 'Reopen'
                        : s.label,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final t = await pickTechnician(
                context,
                ref.read(fieldOpsProvider).technicians,
              );
              if (t != null) {
                ref.read(fieldOpsProvider.notifier).assign(order.id, t);
              }
            },
            icon: const Icon(Icons.person_add_alt, size: 18),
            label: Text(
              order.assignee == null
                  ? 'Assign technician'
                  : 'Reassign technician',
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusStepper extends StatelessWidget {
  const _StatusStepper({required this.current});
  final WorkOrderStatus current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final steps = [
      WorkOrderStatus.open,
      WorkOrderStatus.dispatched,
      WorkOrderStatus.inProgress,
      WorkOrderStatus.closed,
    ];
    final currentIndex = current == WorkOrderStatus.awaitingParts
        ? 2
        : steps.indexOf(current);
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                height: 2,
                color: i <= currentIndex
                    ? AppColors.teal
                    : scheme.outlineVariant,
              ),
            ),
          Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutBack,
                width: i == currentIndex ? 26 : 22,
                height: i == currentIndex ? 26 : 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= currentIndex ? AppColors.teal : scheme.surface,
                  border: Border.all(
                    color: i <= currentIndex
                        ? AppColors.teal
                        : scheme.outlineVariant,
                    width: 2,
                  ),
                ),
                child: i < currentIndex
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : null,
              ),
              const SizedBox(height: 4),
              Text(
                steps[i] == WorkOrderStatus.inProgress &&
                        current == WorkOrderStatus.awaitingParts
                    ? 'Awaiting parts'
                    : steps[i].label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: i == currentIndex
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: i <= currentIndex
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ChecklistCard extends ConsumerWidget {
  const _ChecklistCard({required this.order});
  final WorkOrder order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final total = order.checklist.length;
    final done = order.checklistDone;
    return SectionCard(
      title: 'Checklist',
      trailing: Text(
        '$done of $total',
        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: total == 0 ? 0 : done / total),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: scheme.surfaceContainerLow,
              ),
            ),
          ),
          const SizedBox(height: 6),
          for (final item in order.checklist)
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: order.isClosed
                  ? null
                  : () => ref
                        .read(fieldOpsProvider.notifier)
                        .toggleChecklistItem(order.id, item.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, a) =>
                          ScaleTransition(scale: a, child: child),
                      child: Icon(
                        item.done
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        key: ValueKey(item.done),
                        color: item.done
                            ? AppColors.teal
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: TextStyle(
                          fontSize: 14,
                          color: item.done
                              ? scheme.onSurfaceVariant
                              : scheme.onSurface,
                          decoration: item.done
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                        child: Text(item.label),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PartsCard extends ConsumerWidget {
  const _PartsCard({required this.order});
  final WorkOrder order;

  Future<void> _addPart(BuildContext context, WidgetRef ref) async {
    final sku = TextEditingController();
    final name = TextEditingController();
    final qty = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log part used'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: sku,
                decoration: const InputDecoration(labelText: 'Part number'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qty,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Quantity'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add part'),
          ),
        ],
      ),
    );
    if (ok == true && sku.text.trim().isNotEmpty) {
      ref
          .read(fieldOpsProvider.notifier)
          .logPart(
            order.id,
            PartUsage(
              sku: sku.text.trim().toUpperCase(),
              name: name.text.trim().isEmpty
                  ? sku.text.trim()
                  : name.text.trim(),
              quantity: int.tryParse(qty.text) ?? 1,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return SectionCard(
      title: 'Parts used',
      trailing: TextButton.icon(
        onPressed: order.isClosed ? null : () => _addPart(context, ref),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Log part'),
      ),
      child: order.parts.isEmpty
          ? Text(
              'No parts logged yet.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            )
          : Column(
              children: [
                for (final p in order.parts)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            p.sku,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(p.name)),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            'x${p.quantity}',
                            key: ValueKey(p.quantity),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
