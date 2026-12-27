import 'package:fieldops_flutter_suite/core/models/models.dart';
import 'package:fieldops_flutter_suite/core/state/field_ops_store.dart';
import 'package:fieldops_flutter_suite/core/sync/sync_queue.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime(2026, 12, 20, 9);

  ProviderContainer makeContainer() {
    final c = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => fixedNow)],
    );
    addTearDown(c.dispose);
    return c;
  }

  WorkOrder base() => WorkOrder(
    id: 'WO-9',
    title: 'Seal drip',
    description: '',
    assetId: 'A',
    site: 'Water Treatment',
    priority: Priority.medium,
    status: WorkOrderStatus.dispatched,
    assignee: 'Ayesha Raza',
    createdAt: fixedNow,
    slaDueAt: fixedNow.add(const Duration(hours: 48)),
    checklist: const [
      ChecklistItem(id: 'c1', label: 'Isolate pump'),
      ChecklistItem(id: 'c2', label: 'Replace seal kit'),
    ],
  );

  group('conflict resolver', () {
    const resolver = ConflictResolver();

    test('flags a field changed on both sides', () {
      final b = base();
      final local = b.copyWith(assignee: 'Daniel Okafor');
      final remote = b.copyWith(
        assignee: 'Tomasz Nowak',
        priority: Priority.high,
      );
      final diffs = resolver.diff(b, local, remote);
      expect(diffs.firstWhere((d) => d.field == 'Assignee').conflict, isTrue);
      expect(diffs.firstWhere((d) => d.field == 'Priority').conflict, isFalse);
      expect(resolver.hasConflict(b, local, remote), isTrue);
    });

    test('changes on different fields are not a conflict', () {
      final b = base();
      final local = b.copyWith(status: WorkOrderStatus.inProgress);
      final remote = b.copyWith(priority: Priority.high);
      expect(resolver.hasConflict(b, local, remote), isFalse);
    });

    test('merge keeps server-only changes and unions checklist ticks', () {
      final b = base();
      final local = b.copyWith(
        status: WorkOrderStatus.inProgress,
        checklist: [b.checklist[0].copyWith(done: true), b.checklist[1]],
      );
      final remote = b.copyWith(
        priority: Priority.high,
        version: 2,
        checklist: [b.checklist[0], b.checklist[1].copyWith(done: true)],
      );
      final merged = resolver.merge(b, local, remote);
      expect(merged.status, WorkOrderStatus.inProgress);
      expect(merged.priority, Priority.high);
      expect(merged.checklistDone, 2);
      expect(merged.version, 3);
    });

    test('keep local and keep remote pick the right copy', () {
      final b = base();
      final local = b.copyWith(assignee: 'Daniel Okafor');
      final remote = b.copyWith(assignee: 'Tomasz Nowak', version: 2);
      expect(
        resolver
            .resolve(ConflictResolution.keepLocal, b, local, remote)
            .assignee,
        'Daniel Okafor',
      );
      expect(
        resolver
            .resolve(ConflictResolution.keepRemote, b, local, remote)
            .assignee,
        'Tomasz Nowak',
      );
    });
  });

  group('offline sync queue', () {
    test('online edits go straight to the server', () {
      final c = makeContainer();
      final n = c.read(fieldOpsProvider.notifier);
      n.changeStatus(
        'WO-2404',
        WorkOrderStatus.dispatched,
        assignee: 'Sara Malik',
      );
      final s = c.read(fieldOpsProvider);
      expect(s.pendingSyncs, 0);
      expect(s.serverCopies['WO-2404']!.status, WorkOrderStatus.dispatched);
    });

    test('offline edits are queued and replayed in order', () async {
      final c = makeContainer();
      final n = c.read(fieldOpsProvider.notifier);
      n.setOnline(false);
      n.changeStatus(
        'WO-2404',
        WorkOrderStatus.dispatched,
        assignee: 'Sara Malik',
      );
      n.changeStatus('WO-2404', WorkOrderStatus.inProgress);
      n.toggleChecklistItem('WO-2406', 'c1');

      var s = c.read(fieldOpsProvider);
      expect(s.pendingSyncs, 3);
      expect(s.orderById('WO-2404')!.status, WorkOrderStatus.inProgress);
      expect(s.serverCopies['WO-2404']!.status, WorkOrderStatus.open);

      n.setOnline(true);
      final result = await n.replayQueue();
      s = c.read(fieldOpsProvider);
      expect(result.applied, 3);
      expect(result.conflicts, 0);
      expect(s.pendingSyncs, 0);
      expect(s.serverCopies['WO-2404']!.status, WorkOrderStatus.inProgress);
      expect(s.serverCopies['WO-2406']!.checklistDone, 1);
    });

    test('replay does nothing while offline', () async {
      final c = makeContainer();
      final n = c.read(fieldOpsProvider.notifier);
      n.setOnline(false);
      n.toggleChecklistItem('WO-2406', 'c1');
      final result = await n.replayQueue();
      expect(result.applied, 0);
      expect(c.read(fieldOpsProvider).pendingSyncs, 1);
    });

    test(
      'concurrent server edit on the same field raises a conflict',
      () async {
        final c = makeContainer();
        final n = c.read(fieldOpsProvider.notifier);
        n.setOnline(false);
        // Going offline simulates the dispatcher reassigning WO-2405 on the server.
        n.assign('WO-2405', 'Daniel Okafor');
        n.setOnline(true);

        final result = await n.replayQueue();
        var s = c.read(fieldOpsProvider);
        expect(result.conflicts, 1);
        final conflict = s.queue.singleWhere(
          (m) => m.state == MutationState.conflict,
        );
        final preview = n.conflictPreview(conflict);
        expect(
          preview.firstWhere((d) => d.field == 'Assignee').conflict,
          isTrue,
        );

        n.resolveConflict(conflict.id, ConflictResolution.merge);
        s = c.read(fieldOpsProvider);
        expect(s.conflictCount, 0);
        expect(s.pendingSyncs, 0);
        final merged = s.orderById('WO-2405')!;
        expect(merged.assignee, 'Daniel Okafor');
        expect(
          merged.priority,
          Priority.high,
          reason: 'server priority change is kept by the merge',
        );
        expect(s.serverCopies['WO-2405'], merged);
      },
    );

    test('keep server discards the local edit', () async {
      final c = makeContainer();
      final n = c.read(fieldOpsProvider.notifier);
      n.setOnline(false);
      n.assign('WO-2405', 'Daniel Okafor');
      n.setOnline(true);
      await n.replayQueue();
      final conflict = c
          .read(fieldOpsProvider)
          .queue
          .singleWhere((m) => m.state == MutationState.conflict);
      n.resolveConflict(conflict.id, ConflictResolution.keepRemote);
      expect(
        c.read(fieldOpsProvider).orderById('WO-2405')!.assignee,
        'Tomasz Nowak',
      );
    });

    test('offline edit on another field merges without asking', () async {
      final c = makeContainer();
      final n = c.read(fieldOpsProvider.notifier);
      n.setOnline(false);
      n.toggleChecklistItem('WO-2405', 'c1');
      n.setOnline(true);
      final result = await n.replayQueue();
      final s = c.read(fieldOpsProvider);
      expect(result.conflicts, 0);
      expect(s.orderById('WO-2405')!.checklistDone, 1);
      expect(s.orderById('WO-2405')!.priority, Priority.high);
    });

    test('orders created offline are pushed on replay', () async {
      final c = makeContainer();
      final n = c.read(fieldOpsProvider.notifier);
      n.setOnline(false);
      final created = n.createWorkOrder(
        title: 'Inspect generator exhaust',
        description: '',
        assetId: 'AST-002',
        priority: Priority.low,
      );
      expect(
        c.read(fieldOpsProvider).serverCopies.containsKey(created.id),
        isFalse,
      );
      n.setOnline(true);
      await n.replayQueue();
      expect(
        c.read(fieldOpsProvider).serverCopies.containsKey(created.id),
        isTrue,
      );
    });
  });
}
