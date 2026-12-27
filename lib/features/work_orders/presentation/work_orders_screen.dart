import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/domain/sla_calculator.dart';
import '../../../core/domain/work_order_workflow.dart';
import '../../../core/models/models.dart';
import '../../../core/state/field_ops_store.dart';
import '../../../shared/widgets/common.dart';
import 'work_order_form.dart';

const slaCalculator = SlaCalculator();

enum BoardView { board, list }

class WorkOrderFilter {
  const WorkOrderFilter({
    this.query = '',
    this.priority,
    this.site,
    this.assignee,
    this.status,
  });

  final String query;
  final Priority? priority;
  final String? site;
  final String? assignee;
  final WorkOrderStatus? status;

  bool get isEmpty =>
      query.isEmpty &&
      priority == null &&
      site == null &&
      assignee == null &&
      status == null;

  bool matches(WorkOrder o) {
    if (priority != null && o.priority != priority) return false;
    if (site != null && o.site != site) return false;
    if (assignee != null &&
        (assignee == '__none' ? o.assignee != null : o.assignee != assignee)) {
      return false;
    }
    if (status != null && o.status != status) return false;
    if (query.isNotEmpty) {
      final q = query.toLowerCase();
      final hay = '${o.id} ${o.title} ${o.site} ${o.assignee ?? ''}'
          .toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return true;
  }

  WorkOrderFilter copyWith({
    String? query,
    Priority? priority,
    bool clearPriority = false,
    String? site,
    bool clearSite = false,
    String? assignee,
    bool clearAssignee = false,
    WorkOrderStatus? status,
    bool clearStatus = false,
  }) {
    return WorkOrderFilter(
      query: query ?? this.query,
      priority: clearPriority ? null : (priority ?? this.priority),
      site: clearSite ? null : (site ?? this.site),
      assignee: clearAssignee ? null : (assignee ?? this.assignee),
      status: clearStatus ? null : (status ?? this.status),
    );
  }
}

class WorkOrdersScreen extends ConsumerStatefulWidget {
  const WorkOrdersScreen({super.key});

  @override
  ConsumerState<WorkOrdersScreen> createState() => _WorkOrdersScreenState();
}

class _WorkOrdersScreenState extends ConsumerState<WorkOrdersScreen> {
  BoardView _view = BoardView.board;
  WorkOrderFilter _filter = const WorkOrderFilter();

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fieldOpsProvider);
    final now = ref.read(clockProvider)();
    final orders = state.workOrders.where(_filter.matches).toList();
    final sites = state.workOrders.map((o) => o.site).toSet().toList()..sort();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Work orders',
            subtitle:
                '${orders.length} of ${state.workOrders.length} orders shown',
            actions: [
              SegmentedButton<BoardView>(
                segments: const [
                  ButtonSegment(
                    value: BoardView.board,
                    icon: Icon(Icons.view_kanban_outlined),
                    label: Text('Board'),
                  ),
                  ButtonSegment(
                    value: BoardView.list,
                    icon: Icon(Icons.table_rows_outlined),
                    label: Text('List'),
                  ),
                ],
                selected: {_view},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _view = s.first),
              ),
              FilledButton.icon(
                key: const Key('new-work-order'),
                onPressed: () => showWorkOrderForm(context, ref),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New work order'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _FilterBar(
            filter: _filter,
            sites: sites,
            technicians: state.technicians,
            onChanged: (f) => setState(() => _filter = f),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0.02, 0),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: _view == BoardView.board
                  ? KanbanBoard(
                      key: const ValueKey('board'),
                      orders: orders,
                      now: now,
                    )
                  : WorkOrderTable(
                      key: const ValueKey('list'),
                      orders: orders,
                      now: now,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filter,
    required this.sites,
    required this.technicians,
    required this.onChanged,
  });

  final WorkOrderFilter filter;
  final List<String> sites;
  final List<Technician> technicians;
  final ValueChanged<WorkOrderFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 260,
          child: TextField(
            key: const Key('wo-search'),
            decoration: const InputDecoration(
              hintText: 'Search id, title, site, technician',
              prefixIcon: Icon(Icons.search, size: 20),
            ),
            onChanged: (v) => onChanged(filter.copyWith(query: v)),
          ),
        ),
        _Dropdown<Priority>(
          hint: 'Priority',
          value: filter.priority,
          items: [
            for (final p in Priority.values)
              DropdownMenuItem(value: p, child: Text(p.label)),
          ],
          onChanged: (v) => onChanged(
            v == null
                ? filter.copyWith(clearPriority: true)
                : filter.copyWith(priority: v),
          ),
        ),
        _Dropdown<String>(
          hint: 'Site',
          value: filter.site,
          items: [
            for (final s in sites) DropdownMenuItem(value: s, child: Text(s)),
          ],
          onChanged: (v) => onChanged(
            v == null
                ? filter.copyWith(clearSite: true)
                : filter.copyWith(site: v),
          ),
        ),
        _Dropdown<String>(
          hint: 'Technician',
          value: filter.assignee,
          items: [
            const DropdownMenuItem(value: '__none', child: Text('Unassigned')),
            for (final t in technicians)
              DropdownMenuItem(value: t.name, child: Text(t.name)),
          ],
          onChanged: (v) => onChanged(
            v == null
                ? filter.copyWith(clearAssignee: true)
                : filter.copyWith(assignee: v),
          ),
        ),
        _Dropdown<WorkOrderStatus>(
          hint: 'Status',
          value: filter.status,
          items: [
            for (final s in WorkOrderStatus.values)
              DropdownMenuItem(value: s, child: Text(s.label)),
          ],
          onChanged: (v) => onChanged(
            v == null
                ? filter.copyWith(clearStatus: true)
                : filter.copyWith(status: v),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: filter.isEmpty
              ? const SizedBox.shrink()
              : TextButton.icon(
                  onPressed: () => onChanged(const WorkOrderFilter()),
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                  label: const Text('Clear'),
                ),
        ),
      ],
    );
  }
}

