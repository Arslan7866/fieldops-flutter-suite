import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/state/field_ops_store.dart';
import '../../../core/sync/sync_queue.dart';
import '../../../shared/widgets/common.dart';

class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fieldOpsProvider);
    final notifier = ref.read(fieldOpsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final queue = state.queue;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Offline sync queue',
            subtitle: 'Changes made while offline are stored on the device and replayed in order',
            actions: [
              if (queue.any(
                (m) =>
                    m.state == MutationState.synced ||
                    m.state == MutationState.discarded,
              ))
                OutlinedButton.icon(
                  onPressed: notifier.clearSettled,
                  icon: const Icon(Icons.cleaning_services_outlined, size: 18),
                  label: const Text('Clear settled'),
                ),
              FilledButton.icon(
                key: const Key('sync-now'),
                onPressed:
                    !state.online ||
                        state.syncing ||
                        state.pendingSyncs == 0 ||
                        state.conflictCount > 0
                    ? null
                    : () => notifier.replayQueue(
                        stepDelay: const Duration(milliseconds: 350),
                      ),
                icon: state.syncing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync, size: 18),
                label: Text(state.syncing ? 'Syncing' : 'Sync now'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          EntranceMotion(
            child: _ConnectivityCard(
              state: state,
              onChanged: notifier.setOnline,
            ),
          ),
          const SizedBox(height: 14),
          EntranceMotion(
            index: 1,
            child: SectionCard(
              title: 'Queued changes',
              trailing: Text(
                '${state.pendingSyncs} waiting',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: queue.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Row(
                          children: [
                            Icon(
                              Icons.cloud_done_outlined,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Nothing queued. Switch to offline mode and update a work order to see changes collect here.',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < queue.length; i++)
                            _QueueTile(
                              index: i,
                              mutation: queue[i],
                              state: state,
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectivityCard extends StatelessWidget {
  const _ConnectivityCard({required this.state, required this.onChanged});

  final FieldOpsState state;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final online = state.online;
    final color = online ? AppColors.teal : AppColors.amber;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (child, a) => ScaleTransition(
                      scale: a,
                      child: FadeTransition(opacity: a, child: child),
                    ),
                    child: Icon(
                      online
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                      key: ValueKey(online),
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        online ? 'Online' : 'Offline mode',
                        key: ValueKey(online),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text(
                      state.lastSyncAt == null
                          ? 'No sync run yet'
                          : 'Last sync ${formatDateTime(state.lastSyncAt!)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            SegmentedButton<bool>(
              key: const Key('connectivity-toggle'),
              segments: const [
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.wifi, size: 18),
                  label: Text('Online'),
                ),
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.wifi_off, size: 18),
                  label: Text('Offline'),
                ),
              ],
              selected: {online},
              showSelectedIcon: false,
              onSelectionChanged: (s) => onChanged(s.first),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueTile extends ConsumerStatefulWidget {
  const _QueueTile({
    required this.index,
    required this.mutation,
    required this.state,
  });

  final int index;
  final SyncMutation mutation;
  final FieldOpsState state;

  @override
  ConsumerState<_QueueTile> createState() => _QueueTileState();
}

class _QueueTileState extends ConsumerState<_QueueTile> {
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _expanded = widget.mutation.state == MutationState.conflict;
  }

  @override
  void didUpdateWidget(covariant _QueueTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mutation.state == MutationState.conflict &&
        oldWidget.mutation.state != MutationState.conflict) {
      _expanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mutation;
    final scheme = Theme.of(context).colorScheme;
    final (color, icon, label) = switch (m.state) {
      MutationState.pending => (AppColors.blue, Icons.schedule, 'Pending'),
      MutationState.conflict => (AppColors.red, Icons.merge_type, 'Conflict'),
      MutationState.synced => (
        AppColors.green,
        Icons.check_circle_outline,
        'Synced',
      ),
      MutationState.discarded => (AppColors.slate500, Icons.undo, 'Discarded'),
    };
    final conflict = m.state == MutationState.conflict;

    return EntranceMotion(
      key: ValueKey(m.id),
      offset: 6,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: conflict
              ? AppColors.red.withValues(alpha: 0.04)
              : scheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: conflict
                ? AppColors.red.withValues(alpha: 0.45)
                : scheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: conflict
                  ? () => setState(() => _expanded = !_expanded)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 26,
                      child: Text(
                        '${widget.index + 1}',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m.workOrderId} · ${m.type.label}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${m.summary} · queued ${formatDateTime(m.queuedAt)} · base v${m.baseVersion}',
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (child, a) => ScaleTransition(
                        scale: a,
                        child: FadeTransition(opacity: a, child: child),
                      ),
                      child: Pill(
                        key: ValueKey(m.state),
                        label: label,
                        color: color,
                        icon: icon,
                      ),
                    ),
                    if (conflict)
                      AnimatedRotation(
                        turns: _expanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: const Icon(Icons.expand_more),
                      ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: conflict && _expanded
                  ? _ConflictPreview(mutation: m, state: widget.state)
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConflictPreview extends ConsumerWidget {
  const _ConflictPreview({required this.mutation, required this.state});

  final SyncMutation mutation;
  final FieldOpsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final diffs = ref.read(fieldOpsProvider.notifier).conflictPreview(mutation);
    final remote = mutation.remote ?? state.serverCopies[mutation.workOrderId];

    Widget cell(String text, {bool bold = false, Color? color, int flex = 1}) =>
        Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: color,
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          const SizedBox(height: 8),
          Text(
            'The server copy moved to version ${remote?.version ?? '-'} while this device was offline. Rows marked in red were changed on both sides.',
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(
                  color: scheme.surfaceContainerLow,
                  child: Row(
                    children: [
                      cell('Field', bold: true, flex: 2),
                      cell('Before', bold: true, flex: 2),
                      cell('This device', bold: true, flex: 2),
                      cell('Server', bold: true, flex: 2),
                    ],
                  ),
                ),
                for (final d in diffs)
                  Container(
                    color: d.conflict
                        ? AppColors.red.withValues(alpha: 0.07)
                        : null,
                    child: Row(
                      children: [
                        cell(d.field, bold: true, flex: 2),
                        cell(d.base, flex: 2, color: scheme.onSurfaceVariant),
                        cell(d.local, flex: 2, bold: d.local != d.base),
                        cell(d.remote, flex: 2, bold: d.remote != d.base),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () => ref
                    .read(fieldOpsProvider.notifier)
                    .resolveConflict(
                      mutation.id,
                      ConflictResolution.keepRemote,
                    ),
                child: const Text('Keep server'),
              ),
              OutlinedButton(
                onPressed: () => ref
                    .read(fieldOpsProvider.notifier)
                    .resolveConflict(mutation.id, ConflictResolution.keepLocal),
                child: const Text('Keep mine'),
              ),
              FilledButton.icon(
                onPressed: () => ref
                    .read(fieldOpsProvider.notifier)
                    .resolveConflict(mutation.id, ConflictResolution.merge),
                icon: const Icon(Icons.merge, size: 18),
                label: const Text('Merge both'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
