import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/models/models.dart';
import '../../../core/state/field_ops_store.dart';
import '../../../shared/widgets/common.dart';

IconData categoryIcon(AssetCategory c) => switch (c) {
  AssetCategory.generator => Icons.bolt_outlined,
  AssetCategory.hvac => Icons.ac_unit_outlined,
  AssetCategory.pump => Icons.water_drop_outlined,
  AssetCategory.switchgear => Icons.electrical_services_outlined,
};

Color healthColor(int score) => score >= 80
    ? AppColors.green
    : (score >= 60 ? AppColors.amber : AppColors.red);

class AssetsScreen extends ConsumerStatefulWidget {
  const AssetsScreen({super.key});

  @override
  ConsumerState<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends ConsumerState<AssetsScreen> {
  String _query = '';
  AssetCategory? _category;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fieldOpsProvider);
    final now = ref.read(clockProvider)();
    final q = _query.toLowerCase();
    final assets = state.assets.where((a) {
      if (_category != null && a.category != _category) return false;
      if (q.isEmpty) return true;
      return '${a.tag} ${a.name} ${a.site} ${a.manufacturer} ${a.model}'
          .toLowerCase()
          .contains(q);
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Asset registry',
            subtitle:
                '${state.assets.length} assets across ${state.assets.map((a) => a.site).toSet().length} sites',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  key: const Key('asset-search'),
                  decoration: const InputDecoration(
                    hintText: 'Search tag, name, site or model',
                    prefixIcon: Icon(Icons.search, size: 20),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              ChoiceChip(
                label: const Text('All'),
                selected: _category == null,
                onSelected: (_) => setState(() => _category = null),
              ),
              for (final c in AssetCategory.values)
                ChoiceChip(
                  avatar: Icon(categoryIcon(c), size: 16),
                  label: Text(c.label),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final columns = c.maxWidth >= 1200
                  ? 4
                  : (c.maxWidth >= 860 ? 3 : (c.maxWidth >= 540 ? 2 : 1));
              const gap = 14.0;
              final w = (c.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 0; i < assets.length; i++)
                    SizedBox(
                      width: w,
                      child: EntranceMotion(
                        key: ValueKey(assets[i].id),
                        index: i,
                        child: AssetCard(
                          asset: assets[i],
                          now: now,
                          openOrders: state.workOrders
                              .where(
                                (o) => o.assetId == assets[i].id && !o.isClosed,
                              )
                              .length,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (assets.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  'No assets match.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class HealthRing extends StatelessWidget {
  const HealthRing({
    super.key,
    required this.score,
    this.size = 52,
    this.stroke = 5,
  });

  final int score;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final color = healthColor(score);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: score / 100),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: v,
              strokeWidth: stroke,
              color: color,
              backgroundColor: color.withValues(alpha: 0.14),
              strokeCap: StrokeCap.round,
            ),
            Center(
              child: Text(
                '${(v * 100).round()}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: size * 0.28,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AssetCard extends StatefulWidget {
  const AssetCard({
    super.key,
    required this.asset,
    required this.now,
    required this.openOrders,
  });

  final Asset asset;
  final DateTime now;
  final int openOrders;

  @override
  State<AssetCard> createState() => _AssetCardState();
}

class _AssetCardState extends State<AssetCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.asset;
    final scheme = Theme.of(context).colorScheme;
    final due = a.nextServiceDue;
    final overdue = due.isBefore(widget.now);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _hover
                ? scheme.primary.withValues(alpha: 0.5)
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
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => context.go('/assets/${a.id}'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Hero(
                        tag: 'asset-${a.id}',
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.teal.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            categoryIcon(a.category),
                            color: AppColors.teal,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${a.tag} · ${a.site}',
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      HealthRing(score: a.healthScore, size: 46),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(
                        Icons.event_outlined,
                        size: 15,
                        color: overdue
                            ? AppColors.red
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          overdue
                              ? 'Service overdue since ${formatDate(due)}'
                              : 'Next service ${formatDate(due)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: overdue
                                ? AppColors.red
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.assignment_outlined,
                        size: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${widget.openOrders} open work order${widget.openOrders == 1 ? '' : 's'}',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
