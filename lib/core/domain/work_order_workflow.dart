import '../models/models.dart';

/// Allowed status moves for a work order. Closing is only allowed once the
/// technician has the job in hand, and a closed order can be reopened to Open.
const Map<WorkOrderStatus, Set<WorkOrderStatus>> workOrderTransitions = {
  WorkOrderStatus.open: {WorkOrderStatus.dispatched, WorkOrderStatus.closed},
  WorkOrderStatus.dispatched: {
    WorkOrderStatus.inProgress,
    WorkOrderStatus.open,
    WorkOrderStatus.closed,
  },
  WorkOrderStatus.inProgress: {
    WorkOrderStatus.awaitingParts,
    WorkOrderStatus.closed,
  },
  WorkOrderStatus.awaitingParts: {
    WorkOrderStatus.inProgress,
    WorkOrderStatus.closed,
  },
  WorkOrderStatus.closed: {WorkOrderStatus.open},
};

bool canTransition(WorkOrderStatus from, WorkOrderStatus to) =>
    from != to && (workOrderTransitions[from]?.contains(to) ?? false);

List<WorkOrderStatus> nextStatuses(WorkOrderStatus from) =>
    WorkOrderStatus.values.where((s) => canTransition(from, s)).toList();

class InvalidTransition implements Exception {
  InvalidTransition(this.from, this.to);
  final WorkOrderStatus from;
  final WorkOrderStatus to;

  @override
  String toString() =>
      'Cannot move a work order from ${from.label} to ${to.label}';
}

/// Returns the order with its new status applied. Dispatching an unassigned
/// order requires [assignee]; closing stamps [closedAt].
WorkOrder applyTransition(
  WorkOrder order,
  WorkOrderStatus to, {
  required DateTime now,
  String? assignee,
}) {
  if (!canTransition(order.status, to)) {
    throw InvalidTransition(order.status, to);
  }
  final closing = to == WorkOrderStatus.closed;
  final reopening = order.isClosed && to == WorkOrderStatus.open;
  return order.copyWith(
    status: to,
    assignee: assignee,
    closedAt: closing ? now : null,
    clearClosedAt: !closing,
    clearAssignee: reopening ? false : false,
    updatedAt: now,
  );
}
