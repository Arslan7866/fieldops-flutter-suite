import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/domain/sla_calculator.dart';
import '../../../core/models/models.dart';
import '../../../core/state/field_ops_store.dart';
import '../../../shared/widgets/common.dart';

const _sla = SlaCalculator();

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fieldOpsProvider);
    final now = ref.read(clockProvider)();
    final orders = state.workOrders;
    final active = orders.where((o) => !o.isClosed).length;
    final compliance = _sla.compliancePercent(orders, now);
    final avgHealth = state.assets.isEmpty
        ? 0.0
        : state.assets.map((a) => a.healthScore).reduce((a, b) => a + b) /
              state.assets.length;
    final criticalAssets = state.assets.where((a) => a.healthScore < 60).length;

    final kpis = [
      _KpiData(
        label: 'Active work orders',
        value: active.toDouble(),
        suffix: '',
        icon: Icons.assignment_outlined,
        color: AppColors.teal,
        footnote:
            '${orders.where((o) => o.status == WorkOrderStatus.open).length} waiting for dispatch',
        progress: orders.isEmpty ? 0 : active / orders.length,
      ),
      _KpiData(
        label: 'SLA compliance',
        value: compliance,
        suffix: '%',
        decimals: 1,
        icon: Icons.verified_outlined,
        color: compliance >= 85 ? AppColors.green : AppColors.amber,
        footnote:
            '${orders.where((o) => _sla.read(o, now).isBreached).length} breached or missed',
        progress: compliance / 100,
      ),
      _KpiData(
        label: 'Equipment uptime',
        value: avgHealth,
        suffix: '%',
        decimals: 1,
        icon: Icons.speed_outlined,
        color: AppColors.blue,
        footnote:
            '$criticalAssets asset${criticalAssets == 1 ? '' : 's'} below health 60',
        progress: avgHealth / 100,
      ),
      _KpiData(
        label: 'Pending offline syncs',
        value: state.pendingSyncs.toDouble(),
        suffix: '',
        icon: Icons.sync_outlined,
        color: state.online ? AppColors.slate500 : AppColors.amber,
        footnote: state.online
            ? (state.conflictCount > 0
                  ? '${state.conflictCount} conflict(s) to resolve'
                  : 'All changes pushed')
            : 'Offline, changes held locally',
        progress: state.pendingSyncs == 0
            ? 0
            : math.min(1, state.pendingSyncs / 10),
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Operations dashboard',
            subtitle: 'North Yard, Head Office and Water Treatment sites',
            actions: [
              OutlinedButton.icon(
                onPressed: () => context.go('/work-orders'),
                icon: const Icon(Icons.view_kanban_outlined, size: 18),
                label: const Text('Dispatch board'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final columns = c.maxWidth >= 1100
                  ? 4
                  : (c.maxWidth >= 560 ? 2 : 1);
              const gap = 14.0;
              final w = (c.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 0; i < kpis.length; i++)
                    SizedBox(
                      width: w,
                      child: EntranceMotion(
                        index: i,
                        child: _KpiCard(data: kpis[i]),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth >= 980;
              final chart = EntranceMotion(
                index: 4,
                child: SectionCard(
                  title: 'Tickets opened vs resolved, last 7 days',
                  trailing: const _ChartLegend(),
                  child: SizedBox(
                    height: 210,
                    child: WeeklyResolutionChart(
                      resolved: state.weeklyResolved,
                      opened: state.weeklyOpened,
                      endDate: now,
                    ),
                  ),
                ),
              );
              final priority = EntranceMotion(
                index: 5,
                child: SectionCard(
                  title: 'Open orders by priority',
                  child: PriorityBreakdown(
                    orders: orders.where((o) => !o.isClosed).toList(),
                  ),
                ),
              );
              if (!wide) {
                return Column(
                  children: [chart, const SizedBox(height: 14), priority],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: chart),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: priority),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth >= 980;
              final workload = EntranceMotion(
                index: 6,
                child: SectionCard(
                  title: 'Technician workload',
                  child: TechnicianWorkload(
                    technicians: state.technicians,
                    orders: orders,
                  ),
                ),
              );
              final attention = EntranceMotion(
                index: 7,
                child: SectionCard(
                  title: 'SLA attention',
                  trailing: TextButton(
                    onPressed: () => context.go('/work-orders'),
                    child: const Text('View all'),
                  ),
                  child: _SlaAttention(orders: orders, now: now),
                ),
              );
              if (!wide) {
                return Column(
                  children: [workload, const SizedBox(height: 14), attention],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: workload),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: attention),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _KpiData {
  const _KpiData({
    required this.label,
    required this.value,
    required this.suffix,
    required this.icon,
    required this.color,
    required this.footnote,
    required this.progress,
    this.decimals = 0,
  });

  final String label;
  final double value;
  final String suffix;
  final IconData icon;
  final Color color;
  final String footnote;
  final double progress;
  final int decimals;
}

class _KpiCard extends StatefulWidget {
  const _KpiCard({required this.data});
  final _KpiData data;

  @override
  State<_KpiCard> createState() => _KpiCardState();
}

class _KpiCardState extends State<_KpiCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _hover
                ? d.color.withValues(alpha: 0.5)
                : scheme.outlineVariant,
          ),
          boxShadow: _hover
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const [],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: d.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(d.icon, size: 19, color: d.color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    d.label,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: d.value),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Text(
                '${v.toStringAsFixed(d.decimals)}${d.suffix}',
                style: text.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: d.progress.clamp(0, 1).toDouble()),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 5,
                  color: d.color,
                  backgroundColor: d.color.withValues(alpha: 0.12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              d.footnote,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        item(AppColors.teal, 'Resolved'),
        const SizedBox(width: 12),
        item(AppColors.slate500.withValues(alpha: 0.45), 'Opened'),
      ],
    );
  }
}

class WeeklyResolutionChart extends StatefulWidget {
  const WeeklyResolutionChart({
    super.key,
    required this.resolved,
    required this.opened,
    required this.endDate,
  });

  final List<int> resolved;
  final List<int> opened;
  final DateTime endDate;

  @override
  State<WeeklyResolutionChart> createState() => _WeeklyResolutionChartState();
}

class _WeeklyResolutionChartState extends State<WeeklyResolutionChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();
  int? _hoverIndex;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        final n = widget.resolved.length;
        return MouseRegion(
          onHover: (e) {
            final slot = c.maxWidth / n;
            final i = (e.localPosition.dx / slot).floor().clamp(0, n - 1);
            if (i != _hoverIndex) setState(() => _hoverIndex = i);
          },
          onExit: (_) => setState(() => _hoverIndex = null),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(
              size: Size(c.maxWidth, c.maxHeight),
              painter: _WeeklyChartPainter(
                resolved: widget.resolved,
                opened: widget.opened,
                progress: Curves.easeOutCubic.transform(_c.value),
                endDate: widget.endDate,
                hoverIndex: _hoverIndex,
                gridColor: scheme.outlineVariant,
                labelColor: scheme.onSurfaceVariant,
                tooltipBg: scheme.inverseSurface,
                tooltipFg: scheme.onInverseSurface,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WeeklyChartPainter extends CustomPainter {
  _WeeklyChartPainter({
    required this.resolved,
    required this.opened,
    required this.progress,
    required this.endDate,
    required this.hoverIndex,
    required this.gridColor,
    required this.labelColor,
    required this.tooltipBg,
    required this.tooltipFg,
  });

  final List<int> resolved;
  final List<int> opened;
  final double progress;
  final DateTime endDate;
  final int? hoverIndex;
  final Color gridColor;
  final Color labelColor;
  final Color tooltipBg;
  final Color tooltipFg;

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void paint(Canvas canvas, Size size) {
    const left = 28.0;
    const bottom = 26.0;
    const top = 8.0;
    final chartW = size.width - left;
    final chartH = size.height - bottom - top;
    final maxVal = [...resolved, ...opened].fold<int>(1, math.max);
    final step = maxVal <= 5 ? 1 : (maxVal / 4).ceil();
    final axisMax = ((maxVal / step).ceil()) * step;

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var v = 0; v <= axisMax; v += step) {
      final y = top + chartH - chartH * v / axisMax;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      _text(
        canvas,
        '$v',
        Offset(left - 8, y),
        labelColor,
        alignRight: true,
        centerY: true,
      );
    }

    final n = resolved.length;
    final slot = chartW / n;
    final barW = math.min(18.0, slot * 0.28);

    for (var i = 0; i < n; i++) {
      final cx = left + slot * i + slot / 2;
      // Stagger bars so they rise one after another.
      final local = ((progress * 1.4) - i * 0.06).clamp(0.0, 1.0);
      if (hoverIndex == i) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left + slot * i + 2, top, slot - 4, chartH),
            const Radius.circular(6),
          ),
          Paint()..color = labelColor.withValues(alpha: 0.07),
        );
      }
      void bar(double value, double x, Color color) {
        final h = chartH * value / axisMax * local;
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(x, top + chartH - h, barW, h),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        );
        canvas.drawRRect(rect, Paint()..color = color);
      }

      bar(
        opened[i].toDouble(),
        cx - barW - 2,
        AppColors.slate500.withValues(alpha: 0.4),
      );
      bar(resolved[i].toDouble(), cx + 2, AppColors.teal);

      final day = endDate.subtract(Duration(days: n - 1 - i));
      _text(
        canvas,
        _days[day.weekday - 1],
        Offset(cx, top + chartH + 8),
        labelColor,
        centerX: true,
      );
    }

    // Trend line over resolved counts.
    final line = Path();
    final points = <Offset>[];
    for (var i = 0; i < n; i++) {
      final cx = left + slot * i + slot / 2 + 2 + barW / 2;
      final y = top + chartH - chartH * resolved[i] / axisMax * progress;
      points.add(Offset(cx, y));
    }
    for (var i = 0; i < points.length; i++) {
      if (i == 0) {
        line.moveTo(points[i].dx, points[i].dy);
      } else {
        final prev = points[i - 1];
        final mid = (prev.dx + points[i].dx) / 2;
        line.cubicTo(
          mid,
          prev.dy,
          mid,
          points[i].dy,
          points[i].dx,
          points[i].dy,
        );
      }
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final p in points) {
      canvas.drawCircle(p, 3, Paint()..color = AppColors.amber);
    }

    final h = hoverIndex;
    if (h != null) {
      final label = 'Resolved ${resolved[h]}   Opened ${opened[h]}';
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: tooltipFg, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final cx = left + slot * h + slot / 2;
      final bx = (cx - tp.width / 2 - 8).clamp(
        left,
        size.width - tp.width - 16,
      );
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(bx, top, tp.width + 16, tp.height + 10),
        const Radius.circular(6),
      );
      canvas.drawRRect(rect, Paint()..color = tooltipBg);
      tp.paint(canvas, Offset(bx + 8, top + 5));
    }
  }

  void _text(
    Canvas canvas,
    String s,
    Offset at,
    Color color, {
    bool alignRight = false,
    bool centerX = false,
    bool centerY = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(color: color, fontSize: 11),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    var dx = at.dx;
    var dy = at.dy;
    if (alignRight) dx -= tp.width;
    if (centerX) dx -= tp.width / 2;
    if (centerY) dy -= tp.height / 2;
    tp.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant _WeeklyChartPainter old) =>
      old.progress != progress ||
      old.hoverIndex != hoverIndex ||
      old.gridColor != gridColor;
}

