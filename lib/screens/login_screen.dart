import 'package:flutter/material.dart';

import '../models/utilisateur.dart';
import '../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.api, required this.onConnexion});

  final ApiService api;
  final ValueChanged<Utilisateur> onConnexion;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _chargement = false;
  String? _erreur;

  @override
  void dispose() {
    _email.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _connecter() async {
    if (_chargement || !_form.currentState!.validate()) return;
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      final utilisateur = await widget.api.seConnecter(
        _email.text.trim(),
        _motDePasse.text,
      );
      if (mounted) widget.onConnexion(utilisateur);
    } on ApiException catch (erreur) {
      if (mounted) setState(() => _erreur = erreur.message);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AutofillGroup(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: CircleAvatar(
                          radius: 30,
                          backgroundColor: theme.colorScheme.primaryContainer,
                          foregroundColor: theme.colorScheme.onPrimaryContainer,
                          child: const Icon(Icons.eco_outlined, size: 32),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text('ORO', style: theme.textTheme.displaySmall),
                      const Text(
                        'Connectez-vous pour signaler des déchets et suivre leur prise en charge.',
                      ),
                      const SizedBox(height: 28),
                      TextFormField(
                        controller: _email,
                        enabled: !_chargement,
                        decoration: const InputDecoration(
                          labelText: 'Adresse e-mail',
                        ),
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username],
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        validator: (valeur) =>
                            RegExp(
                              r'^\S+@[^\s@]+\.\S+$',
                            ).hasMatch(valeur?.trim() ?? '')
                            ? null
                            : 'Saisissez une adresse e-mail valide.',
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _motDePasse,
                        enabled: !_chargement,
                        decoration: const InputDecoration(
                          labelText: 'Mot de passe',
                        ),
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        validator: (valeur) => (valeur ?? '').isEmpty
                            ? 'Saisissez votre mot de passe.'
                            : null,
                        onFieldSubmitted: (_) => _connecter(),
                      ),
                      if (_erreur case final erreur?) ...[
                        const SizedBox(height: 12),
                        Text(
                          erreur,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _chargement ? null : _connecter,
                        child: Text(
                          _chargement ? 'Connexion…' : 'Se connecter',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
