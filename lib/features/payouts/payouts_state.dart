import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Types de payout
const kPayoutTypeDirect = 'DIRECT';
const kPayoutTypeReferral = 'REFERRAL';

class Payout {
  final String label; // ex. "Vente 42 rue de Lyon"
  final DateTime date; // date du paiement
  final double amount; // montant en €
  final String type; // 'DIRECT' | 'REFERRAL'

  const Payout({
    required this.label,
    required this.date,
    required this.amount,
    required this.type,
  });
}

/// Provider simple pour le MVP : une liste en mémoire.
/// (Tu pourras le remplacer par un FutureProvider qui appelle ton backend.)
final payoutsProvider = StateProvider<List<Payout>>((ref) {
  return <Payout>[
    // Août 2025
    Payout(
      label: 'Vente — 12 rue Paradis, Marseille',
      date: DateTime(2025, 8, 12),
      amount: 1200.0,
      type: kPayoutTypeDirect,
    ),
    Payout(
      label: 'Parrainage — Alice',
      date: DateTime(2025, 8, 10),
      amount: 120.0,
      type: kPayoutTypeReferral,
    ),
    Payout(
      label: 'Vente — 5 avenue de la République, Lyon',
      date: DateTime(2025, 8, 3),
      amount: 1200.0,
      type: kPayoutTypeDirect,
    ),

    // Juillet 2025
    Payout(
      label: 'Parrainage — Bob',
      date: DateTime(2025, 7, 22),
      amount: 120.0,
      type: kPayoutTypeReferral,
    ),
    Payout(
      label: 'Vente — 8 quai des Chartrons, Bordeaux',
      date: DateTime(2025, 7, 5),
      amount: 1200.0,
      type: kPayoutTypeDirect,
    ),

    // Juin 2025
    Payout(
      label: 'Vente — 3 place Bellecour, Lyon',
      date: DateTime(2025, 6, 18),
      amount: 1200.0,
      type: kPayoutTypeDirect,
    ),
  ];
});
