import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/app_scaffold.dart';

class TeamMember {
  TeamMember(this.name, this.earnings);
  final String name;
  final double earnings;
}

final teamProvider = StateProvider<List<TeamMember>>((ref) => [
      TeamMember('Alice', 2400),
      TeamMember('Brahim', 1200),
      TeamMember('Chiara', 600),
    ]);

class TeamPage extends ConsumerWidget {
  const TeamPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamProvider);
    final totalReferral = team.fold<double>(0, (s, m) => s + m.earnings * 0.10);
    return AppScaffold(
      title: 'Mon équipe',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: const Text('Revenus d’équipe (10%)'),
              trailing: Text('${totalReferral.toStringAsFixed(2)} €'),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                const ListTile(title: Text('Membres')),
                for (final m in team)
                  ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(m.name),
                    subtitle: Text(
                        'Chiffre généré: ${m.earnings.toStringAsFixed(0)} €'),
                    trailing:
                        Text('+${(m.earnings * 0.10).toStringAsFixed(0)} €'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.ios_share_outlined),
            label: const Text('Inviter via mon lien de parrainage'),
          ),
        ],
      ),
    );
  }
}
