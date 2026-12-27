import 'package:fieldops_flutter_suite/core/domain/work_order_workflow.dart';
import 'package:fieldops_flutter_suite/core/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

WorkOrder order({
  WorkOrderStatus status = WorkOrderStatus.open,
  String? assignee,
}) {
  final created = DateTime(2026, 12, 1, 8);
  return WorkOrder(
    id: 'WO-1',
    title: 'Pump seal leak',
    description: '',
    assetId: 'AST-005',
    site: 'Water Treatment',
    priority: Priority.medium,
    status: status,
    assignee: assignee,
    createdAt: created,
    slaDueAt: created.add(const Duration(hours: 48)),
  );
}

void main() {
  final now = DateTime(2026, 12, 1, 10);

  group('work order transitions', () {
    test('follows the dispatch flow', () {
      expect(
        canTransition(WorkOrderStatus.open, WorkOrderStatus.dispatched),
        isTrue,
      );
      expect(
        canTransition(WorkOrderStatus.dispatched, WorkOrderStatus.inProgress),
        isTrue,
      );
      expect(
        canTransition(
          WorkOrderStatus.inProgress,
          WorkOrderStatus.awaitingParts,
        ),
        isTrue,
      );
      expect(
        canTransition(
          WorkOrderStatus.awaitingParts,
          WorkOrderStatus.inProgress,
        ),
        isTrue,
      );
      expect(
        canTransition(WorkOrderStatus.inProgress, WorkOrderStatus.closed),
        isTrue,
      );
    });

    test('blocks skipping straight from open to in progress', () {
      expect(
        canTransition(WorkOrderStatus.open, WorkOrderStatus.inProgress),
        isFalse,
      );
      expect(
        canTransition(WorkOrderStatus.open, WorkOrderStatus.awaitingParts),
        isFalse,
      );
      expect(
        () => applyTransition(order(), WorkOrderStatus.inProgress, now: now),
        throwsA(isA<InvalidTransition>()),
      );
    });

    test('closed orders can only be reopened', () {
      expect(nextStatuses(WorkOrderStatus.closed), [WorkOrderStatus.open]);
    });

    test('same status is not a transition', () {
      expect(
        canTransition(WorkOrderStatus.open, WorkOrderStatus.open),
        isFalse,
      );
    });

    test('closing stamps closedAt and reopening clears it', () {
      final closed = applyTransition(
        order(status: WorkOrderStatus.inProgress),
        WorkOrderStatus.closed,
        now: now,
      );
      expect(closed.closedAt, now);

      final reopened = applyTransition(
        closed,
        WorkOrderStatus.open,
        now: now.add(const Duration(hours: 1)),
      );
      expect(reopened.status, WorkOrderStatus.open);
      expect(reopened.closedAt, isNull);
    });

    test('dispatch can set the assignee', () {
      final dispatched = applyTransition(
        order(),
        WorkOrderStatus.dispatched,
        now: now,
        assignee: 'Sara Malik',
      );
      expect(dispatched.assignee, 'Sara Malik');
      expect(dispatched.status, WorkOrderStatus.dispatched);
    });
  });
}
