import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../core/plugins/module_registry.dart';
import '../core/state/field_ops_store.dart';

final registryProvider = Provider<ModuleRegistry>(
  (ref) => throw UnimplementedError(),
);

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void _go(int index) {
    final modules = ref.read(registryProvider).navigationModules;
    context.go(modules[index].path);
  }

  @override
  Widget build(BuildContext context) {
    final registry = ref.watch(registryProvider);
    final modules = registry.navigationModules;
    final index = registry.navigationIndexFor(widget.location);
    final width = MediaQuery.sizeOf(context).width;
    final scheme = Theme.of(context).colorScheme;
    final desktop = width >= 1100;
    final tablet = width >= 720 && width < 1100;
    final mobile = width < 720;

    final content = Column(
      children: [
        _TopBar(
          title: modules[index].label,
          showMenu: mobile,
          onMenu: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        const OfflineBanner(),
        Expanded(child: widget.child),
      ],
    );

    return Scaffold(
      key: _scaffoldKey,
      drawer: mobile
          ? _NavDrawer(modules: modules, index: index, onSelect: _go)
          : null,
      bottomNavigationBar: mobile
          ? NavigationBar(
              selectedIndex: index,
              onDestinationSelected: _go,
              destinations: [
                for (final m in modules)
                  NavigationDestination(
                    icon: Icon(m.icon),
                    selectedIcon: Icon(m.selectedIcon),
                    label: m.label,
                  ),
              ],
            )
          : null,
      body: Row(
        children: [
          if (!mobile)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: scheme.outlineVariant)),
              ),
              child: NavigationRail(
                extended: desktop,
                minExtendedWidth: 220,
                selectedIndex: index,
                onDestinationSelected: _go,
                labelType: tablet
                    ? NavigationRailLabelType.all
                    : NavigationRailLabelType.none,
                leading: _Brand(extended: desktop),
                destinations: [
                  for (final m in modules)
                    NavigationRailDestination(
                      icon: _NavIcon(module: m, selected: false),
                      selectedIcon: _NavIcon(module: m, selected: true),
                      label: Text(m.label),
                    ),
                ],
              ),
            ),
          Expanded(child: content),
        ],
      ),
    );
  }
}

class _NavIcon extends ConsumerWidget {
  const _NavIcon({required this.module, required this.selected});
  final FieldModule module;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = Icon(selected ? module.selectedIcon : module.icon);
    if (module.id != 'sync') return icon;
    final pending = ref.watch(fieldOpsProvider.select((s) => s.pendingSyncs));
    return Badge(
      isLabelVisible: pending > 0,
      label: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: Text('$pending', key: ValueKey(pending)),
      ),
      child: icon,
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.extended});
  final bool extended;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.teal,
        borderRadius: BorderRadius.circular(9),
      ),
      child: const Icon(
        Icons.engineering_outlined,
        color: Colors.white,
        size: 21,
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
      child: extended
          ? Row(
              children: [
                mark,
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FieldOps',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      'Maintenance suite',
                      style: TextStyle(fontSize: 11, color: AppColors.slate500),
                    ),
                  ],
                ),
              ],
            )
          : mark,
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({
    required this.title,
    required this.showMenu,
    required this.onMenu,
  });

  final String title;
  final bool showMenu;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final dark = ref.watch(darkModeProvider);
    final state = ref.watch(fieldOpsProvider);
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          if (showMenu)
            IconButton(
              tooltip: 'Menu',
              onPressed: onMenu,
              icon: const Icon(Icons.menu),
            )
          else
            const SizedBox(width: 8),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                title,
                key: ValueKey(title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _ConnectivityChip(online: state.online, pending: state.pendingSyncs),
          const SizedBox(width: 6),
          IconButton(
            tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',
            onPressed: () => ref.read(darkModeProvider.notifier).toggle(),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, a) => RotationTransition(
                turns: Tween(begin: 0.75, end: 1.0).animate(a),
                child: FadeTransition(opacity: a, child: child),
              ),
              child: Icon(
                dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                key: ValueKey(dark),
              ),
            ),
          ),
          const SizedBox(width: 4),
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.teal.withValues(alpha: 0.14),
            child: const Text(
              'DC',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.teal,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}

class _ConnectivityChip extends ConsumerWidget {
  const _ConnectivityChip({required this.online, required this.pending});
  final bool online;
  final int pending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = online ? AppColors.teal : AppColors.amber;
    return Tooltip(
      message: online ? 'Go offline' : 'Go online',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => ref.read(fieldOpsProvider.notifier).setOnline(!online),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Icon(
                  online ? Icons.wifi : Icons.wifi_off,
                  key: ValueKey(online),
                  size: 16,
                  color: color,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                online
                    ? 'Online'
                    : (pending > 0 ? 'Offline · $pending queued' : 'Offline'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Slides down under the top bar while the device is offline.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fieldOpsProvider);
    final show = !state.online || state.conflictCount > 0;
    final conflict = state.online && state.conflictCount > 0;
    final color = conflict ? AppColors.red : AppColors.amber;
    return AnimatedSize(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        transitionBuilder: (child, anim) => SlideTransition(
          position: Tween(
            begin: const Offset(0, -1),
            end: Offset.zero,
          ).animate(anim),
          child: FadeTransition(opacity: anim, child: child),
        ),
        child: !show
            ? const SizedBox(width: double.infinity, key: ValueKey('online'))
            : Container(
                key: ValueKey(conflict ? 'conflict' : 'offline'),
                width: double.infinity,
                color: color.withValues(alpha: 0.13),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      conflict ? Icons.merge_type : Icons.cloud_off_outlined,
                      size: 18,
                      color: color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        conflict
                            ? '${state.conflictCount} sync conflict${state.conflictCount == 1 ? '' : 's'} need a decision'
                            : 'Working offline. ${state.pendingSyncs} change${state.pendingSyncs == 1 ? '' : 's'} queued on this device.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/sync'),
                      style: TextButton.styleFrom(
                        foregroundColor: color,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Open sync queue'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _NavDrawer extends StatelessWidget {
  const _NavDrawer({
    required this.modules,
    required this.index,
    required this.onSelect,
  });

  final List<FieldModule> modules;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Brand(extended: true),
            const Divider(),
            const SizedBox(height: 8),
            for (var i = 0; i < modules.length; i++)
              _DrawerItem(
                module: modules[i],
                selected: i == index,
                order: i,
                onTap: () {
                  Navigator.of(context).pop();
                  onSelect(i);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.module,
    required this.selected,
    required this.order,
    required this.onTap,
  });

  final FieldModule module;
  final bool selected;
  final int order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Items slide in one after another as the drawer opens.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + order * 70),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(-24 * (1 - v), 0),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            leading: Icon(
              selected ? module.selectedIcon : module.icon,
              color: selected ? scheme.primary : null,
            ),
            title: Text(
              module.label,
              style: TextStyle(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? scheme.primary : null,
              ),
            ),
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}
