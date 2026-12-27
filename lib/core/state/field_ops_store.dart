import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/seed_data.dart';
import '../domain/work_order_workflow.dart';
import '../models/models.dart';
import '../sync/sync_queue.dart';

typedef Clock = DateTime Function();

final clockProvider = Provider<Clock>((ref) => DateTime.now);

class FieldOpsState {
  const FieldOpsState({
    required this.workOrders,
    required this.assets,
    required this.technicians,
    required this.serverCopies,
    required this.baseCopies,
    required this.queue,
    required this.online,
    required this.weeklyResolved,
    required this.weeklyOpened,
    this.syncing = false,
    this.lastSyncAt,
    this.lastReplay,
  });

  final List<WorkOrder> workOrders;
  final List<Asset> assets;
  final List<Technician> technicians;

  /// Last known server state, keyed by work order id.
  final Map<String, WorkOrder> serverCopies;

  /// Common ancestor for queued edits, keyed by work order id.
  final Map<String, WorkOrder> baseCopies;
  final List<SyncMutation> queue;
  final bool online;
  final bool syncing;
  final DateTime? lastSyncAt;
  final ReplayResult? lastReplay;
  final List<int> weeklyResolved;
  final List<int> weeklyOpened;

  int get pendingSyncs => queue
      .where(
        (m) =>
            m.state == MutationState.pending ||
            m.state == MutationState.conflict,
      )
      .length;

  int get conflictCount =>
      queue.where((m) => m.state == MutationState.conflict).length;

  WorkOrder? orderById(String id) =>
      workOrders.where((o) => o.id == id).firstOrNull;

  Asset? assetById(String id) => assets.where((a) => a.id == id).firstOrNull;

  FieldOpsState copyWith({
    List<WorkOrder>? workOrders,
    Map<String, WorkOrder>? serverCopies,
    Map<String, WorkOrder>? baseCopies,
    List<SyncMutation>? queue,
    bool? online,
    bool? syncing,
    DateTime? lastSyncAt,
    ReplayResult? lastReplay,
  }) {
    return FieldOpsState(
      workOrders: workOrders ?? this.workOrders,
      assets: assets,
      technicians: technicians,
      serverCopies: serverCopies ?? this.serverCopies,
      baseCopies: baseCopies ?? this.baseCopies,
      queue: queue ?? this.queue,
      online: online ?? this.online,
      syncing: syncing ?? this.syncing,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      lastReplay: lastReplay ?? this.lastReplay,
      weeklyResolved: weeklyResolved,
      weeklyOpened: weeklyOpened,
    );
  }
}

class FieldOpsNotifier extends Notifier<FieldOpsState> {
  int _seq = 0;
  int _newOrderSeq = 2415;

  /// Server versions this device last saw. While offline the server copy can
  /// move on, so queued edits are based on these rather than the server copy.
  final Map<String, int> _knownVersions = {};

  DateTime get _now => ref.read(clockProvider)();

  @override
  FieldOpsState build() {
    final seed = SeedData(_now);
    final orders = seed.workOrders();
    return FieldOpsState(
      workOrders: orders,
      assets: seed.assets(),
      technicians: seed.technicians(),
      serverCopies: {for (final o in orders) o.id: o},
      baseCopies: const {},
      queue: const [],
      online: true,
      weeklyResolved: seed.weeklyResolved(),
      weeklyOpened: seed.weeklyOpened(),
    );
  }

  String _nextMutationId() => 'M-${(++_seq).toString().padLeft(3, '0')}';

  void _replaceOrder(WorkOrder updated) {
    state = state.copyWith(
      workOrders: [
        for (final o in state.workOrders) o.id == updated.id ? updated : o,
      ],
    );
  }

  /// Applies [change] locally. Online, the change goes straight to the server.
  /// Offline, it is queued with the server version it was based on.
  void _mutate(
    String orderId,
    MutationType type,
    String summary,
    WorkOrder Function(WorkOrder) change,
  ) {
    final current = state.orderById(orderId);
    if (current == null) return;
    final updated = change(current).copyWith(updatedAt: _now);

    if (state.online) {
      final pushed = updated.copyWith(version: current.version + 1);
      _replaceOrder(pushed);
      state = state.copyWith(
        serverCopies: {...state.serverCopies, orderId: pushed},
      );
      _knownVersions[orderId] = pushed.version;
      return;
    }

    final bases = {...state.baseCopies};
    bases.putIfAbsent(orderId, () => state.serverCopies[orderId] ?? current);
    final baseVersion =
        _knownVersions[orderId] ??
        (state.serverCopies[orderId] ?? current).version;
    final mutation = SyncMutation(
      id: _nextMutationId(),
      workOrderId: orderId,
      type: type,
      baseVersion: baseVersion,
      local: updated,
      queuedAt: _now,
      summary: summary,
    );
    _replaceOrder(updated);
    state = state.copyWith(
      queue: [...state.queue, mutation],
      baseCopies: bases,
    );
  }

