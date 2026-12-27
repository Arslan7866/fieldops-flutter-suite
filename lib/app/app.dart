import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/plugins/module_registry.dart';
import '../core/state/field_ops_store.dart';
import 'modules.dart';
import 'shell.dart';
import 'theme.dart';

GoRouter buildRouter(ModuleRegistry registry) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: registry.allRoutes(),
      ),
    ],
  );
}

class FieldOpsApp extends ConsumerStatefulWidget {
  const FieldOpsApp({super.key, this.registry});

  final ModuleRegistry? registry;

  @override
  ConsumerState<FieldOpsApp> createState() => _FieldOpsAppState();
}

class _FieldOpsAppState extends ConsumerState<FieldOpsApp> {
  late final ModuleRegistry _registry =
      widget.registry ?? buildDefaultRegistry();
  late final GoRouter _router = buildRouter(_registry);

  @override
  Widget build(BuildContext context) {
    final dark = ref.watch(darkModeProvider);
    return MaterialApp.router(
      title: 'FieldOps Maintenance Suite',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: _router,
    );
  }
}

/// Wraps the app in a [ProviderScope] that exposes the module registry.
class FieldOpsRoot extends StatelessWidget {
  const FieldOpsRoot({super.key, this.registry, this.overrides = const []});

  final ModuleRegistry? registry;
  final List<Override> overrides;

  @override
  Widget build(BuildContext context) {
    final reg = registry ?? buildDefaultRegistry();
    return ProviderScope(
      overrides: [registryProvider.overrideWithValue(reg), ...overrides],
      child: FieldOpsApp(registry: reg),
    );
  }
}
