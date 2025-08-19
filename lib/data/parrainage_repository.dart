import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/roles.dart';

/// Modèle simple de sponsor (pro) affiché côté P
class Sponsor {
  final int userId;
  final String displayName;
  final Set<String> domains; // slugs services
  const Sponsor(this.userId, this.displayName, this.domains);
}

/// Repository in-memory : mapping par utilisateur P
/// serviceId -> sponsorUserId
class ParrainageRepository {
  ParrainageRepository();

  final _ctrl = StreamController<Map<String, int>>.broadcast();
  Map<String, int> _byService = {}; // ex: {'plomberie': 42}

  /// Sponsors disponibles (mock)
  final List<Sponsor> sponsors = const [
    Sponsor(101, 'Artisan Pierre', {'plomberie', 'chauffage', 'sdb', 'hvac'}),
    Sponsor(102, 'Atelier MaconPro', {'maconnerie', 'toiture', 'sdb'}),
    Sponsor(103, 'Élec & Co', {'electricite', 'fenetres'}),
    Sponsor(104, 'Studio Déco', {'decorateur', 'peinture', 'sdb'}),
    Sponsor(105, 'Diag Immo', {'diagnostiqueur'}),
    Sponsor(106, 'Archiverte', {'architecte'}),
    Sponsor(107, 'Loca Gestion', {'location'}),
  ];

  Stream<Map<String, int>> watchMySponsors(int userId) => _ctrl.stream;
  Map<String, int> get current => _byService;

  void _emit() => _ctrl.add(_byService);

  Future<void> setSponsor(String serviceId, int sponsorUserId) async {
    _byService = {..._byService, serviceId: sponsorUserId};
    _emit();
  }

  Future<void> removeSponsor(String serviceId) async {
    final map = {..._byService};
    map.remove(serviceId);
    _byService = map;
    _emit();
  }

  void dispose() => _ctrl.close();
}

final parrainageRepoProvider = Provider<ParrainageRepository>((ref) {
  final repo = ParrainageRepository();
  ref.onDispose(repo.dispose);
  return repo;
});

/// Mes parrains (pour le user courant)
final myParrainsProvider = StreamProvider<Map<String, int>>((ref) {
  final repo = ref.watch(parrainageRepoProvider);
  final uid = ref.watch(currentUserIdProvider);
  return repo.watchMySponsors(uid);
});
