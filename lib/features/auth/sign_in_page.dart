import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/session.dart';

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});
  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  UserRole _role = UserRole.apporteur;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Column(
                    children: [
                      Image.asset(
                        'assets/branding/bridgr_logo.png',
                        height: 64,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Bienvenue sur BrIdgr',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Crée des ponts entre particuliers et pros.\nDépose un lead ou accepte une mission.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                  const Text(
                    'Reliez apporteurs d’affaires et professionnels — déposez des leads, acceptez des missions, suivez vos gains.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),

                  // Connexion rapide (démo)
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Votre prénom (connexion rapide demo)',
                          ),
                          validator: (v) =>
                              (v == null || v.isEmpty) ? 'Requis' : null,
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<UserRole>(
                          value: _role,
                          decoration: const InputDecoration(labelText: 'Rôle'),
                          items: const [
                            DropdownMenuItem(
                              value: UserRole.apporteur,
                              child: Text('Particulier (apporteur)'),
                            ),
                            DropdownMenuItem(
                              value: UserRole.agent,
                              child: Text('Professionnel'),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _role = v ?? UserRole.apporteur),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () async {
                              if (_formKey.currentState!.validate()) {
                                await fakeSignIn(
                                  ref,
                                  name: _nameCtrl.text.trim(),
                                  role: _role,
                                );
                              }
                            },
                            child: const Text('Se connecter'),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: Divider(color: cs.outlineVariant)),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('ou'),
                      ),
                      Expanded(child: Divider(color: cs.outlineVariant)),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // CTA création de compte → flux multi-étapes
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => context.go('/auth/signup'),
                      icon: const Icon(Icons.person_add_alt),
                      label: const Text('Créer un compte'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
