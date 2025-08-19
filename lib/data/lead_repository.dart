import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/roles.dart';
import 'lead_models.dart';

class LeadRepository {
  LeadRepository() {
    // Seed démo
    _leads = [
      Lead(
        id: _nextId++,
        createdBy: 1,
        assignedTo: null,
        service: 'plomberie',
        address: '12 rue Paradis, Marseille',
        contactName: 'M. Dupont',
        contactPhone: '+33600000001',
        description: 'Fuite sous évier – intervention urgente.',
        photos: const [],
        status: LeadStatus.deposited,
        createdAt: DateTime.now().subtract(const Duration(hours: 6)),
      ),
      Lead(
        id: _nextId++,
        createdBy: 2,
        assignedTo: null,
        service: 'maconnerie',
        address: '5 bd Notre-Dame, Marseille',
        contactName: 'Mme Martin',
        contactPhone: '+33600000002',
        description: 'Ouverture de mur porteur (étude requise).',
        photos: const [],
        status: LeadStatus.deposited,
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      Lead(
        id: _nextId++,
        createdBy: 1,
        assignedTo: 99,
        service: 'location',
        address: '9 rue Sainte, Marseille',
        contactName: 'Mr Leroy',
        contactPhone: '+33600000003',
        description: 'Recherche locataire – T2 42m².',
        photos: const [],
        status: LeadStatus.inProgress,
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
    ];
    _push();
  }

  final _ctrl = StreamController<List<Lead>>.broadcast();
  List<Lead> _leads = [];
  int _nextId = 1000;

  Stream<List<Lead>> leadsStream() => _ctrl.stream;

  Future<void> depositLead({
    required int createdBy,
    required String service,
    required String address,
    required String contactName,
    required String contactPhone,
    required String description,
    required List<String> photos,
  }) async {
    final lead = Lead(
      id: _nextId++,
      createdBy: createdBy,
      assignedTo: null,
      service: service,
      address: address,
      contactName: contactName,
      contactPhone: contactPhone,
      description: description,
      photos: photos,
      status: LeadStatus.deposited,
      createdAt: DateTime.now(),
    );
    _leads = [..._leads, lead];
    _push();
    await Future.delayed(const Duration(milliseconds: 200));
  }

  Future<void> acceptLead({required int leadId, required int agentId}) async {
    _leads = _leads.map((l) {
      if (l.id == leadId) {
        return l.copyWith(assignedTo: agentId, status: LeadStatus.accepted);
      }
      return l;
    }).toList();
    _push();
    await Future.delayed(const Duration(milliseconds: 150));
  }

  Future<void> updateStatus(
      {required int leadId, required LeadStatus status}) async {
    _leads = _leads
        .map((l) => l.id == leadId ? l.copyWith(status: status) : l)
        .toList();
    _push();
    await Future.delayed(const Duration(milliseconds: 120));
  }

  void _push() => _ctrl.add(_leads);
  void dispose() => _ctrl.close();
}

// DI
final leadRepositoryProvider = Provider<LeadRepository>((ref) {
  final repo = LeadRepository();
  ref.onDispose(repo.dispose);
  return repo;
});

/// « Mes leads » (apporteur)
final myLeadsStreamProvider = StreamProvider<List<Lead>>((ref) {
  final repo = ref.watch(leadRepositoryProvider);
  final uid = ref.watch(currentUserIdProvider);
  return repo.leadsStream().map((all) =>
      all.where((l) => l.createdBy == uid).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
});

/// Inbox pro (non assignés, service dans les domaines de l’agent)
final agentInboxStreamProvider = StreamProvider<List<Lead>>((ref) {
  final repo = ref.watch(leadRepositoryProvider);
  final domains = ref.watch(agentDomainsProvider);
  return repo.leadsStream().map((all) => all
      .where((l) =>
          l.status == LeadStatus.deposited &&
          l.assignedTo == null &&
          domains.contains(l.service))
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
});
