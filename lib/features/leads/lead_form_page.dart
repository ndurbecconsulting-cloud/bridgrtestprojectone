import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/widgets/app_scaffold.dart';
import 'lead_controller.dart';

// Optionnel (mock backend) – tu peux laisser ou commenter cet import :
import 'package:immowin/data/lead_repository.dart';

import 'package:immowin/features/gamification/xp_provider.dart';

class LeadFormPage extends ConsumerStatefulWidget {
  const LeadFormPage({super.key});
  @override
  ConsumerState<LeadFormPage> createState() => _LeadFormPageState();
}

class _LeadFormPageState extends ConsumerState<LeadFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _addressCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _detailsCtrl = TextEditingController();
  bool _submitting = false;

  // ⚠️ Navigation guard
  bool _allowPop = false;

  // ---------- Autosave (brouillon) ----------
  static const _kDraftAddress = 'draft_lead_address';
  static const _kDraftName = 'draft_lead_name';
  static const _kDraftPhone = 'draft_lead_phone';
  static const _kDraftDetails = 'draft_lead_details';

  Timer? _draftTimer;

  Future<void> _loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final a = prefs.getString(_kDraftAddress);
    final n = prefs.getString(_kDraftName);
    final p = prefs.getString(_kDraftPhone);
    final d = prefs.getString(_kDraftDetails);

    if (!mounted) return;
    if (a != null) _addressCtrl.text = a;
    if (n != null) _nameCtrl.text = n;
    if (p != null) _phoneCtrl.text = _prettyFrStatic(p);
    if (d != null) _detailsCtrl.text = d;
  }

  Future<void> _saveDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDraftAddress, _addressCtrl.text);
    await prefs.setString(_kDraftName, _nameCtrl.text);
    await prefs.setString(_kDraftPhone, _phoneCtrl.text);
    await prefs.setString(_kDraftDetails, _detailsCtrl.text);
  }

  void _scheduleDraftSave() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 400), _saveDraft);
  }

  Future<void> _clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kDraftAddress);
    await prefs.remove(_kDraftName);
    await prefs.remove(_kDraftPhone);
    await prefs.remove(_kDraftDetails);
  }

  // ---------- Helpers téléphone (format/validation/normalisation) ----------

  /// Normalise un numéro FR en E.164 : +33XXXXXXXXX
  /// - Accepte "0X XX XX XX XX", "0XXXXXXXXX", "+33 X XX XX XX XX", "0033X…"
  String? _tryNormalizeFrPhone(String input) {
    var s = input.trim();

    // retire espaces, points, tirets, parenthèses
    s = s.replaceAll(RegExp(r'[\s\.\-\(\)]'), '');

    // 0033 -> +33
    if (s.startsWith('0033')) {
      s = '+33${s.substring(4)}';
    }

    // +33 déjà présent
    if (s.startsWith('+33')) {
      final rest = s.substring(3);
      if (RegExp(r'^[1-9]\d{8}$').hasMatch(rest)) {
        return '+33$rest';
      }
      return null;
    }

    // Format national commençant par 0
    if (s.startsWith('0') && RegExp(r'^0[1-9]\d{8}$').hasMatch(s)) {
      return '+33${s.substring(1)}';
    }

    // Dernier cas tolérant : si l’utilisateur entre juste 9 chiffres valides (X########)
    if (RegExp(r'^[1-9]\d{8}$').hasMatch(s)) {
      return '+33$s';
    }

    return null; // invalide
  }

  /// Formatte un numéro FR saisi en temps réel (joli affichage)
  /// Retourne "0X XX XX XX XX" ou "+33 X XX XX XX XX"
  String _prettyFr(String raw) {
    var s = raw;

    // garde uniquement chiffres et un '+' éventuel
    s = s.replaceAll(RegExp(r'[^0-9\+]'), '');

    // force le '+' au début s'il existe
    if (s.contains('+')) {
      s = s.replaceAll('+', '');
      s = '+$s';
    }

    // +33 X XX XX XX XX
    if (s.startsWith('+33')) {
      final digits = s.substring(3).replaceAll(RegExp(r'[^0-9]'), '');
      final b = StringBuffer('+33 ');
      if (digits.isNotEmpty) {
        b.write(digits[0]);
        var i = 1;
        while (i < digits.length) {
          b.write(' ');
          final end = (i + 2) > digits.length ? digits.length : (i + 2);
          b.write(digits.substring(i, end));
          i += 2;
        }
      }
      return b.toString().trimRight();
    }

    // 0X XX XX XX XX
    if (s.startsWith('0')) {
      final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isEmpty) return '0';
      final b = StringBuffer();
      b.write(digits[0]); // 0
      if (digits.length > 1) {
        b.write(digits[1]); // X
        var i = 2;
        while (i < digits.length) {
          b.write(' ');
          final end = (i + 2) > digits.length ? digits.length : (i + 2);
          b.write(digits.substring(i, end));
          i += 2;
        }
      }
      return b.toString().trimRight();
    }

    // Par défaut : regrouper par 2 après le 1er digit (cas "n nus")
    final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    final b = StringBuffer();
    b.write(digits[0]);
    var i = 1;
    while (i < digits.length) {
      b.write(' ');
      final end = (i + 2) > digits.length ? digits.length : (i + 2);
      b.write(digits.substring(i, end));
      i += 2;
    }
    return b.toString().trimRight();
  }

  /// InputFormatter qui applique _prettyFr pendant la saisie.
  final TextInputFormatter _frPhoneFormatter = TextInputFormatter.withFunction(
    (oldValue, newValue) {
      final formatted = _prettyFrStatic(newValue.text);
      return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    },
  );

  // static pour pouvoir l'appeler dans le formatter
  static String _prettyFrStatic(String raw) {
    // même logique que _prettyFr, mais version statique
    var s = raw.replaceAll(RegExp(r'[^0-9\+]'), '');
    if (s.contains('+')) {
      s = s.replaceAll('+', '');
      s = '+$s';
    }
    if (s.startsWith('+33')) {
      final digits = s.substring(3).replaceAll(RegExp(r'[^0-9]'), '');
      final b = StringBuffer('+33 ');
      if (digits.isNotEmpty) {
        b.write(digits[0]);
        var i = 1;
        while (i < digits.length) {
          b.write(' ');
          final end = (i + 2) > digits.length ? digits.length : (i + 2);
          b.write(digits.substring(i, end));
          i += 2;
        }
      }
      return b.toString().trimRight();
    }
    if (s.startsWith('0')) {
      final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isEmpty) return '0';
      final b = StringBuffer();
      b.write(digits[0]); // 0
      if (digits.length > 1) {
        b.write(digits[1]); // X
        var i = 2;
        while (i < digits.length) {
          b.write(' ');
          final end = (i + 2) > digits.length ? digits.length : (i + 2);
          b.write(digits.substring(i, end));
          i += 2;
        }
      }
      return b.toString().trimRight();
    }
    final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    final b = StringBuffer();
    b.write(digits[0]);
    var i = 1;
    while (i < digits.length) {
      b.write(' ');
      final end = (i + 2) > digits.length ? digits.length : (i + 2);
      b.write(digits.substring(i, end));
      i += 2;
    }
    return b.toString().trimRight();
  }

  // ---------- Helpers détection de doublons ----------

  /// Clé d'adresse "normalisée" (minuscule, sans espaces/punctuations simples)
  String _addressKey(String input) {
    var s = input.toLowerCase().trim();
    s = s.replaceAll(RegExp(r'[\\s\\.,;:\\-_/\\(\\)]'), '');
    return s;
  }

  Future<bool> _confirmDuplicate(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Doublon probable'),
            content: const Text(
              'Un lead avec la même adresse ou le même téléphone existe déjà. '
              'Souhaitez-vous continuer quand même ?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Continuer'),
              ),
            ],
          ),
        ) ??
        false;
  }

  // ---------- Navigation guard (quitter avec brouillon) ----------

  bool get _hasUnsavedChanges =>
      _addressCtrl.text.trim().isNotEmpty ||
      _nameCtrl.text.trim().isNotEmpty ||
      _phoneCtrl.text.trim().isNotEmpty ||
      _detailsCtrl.text.trim().isNotEmpty;

  Future<bool> _onWillPop() async {
    if (_allowPop) return true; // pop autorisé (ex : après envoi réussi)
    if (_submitting) return false; // bloque pendant l'envoi
    if (!_hasUnsavedChanges) return true;

    final leave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Quitter le formulaire ?'),
            content: const Text(
              'Vous avez des informations non envoyées. '
              'Voulez-vous vraiment quitter ? (Le brouillon reste sauvegardé.)',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Rester'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Quitter'),
              ),
            ],
          ),
        ) ??
        false;

    return leave;
  }

  // ----------------------------- Lifecycle -----------------------------

  @override
  void initState() {
    super.initState();
    // Charger le brouillon, puis brancher les listeners
    _loadDraft().then((_) {
      _addressCtrl.addListener(_scheduleDraftSave);
      _nameCtrl.addListener(_scheduleDraftSave);
      _phoneCtrl.addListener(_scheduleDraftSave);
      _detailsCtrl.addListener(_scheduleDraftSave);
    });
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _addressCtrl.removeListener(_scheduleDraftSave);
    _nameCtrl.removeListener(_scheduleDraftSave);
    _phoneCtrl.removeListener(_scheduleDraftSave);
    _detailsCtrl.removeListener(_scheduleDraftSave);

    _addressCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  // ----------------------------- UI -----------------------------

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: AppScaffold(
        title: 'Nouveau lead',
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Adresse du bien',
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Adresse requise' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Nom du vendeur'),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Nom requis' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  inputFormatters: <TextInputFormatter>[
                    // autorise chiffres, +, espaces/.-()
                    FilteringTextInputFormatter.allow(
                        RegExp(r'[0-9\+\s\.\-\(\)]')),
                    _frPhoneFormatter,
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Téléphone',
                    hintText: 'Ex : 06 12 34 56 78 ou +33 6 12 34 56 78',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty)
                      return 'Téléphone requis';
                    final normalized = _tryNormalizeFrPhone(v);
                    if (normalized == null) {
                      return 'Numéro invalide (ex : 06 12 34 56 78 ou +33 6 12 34 56 78)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _detailsCtrl,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                      labelText: 'Précisions (optionnel)'),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_outlined),
                    label: Text(_submitting ? 'Envoi…' : 'Déposer le lead'),
                    onPressed: _submitting
                        ? null
                        : () async {
                            if (_formKey.currentState!.validate()) {
                              setState(() => _submitting = true);
                              try {
                                final address = _addressCtrl.text.trim();
                                final contactName = _nameCtrl.text.trim();
                                final rawPhone = _phoneCtrl.text.trim();
                                final phone = _tryNormalizeFrPhone(
                                    rawPhone); // +33XXXXXXXXX ou null
                                final details = _detailsCtrl.text.trim().isEmpty
                                    ? null
                                    : _detailsCtrl.text.trim();

                                // sécurité : le validator garantit que phone != null
                                final normalizedPhone = phone!;

                                // === Détection de doublon locale (adresse OU téléphone) ===
                                final existingLeads = ref.read(leadsProvider);
                                final addrKey = _addressKey(address);

                                final hasDuplicate = existingLeads.any((l) {
                                  final samePhone =
                                      (l.contactPhone == normalizedPhone);
                                  final sameAddress =
                                      (_addressKey(l.address) == addrKey);
                                  return samePhone || sameAddress;
                                });

                                if (hasDuplicate) {
                                  final proceed =
                                      await _confirmDuplicate(context);
                                  if (!proceed) {
                                    if (mounted) {
                                      setState(() => _submitting = false);
                                    }
                                    return;
                                  }
                                }

                                // 1) Enregistre localement (historique côté apporteur)
                                ref.read(leadsProvider.notifier).addLead(
                                      address: address,
                                      contactName: contactName,
                                      contactPhone:
                                          normalizedPhone, // <-- E.164
                                      details: details,
                                    );

                                // 2) (Optionnel) appel mock repo
                                // await ref.read(leadRepositoryProvider).submitLead(
                                //   address: address,
                                //   submittedBy: 'Apporteur',
                                // );

                                // 3) +5 XP pour l’apporteur
                                await ref.read(xpProvider.notifier).add(5);

                                // 4) petite latence pour voir le spinner (facultatif)
                                await Future.delayed(
                                    const Duration(milliseconds: 700));

                                // 5) effacer le brouillon puis feedback + retour
                                await _clearDraft();

                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                          'Lead enregistré. Attribution en cours…'),
                                    ),
                                  );
                                  // Autorise la fermeture de la page (bypass guard)
                                  _allowPop = true;
                                  Navigator.of(context).pop();
                                }
                              } finally {
                                if (mounted)
                                  setState(() => _submitting = false);
                              }
                            }
                          },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
