import 'package:material_ui/material_ui.dart';

import '../../core/domain/sla_calculator.dart';
import '../../core/models/models.dart';
import '../../app/theme.dart';

Color priorityColor(Priority p) => switch (p) {
  Priority.critical => AppColors.red,
  Priority.high => AppColors.amber,
  Priority.medium => AppColors.blue,
  Priority.low => AppColors.slate500,
};

Color statusColor(WorkOrderStatus s) => switch (s) {
  WorkOrderStatus.open => AppColors.slate500,
  WorkOrderStatus.dispatched => AppColors.blue,
  WorkOrderStatus.inProgress => AppColors.teal,
  WorkOrderStatus.awaitingParts => AppColors.amber,
  WorkOrderStatus.closed => AppColors.green,
};

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.filled = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = filled
        ? Colors.white
        : (dark ? Color.lerp(color, Colors.white, 0.35)! : color);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: dark ? 0.22 : 0.11),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PriorityBadge extends StatelessWidget {
  const PriorityBadge(this.priority, {super.key});
  final Priority priority;

  @override
  Widget build(BuildContext context) =>
      Pill(label: priority.label, color: priorityColor(priority));
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final WorkOrderStatus status;

  @override
  Widget build(BuildContext context) =>
      Pill(label: status.label, color: statusColor(status));
}

class SlaBadge extends StatelessWidget {
  const SlaBadge({super.key, required this.reading});
  final SlaReading reading;

  @override
  Widget build(BuildContext context) {
    final (color, icon, text) = switch (reading.state) {
      SlaState.onTrack => (
        AppColors.slate500,
        Icons.schedule,
        'SLA ${SlaCalculator.formatRemaining(reading.remaining)}',
      ),
      SlaState.dueSoon => (
        AppColors.amber,
        Icons.timer_outlined,
        'SLA ${SlaCalculator.formatRemaining(reading.remaining)}',
      ),
      SlaState.breached => (
        AppColors.red,
        Icons.warning_amber_rounded,
        'SLA ${SlaCalculator.formatRemaining(reading.remaining)}',
      ),
      SlaState.metClosed => (
        AppColors.green,
        Icons.check_circle_outline,
        'Met SLA',
      ),
      SlaState.missedClosed => (
        AppColors.red,
        Icons.cancel_outlined,
        'Missed SLA',
      ),
    };
    return Pill(label: text, color: color, icon: icon);
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.all(16),
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              subtitle!,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 620 && actions.isNotEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: heading),
            for (final a in actions)
              Padding(padding: const EdgeInsets.only(left: 8), child: a),
          ],
        );
      },
    );
  }
}

/// Fades and slides its child in, optionally delayed by [index] for a stagger.
class EntranceMotion extends StatefulWidget {
  const EntranceMotion({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 12,
  });

  final Widget child;
  final int index;
  final double offset;

  @override
  State<EntranceMotion> createState() => _EntranceMotionState();
}

class _EntranceMotionState extends State<EntranceMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: 60 * widget.index), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: Offset(0, widget.offset * (1 - _curve.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

String formatDate(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

String formatDateTime(DateTime d) =>
    '${formatDate(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
