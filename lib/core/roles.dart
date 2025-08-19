import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Id utilisateur courant (mock). Branche-le ensuite sur ta session.
final currentUserIdProvider = Provider<int>((_) => 1);

/// Rôle courant : false = apporteur, true = professionnel.
final isAgentProvider = StateProvider<bool>((_) => false);

/// Domaines pris en charge par le pro (slugs)
final agentDomainsProvider = StateProvider<Set<String>>((_) => {
      'plomberie',
      'maconnerie',
      'cuisiniste',
      'decorateur',
      'diagnostiqueur',
      'architecte',
      'electricite',
      'peinture',
      'toiture',
      'hvac',
      'serrurerie',
      'sols',
      'fenetres',
      'sdb',
      'location',
    });

/// Active/désactive le mode pro et persiste la préférence.
Future<void> setAgentMode(WidgetRef ref, bool v) async {
  ref.read(isAgentProvider.notifier).state = v;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('isAgent', v);
}

/// Lecture optionnelle du mode pro au lancement si tu veux l’appeler dans main().
Future<void> loadAgentMode(WidgetRef ref) async {
  final prefs = await SharedPreferences.getInstance();
  final v = prefs.getBool('isAgent');
  if (v != null) ref.read(isAgentProvider.notifier).state = v;
}

/// Ville de l'utilisateur courant (mock, pour le classement par ville)
final currentUserCityProvider = Provider<String>((_) => 'Marseille');

/// Team courante (mock). Si tu as une vraie table team_members, remplace par une lecture backend.
final currentUserTeamIdProvider = Provider<int>((_) => 1);
