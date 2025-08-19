import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/session.dart';
import '../../core/roles.dart';

class RoleChoicePage extends ConsumerWidget {
  const RoleChoicePage({super.key, this.initialData});
  final Map<String, String>? initialData;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = initialData ?? const <String, String>{};
    final name = [data['firstName'] ?? '', data['lastName'] ?? '']
        .where((s) => s.isNotEmpty)
        .join(' ')
        .trim();
    final refCode = data['ref'];

    return Scaffold(
      appBar: AppBar(title: const Text('Choisissez votre rôle')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _RoleCard(
            icon: Icons.favorite_outline,
            title: 'Particulier (apporteur)',
            subtitle:
                'Déposez des leads multi-métiers et suivez votre commission.',
            onTap: () async {
              // Particulier → on signe maintenant
              await fakeSignIn(
                ref,
                name: name.isEmpty ? 'Utilisateur' : name,
                role: UserRole.apporteur,
                refCode: refCode,
              );
              ref.read(isAgentProvider.notifier).state = false;
            },
          ),
          const SizedBox(height: 12),
          _RoleCard(
            icon: Icons.home_repair_service_outlined,
            title: 'Professionnel',
            subtitle:
                'Choisissez vos domaines, renseignez votre SIRET et recevez des missions.',
            onTap: () {
              // Pro → on va au setup pro, SANS signer tout de suite
              final payload = <String, String>{
                if (name.isNotEmpty) 'name': name,
                if (refCode != null) 'ref': refCode!,
              };
              context.go('/auth/pro-setup', extra: payload);
            },
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: cs.primaryContainer,
          child: Icon(icon, color: cs.onPrimaryContainer),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
