import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'roles.dart'; // ← pour isAgentProvider (sync UI <-> session)

sealed class SessionState {
  const SessionState();
}

class Unauthenticated extends SessionState {
  const Unauthenticated();
}

enum UserRole { apporteur, agent }

class Authenticated extends SessionState {
  const Authenticated(
    this.userId,
    this.name, {
    this.refCode,
    this.role = UserRole.apporteur,
  });
  final String userId;
  final String name;
  final String? refCode;
  final UserRole role;
}

final _sessionController = StreamController<SessionState>.broadcast();
final sessionChangesProvider =
    Provider<Stream<SessionState>>((ref) => _sessionController.stream);

final sessionProvider =
    StateProvider<SessionState>((ref) => const Unauthenticated());

Future<void> fakeSignIn(
  WidgetRef ref, {
  String name = 'Noam',
  UserRole role = UserRole.apporteur,
  String? refCode,
}) async {
  // État mémoire
  final state = Authenticated('user-123', name, refCode: refCode, role: role);
  ref.read(sessionProvider.notifier).state = state;
  _sessionController.add(state);

  // Sync UI : affiche le bouton Inbox si role == agent
  ref.read(isAgentProvider.notifier).state = (role == UserRole.agent);

  // Persist
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('name', state.name);
  await prefs.setString('role', state.role.name);
  if (state.refCode != null) {
    await prefs.setString('ref', state.refCode!);
  } else {
    await prefs.remove('ref');
  }
}

Future<void> signOut(WidgetRef ref) async {
  // Clear persisté
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('name');
  await prefs.remove('role');
  await prefs.remove('ref');

  // État mémoire
  ref.read(sessionProvider.notifier).state = const Unauthenticated();
  _sessionController.add(const Unauthenticated());

  // Sync UI : masquer l’Inbox / réinitialiser rôle visuel
  ref.read(isAgentProvider.notifier).state = false;
}

Future<Authenticated?> readPersistedSession() async {
  final prefs = await SharedPreferences.getInstance();
  final name = prefs.getString('name');
  final roleStr = prefs.getString('role');
  if (name == null || roleStr == null) return null;

  final role = UserRole.values.firstWhere(
    (r) => r.name == roleStr,
    orElse: () => UserRole.apporteur,
  );
  final ref = prefs.getString('ref');
  return Authenticated('user-123', name, refCode: ref, role: role);
}