  void changeStatus(String orderId, WorkOrderStatus to, {String? assignee}) {
    final order = state.orderById(orderId);
    if (order == null) return;
    if (!canTransition(order.status, to)) {
      throw InvalidTransition(order.status, to);
    }
    _mutate(
      orderId,
      MutationType.statusChange,
      '${order.status.label} to ${to.label}',
      (o) => applyTransition(o, to, now: _now, assignee: assignee),
    );
  }

  void assign(String orderId, String technician) {
    _mutate(
      orderId,
      MutationType.assignment,
      'Assigned to $technician',
      (o) => o.copyWith(assignee: technician),
    );
  }

  void toggleChecklistItem(String orderId, String itemId) {
    _mutate(orderId, MutationType.checklistToggle, 'Checklist item updated', (
      o,
    ) {
      return o.copyWith(
        checklist: [
          for (final c in o.checklist)
            c.id == itemId ? c.copyWith(done: !c.done) : c,
        ],
      );
    });
  }

  void logPart(String orderId, PartUsage part) {
    _mutate(
      orderId,
      MutationType.partLogged,
      '${part.name} x${part.quantity}',
      (o) {
        final parts = [...o.parts];
        final i = parts.indexWhere((p) => p.sku == part.sku);
        if (i < 0) {
          parts.add(part);
        } else {
          parts[i] = parts[i].copyWith(
            quantity: parts[i].quantity + part.quantity,
          );
        }
        return o.copyWith(parts: parts);
      },
    );
  }

  void editDetails(
    String orderId, {
    String? title,
    String? description,
    Priority? priority,
  }) {
    _mutate(
      orderId,
      MutationType.detailsEdit,
      'Details edited',
      (o) => o.copyWith(
        title: title,
        description: description,
        priority: priority,
        slaDueAt: priority == null ? null : o.createdAt.add(priority.slaWindow),
      ),
    );
  }

  WorkOrder createWorkOrder({
    required String title,
    required String description,
    required String assetId,
    required Priority priority,
    String? assignee,
  }) {
    final asset = state.assetById(assetId);
    final now = _now;
    final order = WorkOrder(
      id: 'WO-${_newOrderSeq++}',
      title: title,
      description: description,
      assetId: assetId,
      site: asset?.site ?? 'Unassigned site',
      priority: priority,
      status: assignee == null
          ? WorkOrderStatus.open
          : WorkOrderStatus.dispatched,
      assignee: assignee,
      createdAt: now,
      slaDueAt: now.add(priority.slaWindow),
      checklist: const [
        ChecklistItem(id: 'c1', label: 'Site safety check and permit'),
        ChecklistItem(id: 'c2', label: 'Diagnose fault'),
        ChecklistItem(id: 'c3', label: 'Repair and test'),
        ChecklistItem(id: 'c4', label: 'Clean up and sign off'),
      ],
    );

    if (state.online) {
      state = state.copyWith(
        workOrders: [order, ...state.workOrders],
        serverCopies: {...state.serverCopies, order.id: order},
      );
    } else {
      state = state.copyWith(
        workOrders: [order, ...state.workOrders],
        queue: [
          ...state.queue,
          SyncMutation(
            id: _nextMutationId(),
            workOrderId: order.id,
            type: MutationType.created,
            baseVersion: 0,
            local: order,
            queuedAt: now,
            summary: 'Created ${order.id}',
          ),
        ],
      );
    }
    return order;
  }

  /// Switches between online and offline. Going offline also simulates the
  /// dispatcher editing one order on the server, so the next replay has a
  /// real conflict to preview.
  void setOnline(bool online) {
    if (online == state.online) return;
    if (!online) {
      _knownVersions
        ..clear()
        ..addAll({
          for (final e in state.serverCopies.entries) e.key: e.value.version,
        });
      final server = {...state.serverCopies};
      final target = server['WO-2405'];
      if (target != null && !state.baseCopies.containsKey(target.id)) {
        server[target.id] = target.copyWith(
          priority: Priority.high,
          assignee: 'Tomasz Nowak',
          version: target.version + 1,
          updatedAt: _now,
        );
      }
      // Remember what the device last saw so replays can do a three-way diff.
      final bases = {...state.baseCopies};
      for (final e in state.serverCopies.entries) {
        bases.putIfAbsent(e.key, () => e.value);
      }
      state = state.copyWith(
        online: false,
        serverCopies: server,
        baseCopies: bases,
      );
    } else {
      state = state.copyWith(online: true);
    }
  }

