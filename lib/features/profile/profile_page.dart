import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/roles.dart';
import '../../core/theme.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAgent = ref.watch(isAgentProvider);
    final mode = ref.watch(themeModeProvider);
    final seed = ref.watch(seedColorProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ----- Rôle -----
          SwitchListTile(
            title: const Text('Mode professionnel'),
            subtitle: const Text('Active l’inbox des missions'),
            value: isAgent,
            onChanged: (v) {
              HapticFeedback.lightImpact();
              setAgentMode(ref, v);
              if (v && context.mounted) context.go('/inbox');
            },
          ),
          const Divider(height: 24),

          // ----- Apparence -----
          const Text('Apparence',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text('Système'),
                icon: Icon(Icons.brightness_auto),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text('Clair'),
                icon: Icon(Icons.light_mode),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text('Sombre'),
                icon: Icon(Icons.dark_mode),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (s) =>
                ref.read(themeModeProvider.notifier).state = s.first,
          ),
          const SizedBox(height: 16),

          const Text('Couleur d’accent',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kSeedPalette.map((c) {
              final sel = seed == c;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(seedColorProvider.notifier).state = c;
                },
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: sel ? Colors.black87 : Colors.black26,
                      width: sel ? 2 : 1,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),

          // … (tes autres sections profil si besoin)
        ],
      ),
    );
  }
}