class PriorityBreakdown extends StatelessWidget {
  const PriorityBreakdown({super.key, required this.orders});
  final List<WorkOrder> orders;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = orders.length;
    return Column(
      children: [
        for (final p in Priority.values.reversed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Builder(
              builder: (context) {
                final count = orders.where((o) => o.priority == p).length;
                final frac = total == 0 ? 0.0 : count / total;
                return Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(
                        p.label,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Expanded(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: frac),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: v,
                            minHeight: 10,
                            color: priorityColor(p),
                            backgroundColor: scheme.surfaceContainerLow,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 34,
                      child: Text(
                        '$count',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '$total open orders across all sites',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class TechnicianWorkload extends StatelessWidget {
  const TechnicianWorkload({
    super.key,
    required this.technicians,
    required this.orders,
  });

  final List<Technician> technicians;
  final List<WorkOrder> orders;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final t in technicians)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Builder(
              builder: (context) {
                final assigned = orders
                    .where((o) => o.assignee == t.name && !o.isClosed)
                    .length;
                final load = (assigned / t.capacity).clamp(0.0, 1.0);
                final color = load >= 0.8
                    ? AppColors.red
                    : (load >= 0.5 ? AppColors.amber : AppColors.teal);
                return Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.teal.withValues(alpha: 0.12),
                      child: Text(
                        t.name.split(' ').map((s) => s[0]).take(2).join(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.teal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 150,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${t.trade}${t.onShift ? '' : ' · off shift'}',
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: load),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: v,
                            minHeight: 8,
                            color: color,
                            backgroundColor: scheme.surfaceContainerLow,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '$assigned/${t.capacity}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

class _SlaAttention extends StatelessWidget {
  const _SlaAttention({required this.orders, required this.now});
  final List<WorkOrder> orders;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows =
        orders
            .where((o) => !o.isClosed)
            .map((o) => (o, _sla.read(o, now)))
            .where((r) => r.$2.state != SlaState.onTrack)
            .toList()
          ..sort((a, b) => a.$2.remaining.compareTo(b.$2.remaining));
    if (rows.isEmpty) {
      return Text(
        'No orders close to their SLA deadline.',
        style: TextStyle(color: scheme.onSurfaceVariant),
      );
    }
    return Column(
      children: [
        for (final (o, reading) in rows.take(5))
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => context.go('/work-orders/${o.id}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${o.id} · ${o.site}',
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SlaBadge(reading: reading),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