  /// Replays queued mutations in order. A mutation conflicts when the server
  /// copy moved past the version the edit was based on and both sides changed
  /// the same field.
  Future<ReplayResult> replayQueue({Duration stepDelay = Duration.zero}) async {
    if (!state.online || state.syncing) {
      return ReplayResult(applied: 0, conflicts: state.conflictCount);
    }
    state = state.copyWith(syncing: true);
    var applied = 0;
    var conflicts = 0;
    final blocked = <String>{};

    final ids = [for (final m in state.queue) m.id];
    for (final id in ids) {
      final m = state.queue.where((q) => q.id == id).firstOrNull;
      if (m == null ||
          m.state == MutationState.synced ||
          m.state == MutationState.discarded) {
        continue;
      }
      if (m.state == MutationState.conflict ||
          blocked.contains(m.workOrderId)) {
        if (m.state == MutationState.conflict) conflicts++;
        continue;
      }
      if (stepDelay > Duration.zero) await Future<void>.delayed(stepDelay);

      final server = state.serverCopies[m.workOrderId];
      if (m.type == MutationType.created || server == null) {
        final pushed = m.local.copyWith(version: 1);
        m.state = MutationState.synced;
        _replaceOrder(pushed);
        state = state.copyWith(
          serverCopies: {...state.serverCopies, m.workOrderId: pushed},
          queue: [...state.queue],
        );
        applied++;
        continue;
      }

      if (server.version != m.baseVersion) {
        final base = state.baseCopies[m.workOrderId] ?? server;
        final latestLocal = state.orderById(m.workOrderId) ?? m.local;
        if (const ConflictResolver().hasConflict(base, latestLocal, server)) {
          m.state = MutationState.conflict;
          m.remote = server;
          blocked.add(m.workOrderId);
          conflicts++;
          state = state.copyWith(queue: [...state.queue]);
          continue;
        }
        // Server moved on but on different fields, so merge quietly.
        final merged = const ConflictResolver()
            .merge(base, latestLocal, server)
            .copyWith(version: server.version + 1);
        m.state = MutationState.synced;
        _rebasePending(m.workOrderId, m.baseVersion, merged.version);
        _replaceOrder(merged);
        state = state.copyWith(
          serverCopies: {...state.serverCopies, m.workOrderId: merged},
          queue: [...state.queue],
        );
        applied++;
        continue;
      }

      final pushed = m.local.copyWith(version: server.version + 1);
      m.state = MutationState.synced;
      _rebasePending(m.workOrderId, m.baseVersion, pushed.version);
      _replaceOrder(pushed);
      state = state.copyWith(
        serverCopies: {...state.serverCopies, m.workOrderId: pushed},
        queue: [...state.queue],
      );
      applied++;
    }

    final result = ReplayResult(applied: applied, conflicts: conflicts);
    state = state.copyWith(
      syncing: false,
      lastSyncAt: _now,
      lastReplay: result,
    );
    return result;
  }

  /// Later queued edits of the same order still carry the old base version.
  /// Once an edit is pushed, move their base up to the new server version so
  /// they are not flagged as conflicts with our own earlier change.
  void _rebasePending(String orderId, int oldVersion, int newVersion) {
    for (final q in state.queue) {
      if (q.workOrderId == orderId &&
          q.state == MutationState.pending &&
          q.baseVersion == oldVersion) {
        q.baseVersion = newVersion;
      }
    }
  }

  List<FieldDiff> conflictPreview(SyncMutation m) {
    final remote = m.remote ?? state.serverCopies[m.workOrderId];
    final local = state.orderById(m.workOrderId) ?? m.local;
    if (remote == null) return const [];
    final base = state.baseCopies[m.workOrderId] ?? remote;
    return const ConflictResolver().diff(base, local, remote);
  }

  void resolveConflict(String mutationId, ConflictResolution choice) {
    final m = state.queue.where((q) => q.id == mutationId).firstOrNull;
    if (m == null || m.state != MutationState.conflict) return;
    final remote = m.remote ?? state.serverCopies[m.workOrderId];
    final local = state.orderById(m.workOrderId) ?? m.local;
    if (remote == null) return;
    final base = state.baseCopies[m.workOrderId] ?? remote;
    final resolved = const ConflictResolver().resolve(
      choice,
      base,
      local,
      remote,
    );
    final pushed = resolved.copyWith(version: remote.version + 1);

    for (final q in state.queue) {
      if (q.workOrderId != m.workOrderId) continue;
      if (q.state == MutationState.conflict ||
          q.state == MutationState.pending) {
        q.state = choice == ConflictResolution.keepRemote
            ? MutationState.discarded
            : MutationState.synced;
      }
    }
    final bases = {...state.baseCopies}..remove(m.workOrderId);
    _replaceOrder(pushed);
    state = state.copyWith(
      serverCopies: {...state.serverCopies, m.workOrderId: pushed},
      queue: [...state.queue],
      baseCopies: bases,
    );
  }

  void clearSettled() {
    state = state.copyWith(
      queue: state.queue
          .where(
            (m) =>
                m.state == MutationState.pending ||
                m.state == MutationState.conflict,
          )
          .toList(),
    );
  }
}

final fieldOpsProvider = NotifierProvider<FieldOpsNotifier, FieldOpsState>(
  FieldOpsNotifier.new,
);

class ThemeModeNotifier extends Notifier<bool> {
  /// True for dark mode.
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final darkModeProvider = NotifierProvider<ThemeModeNotifier, bool>(
  ThemeModeNotifier.new,
);
