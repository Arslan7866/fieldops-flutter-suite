import '../models/models.dart';

enum SlaState { onTrack, dueSoon, breached, metClosed, missedClosed }

class SlaReading {
  const SlaReading(this.state, this.remaining);

  final SlaState state;

  /// Negative once the deadline has passed.
  final Duration remaining;

  bool get isBreached =>
      state == SlaState.breached || state == SlaState.missedClosed;
}

class SlaCalculator {
  const SlaCalculator({this.dueSoonWindow = const Duration(hours: 2)});

  final Duration dueSoonWindow;

  DateTime deadlineFor(Priority priority, DateTime createdAt) =>
      createdAt.add(priority.slaWindow);

  SlaReading read(WorkOrder order, DateTime now) {
    if (order.isClosed) {
      final closedAt = order.closedAt ?? now;
      final remaining = order.slaDueAt.difference(closedAt);
      return SlaReading(
        remaining.isNegative ? SlaState.missedClosed : SlaState.metClosed,
        remaining,
      );
    }
    final remaining = order.slaDueAt.difference(now);
    if (remaining.isNegative) return SlaReading(SlaState.breached, remaining);
    if (remaining <= dueSoonWindow) {
      return SlaReading(SlaState.dueSoon, remaining);
    }
    return SlaReading(SlaState.onTrack, remaining);
  }

  /// Share of orders that are within SLA, as a percentage. Closed orders count
  /// by whether they were closed before their deadline; open orders count as
  /// compliant until they breach.
  double compliancePercent(Iterable<WorkOrder> orders, DateTime now) {
    var total = 0;
    var compliant = 0;
    for (final order in orders) {
      total++;
      if (!read(order, now).isBreached) compliant++;
    }
    if (total == 0) return 100;
    return compliant * 100 / total;
  }

  static String formatRemaining(Duration d) {
    final abs = d.abs();
    final String text;
    if (abs.inDays >= 1) {
      text = '${abs.inDays}d ${abs.inHours % 24}h';
    } else if (abs.inHours >= 1) {
      text = '${abs.inHours}h ${abs.inMinutes % 60}m';
    } else {
      text = '${abs.inMinutes}m';
    }
    return d.isNegative ? '$text over' : '$text left';
  }
}
