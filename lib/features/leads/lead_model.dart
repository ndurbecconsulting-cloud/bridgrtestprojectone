class Lead {
  Lead({
    required this.id,
    required this.address,
    required this.contactName,
    required this.contactPhone,
    this.details,
    this.status = LeadStatus.newLead,
  });
  final String id;
  final String address;
  final String contactName;
  final String contactPhone;
  final String? details;
  final LeadStatus status;
}

enum LeadStatus { newLead, assigned, inContact, mandate, sold, paid, rejected }
