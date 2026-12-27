import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Contract every feature module implements to plug into the app shell.
///
/// A module owns its routes and, if [showInNavigation] is true, gets an entry
/// in the navigation rail, bottom bar and drawer. Modules can be registered or
/// left out at startup without touching the shell or the router.
abstract class FieldModule {
  const FieldModule();

  String get id;

  String get label;

  IconData get icon;

  IconData get selectedIcon;

  /// Top-level path, e.g. `/assets`.
  String get path;

  bool get showInNavigation => true;

  List<RouteBase> routes();
}

class ModuleRegistry {
  final List<FieldModule> _modules = [];

  List<FieldModule> get modules => List.unmodifiable(_modules);

  List<FieldModule> get navigationModules =>
      _modules.where((m) => m.showInNavigation).toList(growable: false);

  void register(FieldModule module) {
    if (_modules.any((m) => m.id == module.id)) {
      throw ArgumentError('Module "${module.id}" is already registered');
    }
    if (_modules.any((m) => m.path == module.path)) {
      throw ArgumentError(
        'Path "${module.path}" is already used by another module',
      );
    }
    _modules.add(module);
  }

  void registerAll(Iterable<FieldModule> modules) => modules.forEach(register);

  void unregister(String id) => _modules.removeWhere((m) => m.id == id);

  FieldModule? byId(String id) => _modules.where((m) => m.id == id).firstOrNull;

  /// Index of the navigation entry that owns [location], or 0 if none matches.
  int navigationIndexFor(String location) {
    final nav = navigationModules;
    var best = -1;
    var bestLength = -1;
    for (var i = 0; i < nav.length; i++) {
      final p = nav[i].path;
      final matches = p == '/'
          ? location == '/'
          : location == p || location.startsWith('$p/');
      if (matches && p.length > bestLength) {
        best = i;
        bestLength = p.length;
      }
    }
    return best < 0 ? 0 : best;
  }

  List<RouteBase> allRoutes() => [for (final m in _modules) ...m.routes()];
}
