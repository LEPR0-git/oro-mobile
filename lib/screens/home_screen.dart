import 'package:flutter/material.dart';

import '../models/signalement.dart';
import '../models/utilisateur.dart';
import '../services/api_service.dart';
import 'nouveau_signalement_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.api,
    required this.utilisateur,
    required this.onDeconnexion,
  });

  final ApiService api;
  final Utilisateur utilisateur;
  final VoidCallback onDeconnexion;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Signalement> _signalements = [];
  bool _chargement = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _actualiser();
  }

  Future<void> _actualiser() async {
    if (_chargement) return;
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      final resultats = await widget.api.lister(
        widget.utilisateur.id,
        accessToken: widget.utilisateur.accessToken,
      );
      if (mounted) setState(() => _signalements = resultats);
    } on ApiException catch (erreur) {
      if (mounted) setState(() => _erreur = erreur.message);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  Future<void> _nouveau() async {
    final confirmation = await Navigator.of(context).push<Signalement>(
      MaterialPageRoute(
        builder: (_) => NouveauSignalementScreen(
          api: widget.api,
          utilisateurId: widget.utilisateur.id,
          accessToken: widget.utilisateur.accessToken,
        ),
      ),
    );
    if (!mounted || confirmation == null) return;
    setState(() {
      _signalements = [
        confirmation,
        ..._signalements.where((s) => s.id != confirmation.id),
      ];
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Signalement reçu par ORO.')));
    await _actualiser();
  }

  String _libelle(String statut) => switch (statut) {
    'EN_TRAITEMENT' => 'En traitement',
    'VALIDE' => 'Validé',
    'REJETE' => 'Rejeté',
    'TRAITE' => 'Traité',
    _ => statut,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('ORO'),
        actions: [
          IconButton(
            tooltip: 'Actualiser les signalements',
            onPressed: _chargement ? null : _actualiser,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: widget.onDeconnexion,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _actualiser,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
          children: [
            Text(
              'Bonjour, ${widget.utilisateur.nom}',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Card(
              color: theme.colorScheme.primaryContainer,
              child: ListTile(
                leading: const Icon(Icons.eco_outlined),
                title: Text('${widget.utilisateur.greenTokens} Green Tokens'),
                subtitle: const Text('Solde à la connexion'),
              ),
            ),
            const SizedBox(height: 24),
            Text('Mes signalements', style: theme.textTheme.titleLarge),
            const SizedBox(height: 10),
            if (_chargement) const LinearProgressIndicator(),
            if (_erreur case final erreur?)
              Text(erreur, style: TextStyle(color: theme.colorScheme.error)),
            if (!_chargement && _erreur == null && _signalements.isEmpty)
              const Text('Vous n’avez encore envoyé aucun signalement.'),
            for (final signalement in _signalements)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(_libelle(signalement.statut)),
                  subtitle: Text(
                    '${MaterialLocalizations.of(context).formatShortDate(signalement.dateCreation.toLocal())}'
                    '${signalement.greenTokenAttribue ? ' · Green Token attribué' : ''}',
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _chargement ? null : _nouveau,
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('Signaler'),
      ),
    );
  }
}
