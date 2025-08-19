import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';
import 'features/auth/sign_in_page.dart';
import 'features/dashboard/dashboard_page.dart';
import 'features/leads/lead_entry_page.dart';
import 'features/agent/lead_inbox_page.dart';
import 'features/team/team_page.dart';
import 'features/payouts/payouts_page.dart';
import 'features/profile/profile_page.dart';
import 'features/rankings/rankings_page.dart';
import 'features/parrains/parrains_page.dart';
import 'features/leads/my_leads_page.dart'; // si tu l’as (sinon commente)
import 'core/session.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(sessionProvider);

  return GoRouter(
    initialLocation: (session is Authenticated) ? '/' : '/auth',
    refreshListenable: GoRouterRefreshStream(ref.watch(sessionChangesProvider)),
    routes: [
      GoRoute(
        path: '/auth',
        builder: (context, state) => const SignInPage(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => const DashboardPage(),
        routes: [
          // Mes leads (liste apporteur)
          GoRoute(
            path: 'leads', // ← /leads
            builder: (context, state) => const MyLeadsPage(),
          ),
          GoRoute(
            path: 'lead',
            builder: (context, state) => const LeadEntryPage(),
          ),
          GoRoute(
            path: 'team',
            builder: (context, state) => const TeamPage(),
          ),
          GoRoute(
            path: 'payouts',
            builder: (context, state) => const PayoutsPage(),
          ),
          GoRoute(
            path: 'profile',
            builder: (context, state) => const ProfilePage(),
          ),
          GoRoute(
            path: 'inbox',
            builder: (context, state) => const AgentInboxPage(),
          ),
          GoRoute(
            path: 'rankings',
            builder: (context, state) => const RankingsPage(),
          ),
          GoRoute(
            path: 'parrains',
            builder: (context, state) => const ParrainsPage(),
          ),
        ],
      ),
    ],
    redirect: (context, state) {
      final isAuthRoute = state.fullPath == '/auth';
      final isAuthed = ref.read(sessionProvider) is Authenticated;
      if (!isAuthed && !isAuthRoute) return '/auth';
      if (isAuthed && isAuthRoute) return '/';
      return null;
    },
  );
});

class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListener = () => notifyListeners();
    _subscription = stream.asBroadcastStream().listen((_) => notifyListener());
  }
  late final VoidCallback notifyListener;
  late final StreamSubscription _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
