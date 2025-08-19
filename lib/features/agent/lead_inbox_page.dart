import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/widgets/app_scaffold.dart';
import '../../core/roles.dart';
import '../../data/lead_models.dart';
import '../../data/lead_repository.dart' as repo;
import '../../core/sms.dart';

final _date = DateFormat.Hm('fr_FR');

enum _InboxFilter { all, expiring, newOnly }

final _serviceFilter = StateProvider<String?>((_) => null);
final _inboxFilter = StateProvider<_InboxFilter>((_) => _InboxFilter.all);

class AgentInboxPage extends ConsumerWidget {
  const AgentInboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(repo.agentInboxStreamProvider);

    return AppScaffold(
      title: 'Inbox pro',
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erreur : $e')),
        data: (leads) {
          final serviceId = ref.watch(_serviceFilter);
          final filter = ref.watch(_inboxFilter);

          final filtered = leads.where((l) {
            if (serviceId != null && l.service != serviceId) return false;
            final now = DateTime.now();
            final expireAt = l.createdAt.add(const Duration(minutes: 15));
            final isExpiring = expireAt.difference(now).inMinutes <= 5;
            final isNew = now.difference(l.createdAt).inMinutes <= 10;
            switch (filter) {
              case _InboxFilter.all:
                return true;
              case _InboxFilter.expiring:
                return isExpiring;
              case _InboxFilter.newOnly:
                return isNew;
            }
          }).toList();

          if (leads.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                Card(
                  child: ListTile(
                    leading: Icon(Icons.inbox_outlined),
                    title: Text('Aucun lead en attente.'),
                    subtitle: Text(
                      'Les leads correspondant à vos domaines apparaîtront ici.',
                    ),
                  ),
                ),
              ],
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length + 1, // + barre de filtres
            itemBuilder: (context, i) {
              if (i == 0) {
                return _InboxFiltersBar(leads: leads);
              }
              final l = filtered[i - 1];
              return Card(
                child: ListTile(
                  leading: _ServiceAvatar(service: l.service),
                  title: Text(
                    l.address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: _LeadSubtitle(lead: l),
                  trailing: Wrap(
                    spacing: 8,
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Décliner',
                        onPressed: () async {
                          try {
                            await HapticFeedback.lightImpact();
                          } catch (_) {}
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Lead #${l.id} décliné')),
                          );
                        },
                        icon: const Icon(Icons.close),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'SMS',
                        onPressed: () async {
                          await sendSms(
                            l.contactPhone,
                            body:
                                'Bonjour ${l.contactName}, je reviens vers vous au sujet de votre demande "${serviceLabel(l.service)}" (BrIdgr).',
                          );
                        },
                        icon: const Icon(Icons.sms_outlined),
                      ),
                      FilledButton.icon(
                        onPressed: () async {
                          final uid = ref.read(currentUserIdProvider);
                          await ref
                              .read(repo.leadRepositoryProvider)
                              .acceptLead(leadId: l.id, agentId: uid);
                          try {
                            await HapticFeedback.mediumImpact();
                          } catch (_) {}
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text('Lead #${l.id} accepté ✅')),
                            );
                          }
                        },
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Accepter'),
                      ),
                    ],
                  ),
                  onTap: () => _showDetails(context, l),
                ),
              );
            },
          );
        },
      ),
      bottomNavigationBar: const BridgrNavBar(),
    );
  }

  void _showDetails(BuildContext context, Lead l) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              l.address,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ServiceChip(service: l.service),
                Text(
                  '${l.contactName} · ${l.contactPhone}',
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(l.description),
            if (l.photos.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: l.photos
                    .map(
                      (u) => ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          u,
                          width: 96,
                          height: 96,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 96,
                            height: 96,
                            color: Colors.black12,
                            alignment: Alignment.center,
                            child: const Icon(Icons.broken_image),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InboxFiltersBar extends ConsumerWidget {
  const _InboxFiltersBar({required this.leads});
  final List<Lead> leads;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final serviceId = ref.watch(_serviceFilter);
    final filter = ref.watch(_inboxFilter);
    final services = {
      for (final l in leads) l.service,
    }.toList()
      ..sort();

    return Card(
      color: cs.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.filter_alt_outlined, size: 18),
            ChoiceChip(
              label: const Text('Tous'),
              selected: serviceId == null,
              onSelected: (_) => ref.read(_serviceFilter.notifier).state = null,
            ),
            ...services.map(
              (s) => ChoiceChip(
                label: Text(serviceLabel(s)),
                selected: serviceId == s,
                onSelected: (_) => ref.read(_serviceFilter.notifier).state = s,
              ),
            ),
            const SizedBox(width: 12),
            ChoiceChip(
              label: const Text('Nouveaux'),
              selected: filter == _InboxFilter.newOnly,
              onSelected: (_) =>
                  ref.read(_inboxFilter.notifier).state = _InboxFilter.newOnly,
            ),
            ChoiceChip(
              label: const Text('Expirent bientôt'),
              selected: filter == _InboxFilter.expiring,
              onSelected: (_) =>
                  ref.read(_inboxFilter.notifier).state = _InboxFilter.expiring,
            ),
            ChoiceChip(
              label: const Text('Tous'),
              selected: filter == _InboxFilter.all,
              onSelected: (_) =>
                  ref.read(_inboxFilter.notifier).state = _InboxFilter.all,
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadSubtitle extends StatelessWidget {
  const _LeadSubtitle({required this.lead});
  final Lead lead;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final expireAt = lead.createdAt.add(const Duration(minutes: 15));
    final left = expireAt.difference(now);
    final isExpired = left.isNegative;
    final mm = left.inMinutes.remainder(60).abs().toString().padLeft(2, '0');
    final ss = (left.inSeconds.remainder(60)).abs().toString().padLeft(2, '0');

    return Row(
      children: [
        Expanded(
          child: Text(
            '${lead.contactName} · ${lead.contactPhone} · ${_date.format(lead.createdAt)}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: (isExpired ? Colors.red : Colors.orange).withOpacity(.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            isExpired ? 'Expiré' : 'SLA $mm:$ss',
            style: TextStyle(
              color: isExpired ? Colors.red : Colors.orange,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }
}

class _ServiceAvatar extends StatelessWidget {
  const _ServiceAvatar({required this.service});
  final String service;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        serviceLabel(service).characters.first,
        style: TextStyle(
          color: cs.onPrimaryContainer,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ServiceChip extends StatelessWidget {
  const _ServiceChip({required this.service});
  final String service;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.tertiaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        serviceLabel(service),
        style: TextStyle(
          color: cs.onTertiaryContainer,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
