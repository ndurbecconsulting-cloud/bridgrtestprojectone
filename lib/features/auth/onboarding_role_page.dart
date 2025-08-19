import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session.dart';
import '../../core/roles.dart';
import '../../data/lead_models.dart';

class SignUpPayload {
  final String fullName;
  final String email;
  final String phone;
  final String? refCode;
  SignUpPayload({
    required this.fullName,
    required this.email,
    required this.phone,
    this.refCode,
  });
}

class OnboardingRolePage extends ConsumerStatefulWidget {
  const OnboardingRolePage({super.key, required this.payload});
  final SignUpPayload payload;

  @override
  ConsumerState<OnboardingRolePage> createState() => _OnboardingRolePageState();
}

class _OnboardingRolePageState extends ConsumerState<OnboardingRolePage> {
  bool _pro = false;
  final Set<String> _domains = {};
  final _siretCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _siretCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    setState(() => _busy = true);
    try {
      if (_pro) {
        // Enregistre les domaines pro choisis pour la session UI
        ref.read(agentDomainsProvider.notifier).state = _domains;
        // (Optionnel) Stocke le SIRET localement si tu veux : SharedPreferences…

        await fakeSignIn(
          ref,
          name: widget.payload.fullName,
          role: UserRole.agent,
          refCode: widget.payload.refCode,
        );
      } else {
        await fakeSignIn(
          ref,
          name: widget.payload.fullName,
          role: UserRole.apporteur,
          refCode: widget.payload.refCode,
        );
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst); // retour -> router
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Finaliser votre profil'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Choix du rôle
          ToggleButtons(
            isSelected: [_pro == false, _pro == true],
            onPressed: (i) => setState(() => _pro = (i == 1)),
            borderRadius: BorderRadius.circular(12),
            children: const [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Text('Particulier'),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Text('Professionnel'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _pro
                ? 'Sélectionnez vos domaines d’activité et renseignez votre SIRET.'
                : 'Vous serez redirigé vers le tableau de bord apporteur d’affaires.',
            style: const TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 16),

          if (_pro) ...[
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in kServiceCategories)
                      FilterChip(
                        label: Text(c.label),
                        selected: _domains.contains(c.id),
                        onSelected: (sel) {
                          setState(() {
                            if (sel) {
                              _domains.add(c.id);
                            } else {
                              _domains.remove(c.id);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _siretCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'SIRET',
                hintText: '14 chiffres',
              ),
            ),
          ],

          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : _finish,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check_circle_outline),
              label: Text(_busy ? 'Configuration…' : 'Terminer'),
            ),
          ),
          const SizedBox(height: 6),
          if (_pro && _domains.isEmpty)
            Text(
              'Astuce : choisissez au moins un domaine pour recevoir des missions.',
              style: TextStyle(color: cs.secondary, fontSize: 12),
            ),
        ],
      ),
    );
  }
}
