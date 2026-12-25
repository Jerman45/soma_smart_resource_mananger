import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../application/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/responsive.dart';

class _NavItem {
  const _NavItem({
    required this.label,
    required this.route,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final String route;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_NavItem> _navItems = [
  _NavItem(label: 'Dashboard', route: AppRoute.dashboard, icon: Icons.dashboard_outlined, selectedIcon: Icons.dashboard),
  _NavItem(label: 'Resource Library', route: AppRoute.library, icon: Icons.menu_book_outlined, selectedIcon: Icons.menu_book),
  _NavItem(label: 'Add Resource', route: AppRoute.addResource, icon: Icons.add_box_outlined, selectedIcon: Icons.add_box),
  _NavItem(label: 'Categories', route: AppRoute.categories, icon: Icons.category_outlined, selectedIcon: Icons.category),
  _NavItem(label: 'Offline Drafts', route: AppRoute.offlineDrafts, icon: Icons.edit_note_outlined, selectedIcon: Icons.edit_note),
  _NavItem(label: 'Upload Queue', route: AppRoute.uploadQueue, icon: Icons.cloud_upload_outlined, selectedIcon: Icons.cloud_upload),
  _NavItem(label: 'Sync Manager', route: AppRoute.syncManager, icon: Icons.sync_outlined, selectedIcon: Icons.sync),
  _NavItem(label: 'Settings', route: AppRoute.settings, icon: Icons.settings_outlined, selectedIcon: Icons.settings),
];

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  int _selectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    final index = _navItems.indexWhere((item) => location.startsWith(item.route));
    return index < 0 ? 0 : index;
  }

  void _go(BuildContext context, int index) {
    context.go(_navItems[index].route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = _selectedIndex(context);
    final compact = isCompactLayout(context);

    if (compact) {
      return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppConstants.brandName, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text('Resource Manager', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          actions: const [_UserMenuButton()],
        ),
        drawer: Drawer(
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _BrandHeader(padding: EdgeInsets.fromLTRB(20, 20, 20, 12)),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    itemCount: _navItems.length,
                    itemBuilder: (context, index) {
                      final item = _navItems[index];
                      final selected = index == selectedIndex;
                      return ListTile(
                        leading: Icon(selected ? item.selectedIcon : item.icon),
                        title: Text(item.label),
                        selected: selected,
                        onTap: () {
                          Navigator.of(context).pop();
                          _go(context, index);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(child: child),
      );
    }

    final extended = isExpandedLayout(context);
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              extended: extended,
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) => _go(context, index),
              leading: extended
                  ? const Padding(
                      padding: EdgeInsets.fromLTRB(8, 8, 8, 16),
                      child: SizedBox(width: 220, child: _BrandHeader(padding: EdgeInsets.all(8))),
                    )
                  : const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: _BrandMark()),
              destinations: [
                for (final item in _navItems)
                  NavigationRailDestination(icon: Icon(item.icon), selectedIcon: Icon(item.selectedIcon), label: Text(item.label)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  _TopBar(title: _navItems[selectedIndex].label),
                  const Divider(height: 1),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.title});
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Expanded(child: Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600))),
          if (auth.email != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(auth.email!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
          const _UserMenuButton(),
        ],
      ),
    );
  }
}

class _UserMenuButton extends ConsumerWidget {
  const _UserMenuButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    return PopupMenuButton<String>(
      tooltip: 'Account',
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (value) async {
        if (value == 'settings') {
          context.go(AppRoute.settings);
        } else if (value == 'signout') {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Sign out?'),
              content: const Text('You will be signed out on this device. Any unsynced local drafts will remain on this device.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out')),
              ],
            ),
          );
          if (confirmed == true) {
            await ref.read(authControllerProvider.notifier).signOut();
          }
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(enabled: false, child: Text(auth.email ?? 'Not signed in')),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(value: 'settings', child: Text('Settings')),
        const PopupMenuItem<String>(value: 'signout', child: Text('Sign out')),
      ],
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.padding});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          const _BrandMark(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppConstants.brandName, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.2)),
                Text('Resource Manager', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Icon(Icons.school_rounded, color: scheme.onPrimaryContainer),
    );
  }
}

