import 'package:fieldops_flutter_suite/core/domain/sla_calculator.dart';
import 'package:fieldops_flutter_suite/core/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

WorkOrder order({
  Priority priority = Priority.high,
  WorkOrderStatus status = WorkOrderStatus.open,
  required DateTime created,
  DateTime? closedAt,
}) {
  return WorkOrder(
    id: 'WO-1',
    title: 'Test',
    description: '',
    assetId: 'A',
    site: 'North Yard',
    priority: priority,
    status: status,
    createdAt: created,
    slaDueAt: created.add(priority.slaWindow),
    closedAt: closedAt,
  );
}

void main() {
  const sla = SlaCalculator();
  final created = DateTime(2026, 12, 1, 8);

  group('SLA calculator', () {
    test('deadline depends on priority', () {
      expect(
        sla.deadlineFor(Priority.critical, created),
        created.add(const Duration(hours: 4)),
      );
      expect(
        sla.deadlineFor(Priority.low, created),
        created.add(const Duration(hours: 72)),
      );
    });

    test('open order well before deadline is on track', () {
      final r = sla.read(
        order(created: created),
        created.add(const Duration(hours: 2)),
      );
      expect(r.state, SlaState.onTrack);
      expect(r.remaining, const Duration(hours: 22));
    });

    test('open order inside the due soon window', () {
      final r = sla.read(
        order(created: created),
        created.add(const Duration(hours: 23)),
      );
      expect(r.state, SlaState.dueSoon);
    });

    test('open order past deadline is breached', () {
      final r = sla.read(
        order(created: created),
        created.add(const Duration(hours: 25)),
      );
      expect(r.state, SlaState.breached);
      expect(r.remaining.isNegative, isTrue);
      expect(r.isBreached, isTrue);
    });

    test('closed orders are judged by close time', () {
      final met = order(
        status: WorkOrderStatus.closed,
        created: created,
        closedAt: created.add(const Duration(hours: 20)),
      );
      final missed = order(
        status: WorkOrderStatus.closed,
        created: created,
        closedAt: created.add(const Duration(hours: 30)),
      );
      final later = created.add(const Duration(days: 5));
      expect(sla.read(met, later).state, SlaState.metClosed);
      expect(sla.read(missed, later).state, SlaState.missedClosed);
    });

    test('compliance is the share of orders not breached', () {
      final now = created.add(const Duration(hours: 26));
      final orders = [
        order(created: created), // high, 24h window, breached
        order(priority: Priority.low, created: created), // on track
        order(priority: Priority.medium, created: created), // on track
        order(
          status: WorkOrderStatus.closed,
          created: created,
          closedAt: created.add(const Duration(hours: 3)),
        ),
      ];
      expect(sla.compliancePercent(orders, now), 75);
      expect(sla.compliancePercent(const [], now), 100);
    });

    test('formats remaining and overdue durations', () {
      expect(
        SlaCalculator.formatRemaining(const Duration(hours: 3, minutes: 5)),
        '3h 5m left',
      );
      expect(
        SlaCalculator.formatRemaining(const Duration(days: 2, hours: 1)),
        '2d 1h left',
      );
      expect(
        SlaCalculator.formatRemaining(const Duration(minutes: -45)),
        '45m over',
      );
    });
  });
}
