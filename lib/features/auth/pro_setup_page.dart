import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/session.dart';
import '../../core/roles.dart';
import '../../data/lead_models.dart';

class ProSetupPage extends ConsumerStatefulWidget {
  const ProSetupPage({super.key, this.initialData});
  final Map<String, String>? initialData;

  @override
  ConsumerState<ProSetupPage> createState() => _ProSetupPageState();
}

class _ProSetupPageState extends ConsumerState<ProSetupPage> {
  final _siretCtrl = TextEditingController();
  final Set<String> _domains = {};

  bool _sending = false;

  @override
  void dispose() {
    _siretCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_domains.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sélectionnez au moins un domaine')),
      );
      return;
    }
    if (_siretCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Renseignez votre SIRET')),
      );
      return;
    }

    setState(() => _sending = true);
    try {
      // Applique les domaines & rôle pro (providers legacy utilisés par le dashboard)
      ref.read(agentDomainsProvider.notifier).state = _domains;
      ref.read(isAgentProvider.notifier).state = true;

      // Termine l’auth
      final name = widget.initialData?['name'] ?? 'Pro';
      final refCode = widget.initialData?['ref'];
      await fakeSignIn(
        ref,
        name: name,
        role: UserRole.agent,
        refCode: refCode,
      );
      if (!mounted) return;
      context.go('/'); // dashboard pro
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chips = kServiceCategories
        .map((c) => FilterChip(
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
            ))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Paramétrage professionnel')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Vos domaines',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: chips),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _siretCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'SIRET',
                      hintText: '14 chiffres',
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _sending ? null : _finish,
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.check),
                      label: Text(_sending ? '...' : 'Terminer'),
                    ),
                  )
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
