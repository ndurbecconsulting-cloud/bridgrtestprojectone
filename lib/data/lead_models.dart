import 'package:flutter/material.dart';

class ServiceCategory {
  final String id; // slug: ex. "plomberie"
  final String label; // ex. "Plomberie"
  const ServiceCategory(this.id, this.label);
}

const kServiceCategories = <ServiceCategory>[
  ServiceCategory('plomberie', 'Plomberie'),
  ServiceCategory('maconnerie', 'Maçonnerie'),
  ServiceCategory('cuisiniste', 'Cuisiniste'),
  ServiceCategory('decorateur', 'Décorateur'),
  ServiceCategory('diagnostiqueur', 'Diagnostiqueur'),
  ServiceCategory('architecte', 'Architecte'),
  ServiceCategory('electricite', 'Électricité'),
  ServiceCategory('peinture', 'Peinture'),
  ServiceCategory('toiture', 'Toiture'),
  ServiceCategory('hvac', 'Chauffage/Clim.'),
  ServiceCategory('serrurerie', 'Serrurerie'),
  ServiceCategory('sols', 'Revêtements de sol'),
  ServiceCategory('fenetres', 'Menuiseries/Fenêtres'),
  ServiceCategory('sdb', 'Salle de bain'),
  ServiceCategory('location', 'Mise en location'),
];

String serviceLabel(String id) => kServiceCategories
    .firstWhere((c) => c.id == id,
        orElse: () => const ServiceCategory('autre', 'Autre'))
    .label;

enum LeadStatus {
  deposited, // 10 %
  accepted, // 50 %
  inProgress, // 80 %
  proPaid, // 90 %
  commissionPaid // 100 %
}

int leadProgress(LeadStatus s) {
  switch (s) {
    case LeadStatus.deposited:
      return 10;
    case LeadStatus.accepted:
      return 50;
    case LeadStatus.inProgress:
      return 80;
    case LeadStatus.proPaid:
      return 90;
    case LeadStatus.commissionPaid:
      return 100;
  }
}

String leadStatusLabel(LeadStatus s) {
  switch (s) {
    case LeadStatus.deposited:
      return 'Déposé';
    case LeadStatus.accepted:
      return 'Accepté';
    case LeadStatus.inProgress:
      return 'En cours';
    case LeadStatus.proPaid:
      return 'Pro payé';
    case LeadStatus.commissionPaid:
      return 'Commission versée';
  }
}

@immutable
class Lead {
  final int id;
  final int createdBy; // user id de l’apporteur
  final int? assignedTo; // user id du pro (si accepté)
  final String service; // slug
  final String address;
  final String contactName;
  final String contactPhone;
  final String description;
  final List<String> photos; // URLs
  final LeadStatus status;
  final DateTime createdAt;

  const Lead({
    required this.id,
    required this.createdBy,
    required this.assignedTo,
    required this.service,
    required this.address,
    required this.contactName,
    required this.contactPhone,
    required this.description,
    required this.photos,
    required this.status,
    required this.createdAt,
  });

  Lead copyWith({
    int? id,
    int? createdBy,
    int? assignedTo,
    String? service,
    String? address,
    String? contactName,
    String? contactPhone,
    String? description,
    List<String>? photos,
    LeadStatus? status,
    DateTime? createdAt,
  }) {
    return Lead(
      id: id ?? this.id,
      createdBy: createdBy ?? this.createdBy,
      assignedTo: assignedTo ?? this.assignedTo,
      service: service ?? this.service,
      address: address ?? this.address,
      contactName: contactName ?? this.contactName,
      contactPhone: contactPhone ?? this.contactPhone,
      description: description ?? this.description,
      photos: photos ?? this.photos,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
