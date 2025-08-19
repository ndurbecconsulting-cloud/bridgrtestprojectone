import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../data/lead_models.dart';
import '../../data/parrainage_repository.dart';

class ParrainsPage extends ConsumerWidget {
  const ParrainsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(parrainageRepoProvider);
    final async = ref.watch(myParrainsProvider);

    return AppScaffold(
      title: 'Mes parrains',
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erreur : $e')),
        data: (map) {
          final current = map ?? {};
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Choisissez un professionnel par service. '
                'Vous pouvez changer à tout moment.',
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 12),
              ...kServiceCategories.map((c) {
                final sponsorId = current[c.id];
                final sponsor = sponsorId == null
                    ? null
                    : repo.sponsors.firstWhere(
                        (s) => s.userId == sponsorId,
                        orElse: () => const Sponsor(-1, '—', {}),
                      );
                return Card(
                  child: ListTile(
                    leading:
                        CircleAvatar(child: Text(c.label.characters.first)),
                    title: Text(c.label),
                    subtitle: Text(
                      sponsor == null || sponsor.userId == -1
                          ? 'Aucun parrain'
                          : sponsor.displayName,
                    ),
                    trailing: Wrap(spacing: 8, children: [
                      if (sponsorId != null)
                        IconButton(
                          tooltip: 'Retirer',
                          onPressed: () => ref
                              .read(parrainageRepoProvider)
                              .removeSponsor(c.id),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                      FilledButton.icon(
                        onPressed: () => _pickSponsor(context, ref, c.id),
                        icon: const Icon(Icons.swap_horiz),
                        label: Text(sponsorId == null ? 'Choisir' : 'Changer'),
                      ),
                    ]),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  void _pickSponsor(BuildContext context, WidgetRef ref, String serviceId) {
    final repo = ref.read(parrainageRepoProvider);
    final options =
        repo.sponsors.where((s) => s.domains.contains(serviceId)).toList();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => ListView(
        shrinkWrap: true,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text('Sélectionner un parrain',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          ...options.map((s) => ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: Text(s.displayName),
                subtitle: Text(
                  s.domains.map((d) => serviceLabel(d)).toList().join(' · '),
                ),
                onTap: () async {
                  await ref.read(parrainageRepoProvider).setSponsor(
                        serviceId,
                        s.userId,
                      );
                  if (context.mounted) Navigator.of(context).pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Parrain "${s.displayName}" sélectionné pour ${serviceLabel(serviceId)}',
                        ),
                      ),
                    );
                  }
                },
              )),
          if (options.isEmpty)
            const ListTile(
              leading: Icon(Icons.info_outline),
              title:
                  Text('Aucun pro disponible pour ce service pour le moment.'),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
