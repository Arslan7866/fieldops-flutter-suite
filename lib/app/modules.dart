import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/plugins/module_registry.dart';
import '../../features/assets/presentation/asset_detail_screen.dart';
import '../../features/assets/presentation/assets_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/sync/presentation/sync_screen.dart';
import '../../features/work_orders/presentation/work_order_detail_screen.dart';
import '../../features/work_orders/presentation/work_orders_screen.dart';

CustomTransitionPage<void> _page(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class DashboardModule extends FieldModule {
  const DashboardModule();

  @override
  String get id => 'dashboard';
  @override
  String get label => 'Dashboard';
  @override
  IconData get icon => Icons.space_dashboard_outlined;
  @override
  IconData get selectedIcon => Icons.space_dashboard;
  @override
  String get path => '/';

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: '/',
      pageBuilder: (context, state) => _page(state, const DashboardScreen()),
    ),
  ];
}

class WorkOrdersModule extends FieldModule {
  const WorkOrdersModule();

  @override
  String get id => 'work-orders';
  @override
  String get label => 'Work orders';
  @override
  IconData get icon => Icons.assignment_outlined;
  @override
  IconData get selectedIcon => Icons.assignment;
  @override
  String get path => '/work-orders';

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: '/work-orders',
      pageBuilder: (context, state) => _page(state, const WorkOrdersScreen()),
      routes: [
        GoRoute(
          path: ':id',
          pageBuilder: (context, state) => _page(
            state,
            WorkOrderDetailScreen(orderId: state.pathParameters['id']!),
          ),
        ),
      ],
    ),
  ];
}

class AssetsModule extends FieldModule {
  const AssetsModule();

  @override
  String get id => 'assets';
  @override
  String get label => 'Assets';
  @override
  IconData get icon => Icons.precision_manufacturing_outlined;
  @override
  IconData get selectedIcon => Icons.precision_manufacturing;
  @override
  String get path => '/assets';

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: '/assets',
      pageBuilder: (context, state) => _page(state, const AssetsScreen()),
      routes: [
        GoRoute(
          path: ':id',
          pageBuilder: (context, state) => _page(
            state,
            AssetDetailScreen(assetId: state.pathParameters['id']!),
          ),
        ),
      ],
    ),
  ];
}

class SyncModule extends FieldModule {
  const SyncModule();

  @override
  String get id => 'sync';
  @override
  String get label => 'Sync queue';
  @override
  IconData get icon => Icons.sync_outlined;
  @override
  IconData get selectedIcon => Icons.sync;
  @override
  String get path => '/sync';

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: '/sync',
      pageBuilder: (context, state) => _page(state, const SyncScreen()),
    ),
  ];
}

/// Modules shipped with the app. Add a new feature by writing a [FieldModule]
/// and listing it here.
ModuleRegistry buildDefaultRegistry() => ModuleRegistry()
  ..registerAll(const [
    DashboardModule(),
    WorkOrdersModule(),
    AssetsModule(),
    SyncModule(),
  ]);
