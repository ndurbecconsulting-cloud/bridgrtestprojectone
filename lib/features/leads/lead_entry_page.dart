import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/roles.dart';
import '../../data/lead_models.dart';
import '../../data/lead_repository.dart';

class LeadEntryPage extends ConsumerStatefulWidget {
  const LeadEntryPage({super.key});

  @override
  ConsumerState<LeadEntryPage> createState() => _LeadEntryPageState();
}

class _LeadEntryPageState extends ConsumerState<LeadEntryPage> {
  final _formKey = GlobalKey<FormState>();
  String? _service;
  final _addrCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final List<TextEditingController> _photoCtrls = [TextEditingController()];

  bool _sending = false;

  @override
  void dispose() {
    _addrCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _descCtrl.dispose();
    for (final c in _photoCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _addPhotoField() {
    setState(() => _photoCtrls.add(TextEditingController()));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
    final uid = ref.read(currentUserIdProvider);
    final photos = _photoCtrls
        .map((c) => c.text.trim())
        .where((u) => u.isNotEmpty)
        .toList();

    setState(() => _sending = true);
    try {
      await ref.read(leadRepositoryProvider).depositLead(
            createdBy: uid,
            service: _service!,
            address: _addrCtrl.text.trim(),
            contactName: _nameCtrl.text.trim(),
            contactPhone: _phoneCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            photos: photos,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lead déposé ✔')),
      );
      try {
        await HapticFeedback.lightImpact();
      } catch (_) {}
      Navigator.of(context).pop(); // ou context.go('/leads');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Déposer un lead',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      decoration:
                          const InputDecoration(labelText: 'Service recherché'),
                      items: [
                        for (final c in kServiceCategories)
                          DropdownMenuItem(value: c.id, child: Text(c.label)),
                      ],
                      onChanged: (v) => setState(() => _service = v),
                      validator: (v) => (v == null || v.isEmpty)
                          ? 'Choisir un service'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _addrCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Adresse',
                        hintText: '12 rue Paradis, 13001 Marseille',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Adresse requise'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nom du contact',
                        hintText: 'Mme/M. …',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Téléphone',
                        hintText: '+33…',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      minLines: 3,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'Précisions sur la mission…',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Photos (URL) — optionnel',
                          style: Theme.of(context).textTheme.labelLarge),
                    ),
                    const SizedBox(height: 8),
                    for (int i = 0; i < _photoCtrls.length; i++) ...[
                      TextFormField(
                        controller: _photoCtrls[i],
                        decoration: InputDecoration(
                          hintText: 'https://…',
                          suffixIcon: i == _photoCtrls.length - 1
                              ? IconButton(
                                  onPressed: _addPhotoField,
                                  icon: const Icon(Icons.add_link),
                                  tooltip: 'Ajouter un lien photo',
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _sending ? null : _submit,
                        icon: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send_outlined),
                        label: Text(_sending ? 'Envoi…' : 'Envoyer le lead'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