class _Dropdown<T> extends StatelessWidget {
  const _Dropdown({
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String hint;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        hint: Text(hint),
        items: [
          DropdownMenuItem<T>(
            value: null,
            child: Text('All ${hint.toLowerCase()}'),
          ),
          ...items,
        ],
        onChanged: onChanged,
      ),
    );
  }
}

class KanbanBoard extends ConsumerWidget {
  const KanbanBoard({super.key, required this.orders, required this.now});

  final List<WorkOrder> orders;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 12.0;
        final fit = c.maxWidth >= 1180;
        final colW = fit ? (c.maxWidth - gap * 4) / 5 : 270.0;
        final columns = [
          for (final s in WorkOrderStatus.values)
            SizedBox(
              width: colW,
              child: _KanbanColumn(
                status: s,
                orders: orders.where((o) => o.status == s).toList(),
                now: now,
              ),
            ),
        ];
        final row = Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < columns.length; i++) ...[
              if (i > 0) const SizedBox(width: gap),
              columns[i],
            ],
          ],
        );
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: fit
              ? row
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: row,
                ),
        );
      },
    );
  }
}

class _KanbanColumn extends ConsumerStatefulWidget {
  const _KanbanColumn({
    required this.status,
    required this.orders,
    required this.now,
  });

  final WorkOrderStatus status;
  final List<WorkOrder> orders;
  final DateTime now;

  @override
  ConsumerState<_KanbanColumn> createState() => _KanbanColumnState();
}

class _KanbanColumnState extends ConsumerState<_KanbanColumn> {
  final _listKey = GlobalKey<AnimatedListState>();
  late List<WorkOrder> _items = [...widget.orders];

  @override
  void didUpdateWidget(covariant _KanbanColumn oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncItems(widget.orders);
  }

  /// Diffs the new column contents against what is on screen and animates
  /// insertions, removals and in-place updates.
  void _syncItems(List<WorkOrder> next) {
    final nextIds = next.map((o) => o.id).toSet();
    for (var i = _items.length - 1; i >= 0; i--) {
      if (!nextIds.contains(_items[i].id)) {
        final removed = _items.removeAt(i);
        _listKey.currentState?.removeItem(
          i,
          (context, anim) => _AnimatedCardSlot(
            animation: anim,
            child: WorkOrderCard(order: removed, now: widget.now),
          ),
          duration: const Duration(milliseconds: 260),
        );
      }
    }
    for (var i = 0; i < next.length; i++) {
      final existing = _items.indexWhere((o) => o.id == next[i].id);
      if (existing < 0) {
        _items.insert(i, next[i]);
        _listKey.currentState?.insertItem(
          i,
          duration: const Duration(milliseconds: 320),
        );
      } else {
        _items[existing] = next[i];
      }
    }
    // Keep ordering in line with the source list.
    _items = [...next];
  }

