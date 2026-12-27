import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/models/models.dart';
import '../../../core/state/field_ops_store.dart';
import '../../../shared/widgets/common.dart';
import 'assets_screen.dart';

class AssetDetailScreen extends ConsumerWidget {
  const AssetDetailScreen({super.key, required this.assetId});

  final String assetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fieldOpsProvider);
    final asset = state.assetById(assetId);
    if (asset == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Asset $assetId was not found.'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/assets'),
              child: const Text('Back to assets'),
            ),
          ],
        ),
      );
    }
    final now = ref.read(clockProvider)();
    final orders = state.workOrders
        .where((o) => o.assetId == asset.id)
        .toList();

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EntranceMotion(child: _AssetHeaderCard(asset: asset)),
        const SizedBox(height: 14),
        EntranceMotion(
          index: 1,
          child: _ScheduleCard(asset: asset, now: now),
        ),
        const SizedBox(height: 14),
        EntranceMotion(
          index: 2,
          child: _LinkedOrders(orders: orders, now: now),
        ),
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EntranceMotion(index: 1, child: AssetTagPanel(asset: asset)),
        const SizedBox(height: 14),
        EntranceMotion(index: 2, child: _HistoryTimeline(asset: asset)),
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back to assets',
                onPressed: () => context.go('/assets'),
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  asset.name,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth < 900) {
                return Column(
                  children: [
                    left.children.first,
                    const SizedBox(height: 14),
                    right.children.first,
                    const SizedBox(height: 14),
                    left.children[2],
                    const SizedBox(height: 14),
                    right.children[2],
                    const SizedBox(height: 14),
                    left.children[4],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: left),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: right),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AssetHeaderCard extends StatelessWidget {
  const _AssetHeaderCard({required this.asset});
  final Asset asset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget spec(String k, String v) => SizedBox(
      width: 170,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            k,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          Text(
            v,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Hero(
                  tag: 'asset-${asset.id}',
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.teal.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      categoryIcon(asset.category),
                      color: AppColors.teal,
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asset.tag,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        '${asset.category.label} · ${asset.site}',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                HealthRing(score: asset.healthScore, size: 64, stroke: 6),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 14,
              children: [
                spec('Location', asset.location),
                spec('Manufacturer', asset.manufacturer),
                spec('Model', asset.model),
                spec('Installed', formatDate(asset.installedOn)),
                spec(
                  'Health',
                  asset.healthScore >= 80
                      ? 'Good'
                      : (asset.healthScore >= 60 ? 'Watch' : 'Poor'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.asset, required this.now});
  final Asset asset;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final due = asset.nextServiceDue;
    final elapsed = now.difference(asset.lastServicedOn).inDays;
    final frac = (elapsed / asset.serviceIntervalDays).clamp(0.0, 1.0);
    final overdue = due.isBefore(now);
    final color = overdue
        ? AppColors.red
        : (frac > 0.8 ? AppColors.amber : AppColors.teal);
    return SectionCard(
      title: 'Maintenance schedule',
      trailing: Pill(
        label: overdue ? 'Overdue' : 'On schedule',
        color: overdue ? AppColors.red : AppColors.green,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Every ${asset.serviceIntervalDays} days',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '$elapsed of ${asset.serviceIntervalDays} days elapsed',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: frac),
            duration: const Duration(milliseconds: 800),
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Last serviced ${formatDate(asset.lastServicedOn)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                'Due ${formatDate(due)}',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LinkedOrders extends StatelessWidget {
  const _LinkedOrders({required this.orders, required this.now});
  final List<WorkOrder> orders;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SectionCard(
      title: 'Work orders for this asset',
      child: orders.isEmpty
          ? Text(
              'No work orders recorded.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            )
          : Column(
              children: [
                for (final o in orders)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => context.go('/work-orders/${o.id}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 4,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 70,
                            child: Text(
                              o.id,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              o.title,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(o.status),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// QR-style asset tag used for field inspection. The pattern is derived from
/// the tag text so each asset gets a stable, distinct code.
class AssetTagPanel extends StatefulWidget {
  const AssetTagPanel({super.key, required this.asset});
  final Asset asset;

  @override
  State<AssetTagPanel> createState() => _AssetTagPanelState();
}

class _AssetTagPanelState extends State<AssetTagPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  final Set<String> _checked = {};

  static const _inspection = [
    'Tag readable and fixed in place',
    'No visible leaks or damage',
    'Guards and covers secured',
    'Local gauges within normal range',
  ];

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  void _simulateScan() {
    _scan.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.asset;
    final scheme = Theme.of(context).colorScheme;
    return SectionCard(
      title: 'Asset tag inspection',
      trailing: IconButton(
        tooltip: 'Simulate scan',
        onPressed: _simulateScan,
        icon: const Icon(Icons.qr_code_scanner, size: 20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: AnimatedBuilder(
                animation: _scan,
                builder: (context, _) => CustomPaint(
                  size: const Size(150, 150),
                  painter: AssetTagPainter(
                    data: '${a.id}|${a.tag}',
                    scan: _scan.value,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              a.tag,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Center(
            child: Text(
              '${a.site} · ${a.location}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 6),
          for (final item in _inspection)
            InkWell(
              onTap: () => setState(() {
                if (!_checked.remove(item)) _checked.add(item);
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, anim) =>
                          ScaleTransition(scale: anim, child: child),
                      child: Icon(
                        _checked.contains(item)
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        key: ValueKey(_checked.contains(item)),
                        size: 20,
                        color: _checked.contains(item)
                            ? AppColors.teal
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(item, style: const TextStyle(fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            '${_checked.length} of ${_inspection.length} inspection points checked',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class AssetTagPainter extends CustomPainter {
  AssetTagPainter({required this.data, required this.scan});

  final String data;
  final double scan;
  static const modules = 21;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / modules;
    final dark = Paint()..color = const Color(0xFF0F172A);

    var seed = 0x811c9dc5;
    for (final unit in data.codeUnits) {
      seed ^= unit;
      seed = (seed * 0x01000193) & 0x7fffffff;
    }
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed >> 16;
    }

    bool finder(int x, int y, int ox, int oy) {
      final dx = x - ox;
      final dy = y - oy;
      if (dx < 0 || dy < 0 || dx > 6 || dy > 6) return false;
      final edge = dx == 0 || dy == 0 || dx == 6 || dy == 6;
      final core = dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4;
      return edge || core;
    }

    bool inFinderZone(int x, int y) =>
        (x < 8 && y < 8) ||
        (x >= modules - 8 && y < 8) ||
        (x < 8 && y >= modules - 8);

    for (var y = 0; y < modules; y++) {
      for (var x = 0; x < modules; x++) {
        bool on;
        if (inFinderZone(x, y)) {
          on =
              finder(x, y, 0, 0) ||
              finder(x, y, modules - 7, 0) ||
              finder(x, y, 0, modules - 7);
        } else if (x == 6 || y == 6) {
          on = (x + y).isEven;
        } else {
          on = next().isEven;
        }
        if (on) {
          canvas.drawRect(
            Rect.fromLTWH(x * cell, y * cell, cell + 0.3, cell + 0.3),
            dark,
          );
        }
      }
    }

    if (scan > 0 && scan < 1) {
      final y = size.height * scan;
      final paint = Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x000F766E), Color(0xCC14B8A6), Color(0x000F766E)],
        ).createShader(Rect.fromLTWH(0, y - 6, size.width, 12));
      canvas.drawRect(Rect.fromLTWH(0, y - 6, size.width, 12), paint);
    }
  }

  @override
  bool shouldRepaint(covariant AssetTagPainter old) =>
      old.data != data || old.scan != scan;
}

class _HistoryTimeline extends StatelessWidget {
  const _HistoryTimeline({required this.asset});
  final Asset asset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final history = [...asset.history]
      ..sort((a, b) => b.date.compareTo(a.date));
    return SectionCard(
      title: 'Service history',
      child: history.isEmpty
          ? Text(
              'No service history.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            )
          : Column(
              children: [
                for (var i = 0; i < history.length; i++)
                  EntranceMotion(
                    index: i + 2,
                    offset: 8,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 22,
                            child: Column(
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(top: 4),
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: i == 0
                                        ? AppColors.teal
                                        : scheme.surface,
                                    border: Border.all(
                                      color: AppColors.teal,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                if (i < history.length - 1)
                                  Expanded(
                                    child: Container(
                                      width: 2,
                                      color: scheme.outlineVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    formatDate(history[i].date),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    history[i].summary,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${history[i].technician} · ${history[i].workOrderId}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
