import 'package:fieldops_flutter_suite/app/app.dart';
import 'package:fieldops_flutter_suite/app/modules.dart';
import 'package:fieldops_flutter_suite/app/shell.dart';
import 'package:fieldops_flutter_suite/core/state/field_ops_store.dart';
import 'package:fieldops_flutter_suite/features/work_orders/presentation/work_orders_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final fixedNow = DateTime(2026, 12, 20, 9);

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final registry = buildDefaultRegistry();
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => fixedNow),
        registryProvider.overrideWithValue(registry),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: FieldOpsApp(registry: registry),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('dashboard shows KPI cards and charts', (tester) async {
    await pumpApp(tester);
    expect(find.text('Operations dashboard'), findsOneWidget);
    expect(find.text('Active work orders'), findsOneWidget);
    expect(find.text('SLA compliance'), findsOneWidget);
    expect(find.text('Equipment uptime'), findsOneWidget);
    expect(find.text('Pending offline syncs'), findsOneWidget);
    expect(find.text('Technician workload'), findsOneWidget);
    expect(find.text('Open orders by priority'), findsOneWidget);
  });

  testWidgets('dashboard lays out on a phone width without overflow', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(390, 844));
    expect(find.text('Operations dashboard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('work order board shows status columns and opens a detail page', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Work orders').first);
    await tester.pumpAndSettle();

    expect(find.byType(KanbanBoard), findsOneWidget);
    for (final label in [
      'Open',
      'Dispatched',
      'In Progress',
      'Awaiting Parts',
      'Closed',
    ]) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('WO-2401'), findsOneWidget);

    await tester.tap(find.text('WO-2401'));
    await tester.pumpAndSettle();
    expect(find.text('Checklist'), findsOneWidget);
    expect(find.text('Parts used'), findsOneWidget);
    expect(find.byKey(const Key('move-closed')), findsOneWidget);
  });

  testWidgets('moving a work order from the detail page updates its status', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Work orders').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('WO-2404'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('move-dispatched')));
    await tester.pumpAndSettle();
    // WO-2404 is unassigned, so dispatch asks for a technician.
    await tester.tap(find.text('Sara Malik').last);
    await tester.pumpAndSettle();

    final order = container.read(fieldOpsProvider).orderById('WO-2404')!;
    expect(order.status.name, 'dispatched');
    expect(order.assignee, 'Sara Malik');
  });

  testWidgets('creating a work order adds it to the board', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Work orders').first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('new-work-order')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('wo-title')),
      'Exhaust stack inspection',
    );
    await tester.tap(find.text('Asset'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('GEN-NY-02').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wo-save')));
    await tester.pumpAndSettle();

    final orders = container.read(fieldOpsProvider).workOrders;
    expect(orders.first.title, 'Exhaust stack inspection');
    expect(find.text('Exhaust stack inspection'), findsOneWidget);
  });

  testWidgets('list view filters by search text', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Work orders').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkOrderTable), findsOneWidget);

    await tester.enterText(find.byKey(const Key('wo-search')), 'chiller');
    await tester.pumpAndSettle();
    expect(find.text('WO-2406'), findsOneWidget);
    expect(find.text('WO-2401'), findsNothing);
  });

  testWidgets('offline edits queue up and the banner appears', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Online').first);
    await tester.pumpAndSettle();
    expect(container.read(fieldOpsProvider).online, isFalse);
    expect(find.textContaining('Working offline'), findsOneWidget);

    container
        .read(fieldOpsProvider.notifier)
        .toggleChecklistItem('WO-2406', 'c1');
    await tester.pumpAndSettle();
    expect(find.textContaining('1 change queued'), findsOneWidget);

    await tester.tap(find.text('Sync queue').first);
    await tester.pumpAndSettle();
    expect(find.text('Queued changes'), findsOneWidget);
    expect(find.textContaining('WO-2406'), findsOneWidget);
  });

  testWidgets('asset detail opens from the registry', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Assets').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('asset-search')), 'GEN-NY-01');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Standby Generator 1'));
    await tester.pumpAndSettle();
    expect(find.text('Asset tag inspection'), findsOneWidget);
    expect(find.text('Service history'), findsOneWidget);
  });

  testWidgets('dark mode toggle switches the theme', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pumpAndSettle();
    expect(container.read(darkModeProvider), isTrue);
  });
}