  Future<void> _drop(WorkOrder order) async {
    if (order.status == widget.status) return;
    if (!canTransition(order.status, widget.status)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Cannot move ${order.id} from ${order.status.label} to ${widget.status.label}',
            ),
            behavior: SnackBarBehavior.floating,
            width: 420,
          ),
        );
      return;
    }
    String? assignee;
    if (widget.status == WorkOrderStatus.dispatched && order.assignee == null) {
      assignee = await pickTechnician(
        context,
        ref.read(fieldOpsProvider).technicians,
      );
      if (assignee == null) return;
    }
    ref
        .read(fieldOpsProvider.notifier)
        .changeStatus(order.id, widget.status, assignee: assignee);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = statusColor(widget.status);
    return DragTarget<WorkOrder>(
      onWillAcceptWithDetails: (d) => d.data.status != widget.status,
      onAcceptWithDetails: (d) => _drop(d.data),
      builder: (context, candidate, rejected) {
        final hovering = candidate.isNotEmpty;
        final allowed =
            hovering && canTransition(candidate.first!.status, widget.status);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: hovering
                ? (allowed
                      ? color.withValues(alpha: 0.10)
                      : AppColors.red.withValues(alpha: 0.07))
                : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hovering
                  ? (allowed ? color : AppColors.red)
                  : scheme.outlineVariant,
              width: hovering ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 8),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.status.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, a) =>
                          ScaleTransition(scale: a, child: child),
                      child: Container(
                        key: ValueKey(widget.orders.length),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Text(
                          '${widget.orders.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedList(
                  key: _listKey,
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  initialItemCount: _items.length,
                  itemBuilder: (context, i, anim) {
                    if (i >= _items.length) return const SizedBox.shrink();
                    return _AnimatedCardSlot(
                      animation: anim,
                      child: _DraggableCard(order: _items[i], now: widget.now),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnimatedCardSlot extends StatelessWidget {
  const _AnimatedCardSlot({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    return SizeTransition(
      sizeFactor: curved,
      child: FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0.08, 0),
            end: Offset.zero,
          ).animate(curved),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _DraggableCard extends StatelessWidget {
  const _DraggableCard({required this.order, required this.now});

  final WorkOrder order;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final card = WorkOrderCard(order: order, now: now);
    return Draggable<WorkOrder>(
      data: order,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Transform.translate(
        offset: const Offset(-120, -30),
        child: Transform.rotate(
          angle: 0.02,
          child: Material(
            color: Colors.transparent,
            child: SizedBox(
              width: 250,
              child: Opacity(opacity: 0.95, child: card),
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }
}

class WorkOrderCard extends StatefulWidget {
  const WorkOrderCard({super.key, required this.order, required this.now});

  final WorkOrder order;
  final DateTime now;

  @override
  State<WorkOrderCard> createState() => _WorkOrderCardState();
}

class _WorkOrderCardState extends State<WorkOrderCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final scheme = Theme.of(context).colorScheme;
    final reading = slaCalculator.read(o, widget.now);
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        transform: Matrix4.translationValues(0, _hover ? -2 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          boxShadow: _hover
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: _hover
                  ? scheme.primary.withValues(alpha: 0.45)
                  : scheme.outlineVariant,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => context.go('/work-orders/${o.id}'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Hero(
                        tag: 'wo-${o.id}',
                        child: Material(
                          color: Colors.transparent,
                          child: Text(
                            o.id,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      PriorityBadge(o.priority),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    o.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          o.site,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SlaBadge(reading: reading),
                      if (o.checklist.isNotEmpty)
                        Pill(
                          label: '${o.checklistDone}/${o.checklist.length}',
                          color: AppColors.slate500,
                          icon: Icons.checklist_rounded,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        o.assignee == null
                            ? Icons.person_off_outlined
                            : Icons.person_outline,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          o.assignee ?? 'Unassigned',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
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

class WorkOrderTable extends StatelessWidget {
  const WorkOrderTable({super.key, required this.orders, required this.now});

  final List<WorkOrder> orders;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (orders.isEmpty) {
      return Center(
        child: Text(
          'No work orders match these filters.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      );
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, c) {
          final compact = c.maxWidth < 760;
          return Column(
            children: [
              if (!compact)
                Container(
                  color: scheme.surfaceContainerLow,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: const Row(
                    children: [
                      SizedBox(width: 80, child: _Head('ID')),
                      Expanded(flex: 4, child: _Head('Title')),
                      Expanded(flex: 2, child: _Head('Site')),
                      SizedBox(width: 110, child: _Head('Priority')),
                      SizedBox(width: 120, child: _Head('Status')),
                      Expanded(flex: 2, child: _Head('Technician')),
                      SizedBox(width: 130, child: _Head('SLA')),
                    ],
                  ),
                ),
              Expanded(
                child: ListView.separated(
                  itemCount: orders.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final o = orders[i];
                    final reading = slaCalculator.read(o, now);
                    return InkWell(
                      onTap: () => context.go('/work-orders/${o.id}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        child: compact
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        o.id,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: scheme.primary,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const Spacer(),
                                      PriorityBadge(o.priority),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    o.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      StatusBadge(o.status),
                                      SlaBadge(reading: reading),
                                    ],
                                  ),
                                ],
                              )
                            : Row(
                                children: [
                                  SizedBox(
                                    width: 80,
                                    child: Text(
                                      o.id,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: scheme.primary,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 4,
                                    child: Text(
                                      o.title,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      o.site,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  SizedBox(
                                    width: 110,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: PriorityBadge(o.priority),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 120,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: StatusBadge(o.status),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      o.assignee ?? 'Unassigned',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  SizedBox(
                                    width: 130,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: SlaBadge(reading: reading),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label.toUpperCase(),
    style: TextStyle(
      fontSize: 11,
      letterSpacing: 0.6,
      fontWeight: FontWeight.w700,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

Future<String?> pickTechnician(
  BuildContext context,
  List<Technician> technicians,
) {
  return showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Assign technician'),
      children: [
        for (final t in technicians)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, t.name),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline),
              title: Text(t.name),
              subtitle: Text('${t.trade}${t.onShift ? '' : ' · off shift'}'),
            ),
          ),
      ],
    ),
  );
}
