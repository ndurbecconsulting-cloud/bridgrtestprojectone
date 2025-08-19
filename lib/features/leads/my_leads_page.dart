import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../data/lead_models.dart';
import '../../data/lead_repository.dart';

final _date = DateFormat.yMMMd('fr_FR');

class MyLeadsPage extends ConsumerWidget {
  const MyLeadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myLeadsStreamProvider);
    final params = GoRouterState.of(context).uri.queryParameters;
    final filter = params['filter']; // null | 'active' | 'done'
    return AppScaffold(
      title: 'Mes leads',
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erreur : $e')),
        data: (leadsAll) {
          var leads = [...leadsAll];
          if (filter == 'active') {
            leads = leads
                .where((l) =>
                    l.status == LeadStatus.accepted ||
                    l.status == LeadStatus.inProgress)
                .toList();
          } else if (filter == 'done') {
            leads = leads
                .where((l) =>
                    l.status == LeadStatus.proPaid ||
                    l.status == LeadStatus.commissionPaid)
                .toList();
          }

          if (leads.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                Card(
                  child: ListTile(
                    leading: Icon(Icons.inbox_outlined),
                    title: Text('Aucun lead déposé pour le moment'),
                    subtitle: Text(
                        'Déposez votre premier lead depuis le tableau de bord.'),
                  ),
                ),
              ],
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemBuilder: (context, i) {
              final l = leads[i];
              final pct = leadProgress(l.status).toDouble();
              return Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Titre + date
                      Row(
                        children: [
                          _ServiceBadge(service: l.service),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l.address,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(_date.format(l.createdAt),
                              style: const TextStyle(color: Colors.black54)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Contact
                      Text(
                        '${l.contactName} · ${l.contactPhone}',
                        style: const TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 12),
                      // Progress
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: pct / 100.0,
                                minHeight: 8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text('${pct.toStringAsFixed(0)}%'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        leadStatusLabel(l.status),
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (l.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(l.description),
                      ],
                    ],
                  ),
                ),
              );
            },
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemCount: leads.length,
          );
        },
      ),
      bottomNavigationBar: const BridgrNavBar(),
    );
  }
}

class _ServiceBadge extends StatelessWidget {
  const _ServiceBadge({required this.service});
  final String service;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        serviceLabel(service),
        style: TextStyle(
          color: cs.onPrimaryContainer,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
