import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/app_scaffold.dart';
import 'payouts_state.dart';

// Formateur monnaie FR (€)
final _currency = NumberFormat.currency(locale: 'fr_FR', symbol: '€');

class PayoutsPage extends ConsumerStatefulWidget {
  const PayoutsPage({super.key});

  @override
  ConsumerState<PayoutsPage> createState() => _PayoutsPageState();
}

class _PayoutsPageState extends ConsumerState<PayoutsPage> {
  // --- État UI ---
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _typeFilter; // null = Tous, 'DIRECT' ou 'REFERRAL'
  String _sortKey = 'date'; // 'date' | 'amount'
  bool _sortAsc = false; // false = desc

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(payoutsProvider);
    await Future.delayed(const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    final payouts = ref.watch(payoutsProvider);

    // --- Filtre + recherche ---
    final q = _query.trim().toLowerCase();
    final filtered = payouts.where((p) {
      final matchesType = _typeFilter == null ? true : p.type == _typeFilter;
      final matchesQuery = q.isEmpty ? true : p.label.toLowerCase().contains(q);
      return matchesType && matchesQuery;
    }).toList();

    // --- Tri ---
    filtered.sort((a, b) {
      int cmp;
      if (_sortKey == 'amount') {
        cmp = a.amount.compareTo(b.amount);
      } else {
        // date
        cmp = a.date.compareTo(b.date);
      }
      return _sortAsc ? cmp : -cmp;
    });

    // --- Totaux (sur le résultat filtré) ---
    final total = filtered.fold<double>(0, (s, p) => s + p.amount);
    final referralTotal = filtered
        .where((p) => (p.type == 'REFERRAL'))
        .fold<double>(0, (s, p) => s + p.amount);

    // --- Regroupement par mois (sur le résultat filtré déjà trié) ---
    final Map<String, List<Payout>> byMonth = {};
    for (final p in filtered) {
      final key = DateFormat.yMMMM('fr_FR').format(p.date); // ex. "août 2025"
      byMonth.putIfAbsent(key, () => []).add(p);
    }
    final monthKeys = byMonth.keys.toList();

    return AppScaffold(
      title: 'Mes gains',
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            // ---- Barre recherche + filtres + tri ----
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    // Recherche
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Rechercher un paiement (libellé, adresse…)',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Effacer',
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.clear),
                              ),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Filtres + tri
                    Row(
                      children: [
                        // Filtres type
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('Tous'),
                                selected: _typeFilter == null,
                                onSelected: (_) =>
                                    setState(() => _typeFilter = null),
                              ),
                              ChoiceChip(
                                label: const Text('DIRECT'),
                                selected: _typeFilter == 'DIRECT',
                                onSelected: (_) =>
                                    setState(() => _typeFilter = 'DIRECT'),
                              ),
                              ChoiceChip(
                                label: const Text('REFERRAL'),
                                selected: _typeFilter == 'REFERRAL',
                                onSelected: (_) =>
                                    setState(() => _typeFilter = 'REFERRAL'),
                              ),
                            ],
                          ),
                        ),
                        // Tri
                        PopupMenuButton<String>(
                          tooltip: 'Trier',
                          icon: const Icon(Icons.sort),
                          onSelected: (v) {
                            setState(() {
                              switch (v) {
                                case 'date_desc':
                                  _sortKey = 'date';
                                  _sortAsc = false;
                                  break;
                                case 'date_asc':
                                  _sortKey = 'date';
                                  _sortAsc = true;
                                  break;
                                case 'amount_desc':
                                  _sortKey = 'amount';
                                  _sortAsc = false;
                                  break;
                                case 'amount_asc':
                                  _sortKey = 'amount';
                                  _sortAsc = true;
                                  break;
                              }
                            });
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'date_desc',
                              child: Text('Date (plus récent)'),
                            ),
                            PopupMenuItem(
                              value: 'date_asc',
                              child: Text('Date (plus ancien)'),
                            ),
                            PopupMenuItem(
                              value: 'amount_desc',
                              child: Text('Montant (décroissant)'),
                            ),
                            PopupMenuItem(
                              value: 'amount_asc',
                              child: Text('Montant (croissant)'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Info nombre de résultats
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${filtered.length} résultat(s)',
                        style: const TextStyle(
                            fontSize: 12, color: Colors.black54),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            if (filtered.isEmpty) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: const [
                      Icon(Icons.payments_outlined, size: 32),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Aucun paiement ne correspond à votre recherche.',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.account_balance_outlined),
                label: const Text('Configurer mes virements (à venir)'),
              ),
              const SizedBox(height: 8),
            ] else ...[
              // ---- Récap (sur le résultat filtré) ----
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 420;
                      final items = [
                        _recapItem(
                          context,
                          title: 'Total (filtré)',
                          value: _currency.format(total),
                          icon: Icons.savings_outlined,
                        ),
                        _recapItem(
                          context,
                          title: 'Parrainages (filtré)',
                          value: _currency.format(referralTotal),
                          icon: Icons.group_outlined,
                        ),
                        _recapItem(
                          context,
                          title: 'Paiements',
                          value: filtered.length.toString(),
                          icon: Icons.receipt_long_outlined,
                        ),
                      ];
                      return isNarrow
                          ? Column(
                              children: [
                                for (final w in items) ...[
                                  w,
                                  const SizedBox(height: 12),
                                ]
                              ],
                            )
                          : Row(
                              children: [
                                for (var i = 0; i < items.length; i++) ...[
                                  Expanded(child: items[i]),
                                  if (i != items.length - 1)
                                    const SizedBox(width: 12),
                                ],
                              ],
                            );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ---- Liste groupée par mois (filtrée/triée) ----
              for (final month in monthKeys) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(
                    month[0].toUpperCase() + month.substring(1),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (final p in byMonth[month]!)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.payments_outlined,
                        color: (p.type == 'REFERRAL')
                            ? Theme.of(context).colorScheme.tertiary
                            : Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(p.label),
                      subtitle: Text(
                        DateFormat.yMMMd('fr_FR').format(p.date),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _currency.format(p.amount),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _typeBadge(context, p.type),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
              ],

              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.account_balance_outlined),
                label: const Text('Configurer mes virements (à venir)'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _recapItem(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Icon(icon,
              color: Theme.of(context).colorScheme.onPrimaryContainer),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(fontSize: 12, color: Colors.black54)),
              const SizedBox(height: 4),
              Text(value,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _typeBadge(BuildContext context, String type) {
    final isReferral = type == 'REFERRAL';
    final bg = isReferral
        ? Theme.of(context).colorScheme.tertiaryContainer
        : Theme.of(context).colorScheme.primaryContainer;
    final fg = isReferral
        ? Theme.of(context).colorScheme.onTertiaryContainer
        : Theme.of(context).colorScheme.onPrimaryContainer;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isReferral ? 'REFERRAL' : 'DIRECT',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
