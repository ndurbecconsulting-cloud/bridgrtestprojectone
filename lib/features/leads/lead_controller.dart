import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'lead_model.dart';

final _uuid = const Uuid();

class LeadsNotifier extends StateNotifier<List<Lead>> {
  LeadsNotifier() : super(const []);

  void addLead({
    required String address,
    required String contactName,
    required String contactPhone,
    String? details,
  }) {
    final lead = Lead(
      id: _uuid.v4(),
      address: address,
      contactName: contactName,
      contactPhone: contactPhone,
      details: details,
    );
    state = [...state, lead];
  }
}

final leadsProvider =
    StateNotifierProvider<LeadsNotifier, List<Lead>>((ref) => LeadsNotifier());
