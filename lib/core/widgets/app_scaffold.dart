import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/lead_repository.dart' as repo; // badge Inbox
import '../roles.dart'; // isAgentProvider
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/lead_repository.dart' as repo; // badge Inbox
import '../roles.dart'; // isAgentProvider

/// Shell standard avec AppBar  NavigationBar.
///  Logo BrIdgr dans l’AppBar
///  Bottom nav avec badge "Inbox"
///  Longpress sur "Mes leads" > filtres rapides
class AppScaffold extends ConsumerWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.showLogoInAppBar = true,
    this.showBottomNav = true,
    this.floatingActionButton,
    this.bottomNavigationBar,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final bool showLogoInAppBar;
  final bool showBottomNav;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        // 👇 Le 'title' doit être sur l'AppBar, pas sur le Scaffold
        title: showLogoInAppBar
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/branding/bridgr_mark.png',
                    height: 28,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              )
            : Text(title),
        actions: actions,
      ),
      body: body,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar:
          bottomNavigationBar ?? (showBottomNav ? const _MainNavBar() : null),
    );
  }
}

/// Barre de navigation inférieure synchronisée avec les routes GoRouter (v14+).
class BridgrNavBar extends StatelessWidget {
  const BridgrNavBar({super.key});

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path; // ✅ plus .location
    int index = 0;
    if (path.startsWith('/leads') || path == '/lead') index = 1;
    if (path.startsWith('/leads')) index = 1;
    if (path.startsWith('/inbox')) index = 2;
    if (path.startsWith('/rankings')) index = 3;
    if (path.startsWith('/profile')) index = 4;

    void go(int i) {
      if (i == index) return;
      HapticFeedback.selectionClick();
      switch (i) {
        case 0:
          context.go('/');
          break;
        case 1:
          context.go('/leads');
          break;
        case 2:
          context.go('/inbox');
          break;
        case 3:
          context.go('/rankings');
          break;
        case 4:
          context.go('/profile');
          break;
      }
    }

    return NavigationBar(
      selectedIndex: index,
      onDestinationSelected: go,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Accueil',
        ),
        NavigationDestination(
          icon: Icon(Icons.list_alt_outlined),
          selectedIcon: Icon(Icons.list_alt),
          label: 'Mes leads',
        ),
        NavigationDestination(
          icon: Icon(Icons.inbox_outlined),
          selectedIcon: Icon(Icons.inbox),
          label: 'Inbox',
        ),
        NavigationDestination(
          icon: Icon(Icons.emoji_events_outlined),
          selectedIcon: Icon(Icons.emoji_events),
          label: 'Classements',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Profil',
        ),
      ],
    );
  }
}

class _NavItem {
  final String route;
  final String label;
  final IconData icon;
  const _NavItem(this.route, this.label, this.icon);
}

class _MainNavBar extends ConsumerWidget {
  const _MainNavBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAgent = ref.watch(isAgentProvider);
    final inboxAsync = ref.watch(repo.agentInboxStreamProvider);

    final items = <_NavItem>[
      const _NavItem('/', 'Accueil', Icons.home_outlined),
      const _NavItem('/leads', 'Mes leads', Icons.list_alt_outlined),
      if (isAgent) const _NavItem('/inbox', 'Inbox', Icons.inbox_outlined),
      const _NavItem('/rankings', 'Classements', Icons.emoji_events_outlined),
      const _NavItem('/profile', 'Profil', Icons.person_outline),
    ];

    final loc = GoRouterState.of(context).uri.toString();
    final effLoc = loc.startsWith('/lead') ? '/leads' : loc;
    int index = 0;
    for (var i = 0; i < items.length; i) {
      final r = items[i].route;
      if (effLoc == r || effLoc.startsWith('$r/')) {
        index = i;
        break;
      }
    }

    // petit helper badge maison
    Widget withBadge(Widget icon, int count) {
      if (count <= 0) return icon;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          icon,
          Positioned(
            right: -6,
            top: -6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.redAccent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      );
    }

    // Longpress sur "Mes leads" > filtres rapides
    Future<void> showLeadShortcuts() async {
      await showModalBottomSheet(
        context: context,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.all_inbox_outlined),
                title: const Text('Tous les leads'),
                onTap: () {
                  Navigator.pop(ctx);
                  GoRouter.of(context).go('/leads');
                },
              ),
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('À suivre (acceptés / en cours)'),
                onTap: () {
                  Navigator.pop(ctx);
                  GoRouter.of(context).go('/leads?filter=active');
                },
              ),
              ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: const Text('Terminés'),
                onTap: () {
                  Navigator.pop(ctx);
                  GoRouter.of(context).go('/leads?filter=done');
                },
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      );
    }

    return NavigationBar(
      selectedIndex: index,
      onDestinationSelected: (i) async {
        // haptics
        try {
          await HapticFeedback.selectionClick();
        } catch (_) {}
        final to = items[i].route;
        if (to != effLoc) context.go(to);
      },
      destinations: [
        for (final i in items)
          NavigationDestination(
            icon: Builder(
              builder: (context) {
                Widget icon = Icon(i.icon);
                // Badge sur Inbox
                if (i.route == '/inbox') {
                  final count = inboxAsync.maybeWhen(
                    data: (list) => list.length,
                    orElse: () => 0,
                  );
                  icon = withBadge(icon, count);
                }
                // Longpress sur "Mes leads"
                if (i.route == '/leads') {
                  icon = GestureDetector(
                    onLongPress: showLeadShortcuts,
                    child: icon,
                  );
                }
                return icon;
              },
            ),
            label: i.label,
          ),
      ],
    );
  }
}
