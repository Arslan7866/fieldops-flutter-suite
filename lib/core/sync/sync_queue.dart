import '../models/models.dart';

enum MutationType {
  statusChange('Status change'),
  assignment('Assignment'),
  checklistToggle('Checklist update'),
  partLogged('Part logged'),
  detailsEdit('Details edit'),
  created('New work order');

  const MutationType(this.label);
  final String label;
}

enum MutationState { pending, conflict, synced, discarded }

enum ConflictResolution { keepLocal, keepRemote, merge }

/// A local change waiting to be replayed against the server.
class SyncMutation {
  SyncMutation({
    required this.id,
    required this.workOrderId,
    required this.type,
    required this.baseVersion,
    required this.local,
    required this.queuedAt,
    required this.summary,
    this.state = MutationState.pending,
    this.remote,
  });

  final String id;
  final String workOrderId;
  final MutationType type;

  /// Server version the edit was based on. Moves forward when an earlier
  /// queued edit for the same order is pushed.
  int baseVersion;

  /// Work order as it stands locally after this edit.
  final WorkOrder local;
  final DateTime queuedAt;
  final String summary;
  MutationState state;

  /// Server copy captured when a conflict was detected.
  WorkOrder? remote;
}

class FieldDiff {
  const FieldDiff(
    this.field,
    this.base,
    this.local,
    this.remote, {
    required this.conflict,
  });

  final String field;
  final String base;
  final String local;
  final String remote;

  /// True when both sides changed the field and disagree.
  final bool conflict;
}

class ConflictResolver {
  const ConflictResolver();

  static String _checklist(WorkOrder o) => o.checklist.isEmpty
      ? '-'
      : '${o.checklistDone}/${o.checklist.length} done';

  static String _parts(WorkOrder o) => o.parts.isEmpty
      ? '-'
      : o.parts.map((p) => '${p.sku} x${p.quantity}').join(', ');

  /// Field-by-field comparison of the common base, the local edit and the
  /// server copy, used by the conflict preview.
  List<FieldDiff> diff(WorkOrder base, WorkOrder local, WorkOrder remote) {
    final rows = <FieldDiff>[];
    void add(String field, String b, String l, String r) {
      final localChanged = l != b;
      final remoteChanged = r != b;
      rows.add(
        FieldDiff(
          field,
          b,
          l,
          r,
          conflict: localChanged && remoteChanged && l != r,
        ),
      );
    }

    add('Status', base.status.label, local.status.label, remote.status.label);
    add(
      'Priority',
      base.priority.label,
      local.priority.label,
      remote.priority.label,
    );
    add(
      'Assignee',
      base.assignee ?? 'Unassigned',
      local.assignee ?? 'Unassigned',
      remote.assignee ?? 'Unassigned',
    );
    add('Title', base.title, local.title, remote.title);
    add('Checklist', _checklist(base), _checklist(local), _checklist(remote));
    add('Parts', _parts(base), _parts(local), _parts(remote));
    return rows;
  }

  bool hasConflict(WorkOrder base, WorkOrder local, WorkOrder remote) =>
      diff(base, local, remote).any((d) => d.conflict);

  /// Three-way merge. Fields only the server touched take the server value,
  /// everything else keeps the local value. Checklist ticks and logged parts
  /// are unioned so nothing recorded in the field is lost.
  WorkOrder merge(WorkOrder base, WorkOrder local, WorkOrder remote) {
    T pick<T>(T b, T l, T r) => (l == b && r != b) ? r : l;

    final checklist = <ChecklistItem>[];
    for (final item in local.checklist) {
      final b = base.checklist.where((c) => c.id == item.id).firstOrNull;
      final r = remote.checklist.where((c) => c.id == item.id).firstOrNull;
      final done = item.done || (r?.done ?? false) || (b?.done ?? false);
      checklist.add(item.copyWith(done: done));
    }
    for (final r in remote.checklist) {
      if (!checklist.any((c) => c.id == r.id)) checklist.add(r);
    }

    final parts = <PartUsage>[...local.parts];
    for (final rp in remote.parts) {
      final i = parts.indexWhere((p) => p.sku == rp.sku);
      if (i < 0) {
        parts.add(rp);
      } else if (rp.quantity > parts[i].quantity) {
        parts[i] = parts[i].copyWith(quantity: rp.quantity);
      }
    }

    final status = pick(base.status, local.status, remote.status);
    final closedAt = status == WorkOrderStatus.closed
        ? (local.closedAt ?? remote.closedAt)
        : null;

    return local.copyWith(
      title: pick(base.title, local.title, remote.title),
      description: pick(
        base.description,
        local.description,
        remote.description,
      ),
      priority: pick(base.priority, local.priority, remote.priority),
      status: status,
      assignee: pick(base.assignee, local.assignee, remote.assignee),
      clearAssignee:
          pick(base.assignee, local.assignee, remote.assignee) == null,
      closedAt: closedAt,
      clearClosedAt: closedAt == null,
      checklist: checklist,
      parts: parts,
      version: remote.version + 1,
    );
  }

  WorkOrder resolve(
    ConflictResolution choice,
    WorkOrder base,
    WorkOrder local,
    WorkOrder remote,
  ) {
    switch (choice) {
      case ConflictResolution.keepLocal:
        return local.copyWith(version: remote.version + 1);
      case ConflictResolution.keepRemote:
        return remote;
      case ConflictResolution.merge:
        return merge(base, local, remote);
    }
  }
}

class ReplayResult {
  ReplayResult({required this.applied, required this.conflicts});
  final int applied;
  final int conflicts;
}

/// Holds the queue of local mutations and replays them in order once the
/// device is back online.
class SyncQueue {
  SyncQueue({ConflictResolver? resolver})
    : resolver = resolver ?? const ConflictResolver();

  final ConflictResolver resolver;
  final List<SyncMutation> _items = [];

  List<SyncMutation> get items => List.unmodifiable(_items);

  List<SyncMutation> get outstanding => _items
      .where(
        (m) =>
            m.state == MutationState.pending ||
            m.state == MutationState.conflict,
      )
      .toList();

  int get pendingCount => outstanding.length;
  int get conflictCount =>
      _items.where((m) => m.state == MutationState.conflict).length;

  void enqueue(SyncMutation mutation) => _items.add(mutation);

  void clearSettled() => _items.removeWhere(
    (m) =>
        m.state == MutationState.synced || m.state == MutationState.discarded,
  );

  SyncMutation? byId(String id) => _items.where((m) => m.id == id).firstOrNull;
}
