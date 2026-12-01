import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../services/analyse_ia_service.dart';
import '../services/api_service.dart';

class NouveauSignalementScreen extends StatefulWidget {
  const NouveauSignalementScreen({
    super.key,
    required this.api,
    required this.utilisateurId,
    this.accessToken,
  });

  final ApiService api;
  final String utilisateurId;
  final String? accessToken;

  @override
  State<NouveauSignalementScreen> createState() =>
      _NouveauSignalementScreenState();
}

class _NouveauSignalementScreenState extends State<NouveauSignalementScreen> {
  final _camera = ImagePicker();
  final _analyse = AnalyseIaService();
  PhotoAnalysee? _photo;
  Position? _position;
  String? _progression;
  String? _erreur;

  Future<Position> _localiser() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const ApiException('Activez la localisation du téléphone.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const ApiException(
        'Autorisez la localisation pour ORO dans les réglages du téléphone.',
      );
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      throw const ApiException(
        'Autorisez la localisation pour géolocaliser la photo.',
      );
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
  }

  Future<void> _capturer() async {
    if (_progression != null) return;
    setState(() {
      _progression = 'Ouverture de l’appareil photo…';
      _erreur = null;
    });
    try {
      final fichier = await _camera.pickImage(
        source: ImageSource.camera,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 90,
        requestFullMetadata: false,
      );
      if (fichier == null || !mounted) return;
      setState(() {
        _photo = null;
        _position = null;
        _progression = 'Recherche de la position GPS…';
      });
      final position = await _localiser();
      if (!mounted) return;
      setState(() => _progression = 'Analyse sur le téléphone…');
      final photo = await _analyse.analyser(await fichier.readAsBytes());
      if (!mounted) return;
      setState(() {
        _photo = photo;
        _position = position;
      });
    } on ApiException catch (erreur) {
      if (mounted) setState(() => _erreur = erreur.message);
    } on TimeoutException {
      if (mounted) {
        setState(
          () => _erreur = 'Position GPS indisponible. Réessayez à ciel ouvert.',
        );
      }
    } on PlatformException catch (erreur) {
      if (mounted) {
        setState(
          () => _erreur = erreur.code.startsWith('camera_access')
              ? 'Autorisez la caméra pour ORO dans les réglages du téléphone.'
              : 'Impossible d’accéder à la caméra ou à la position GPS.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _erreur = 'Impossible d’analyser la photo sur ce téléphone.',
        );
      }
    } finally {
      if (mounted) setState(() => _progression = null);
    }
  }

  Future<void> _envoyer() async {
    final photo = _photo;
    final position = _position;
    if (_progression != null || photo == null || position == null) {
      return;
    }
    setState(() {
      _progression = 'Envoi à ORO…';
      _erreur = null;
    });
    try {
      final confirmation = await widget.api.envoyer(
        jpeg: photo.jpeg,
        utilisateurId: widget.utilisateurId,
        accessToken: widget.accessToken,
        latitude: position.latitude,
        longitude: position.longitude,
        analyse: photo.resultat,
      );
      if (!mounted) return;
      setState(() => _progression = null);
      Navigator.of(context).pop(confirmation);
    } on ApiException catch (erreur) {
      if (!mounted) return;
      setState(() {
        _erreur =
            '${erreur.message} Si l’envoi a été interrompu, vérifiez vos signalements avant de le refaire.';
        _progression = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    final position = _position;
    final occupe = _progression != null;
    return PopScope(
      canPop: !occupe,
      child: Scaffold(
        appBar: AppBar(title: const Text('Nouveau signalement')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              clipBehavior: Clip.antiAlias,
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: photo == null
                    ? const Center(
                        child: Icon(Icons.camera_alt_outlined, size: 52),
                      )
                    : Image.memory(photo.jpeg, fit: BoxFit.contain),
              ),
            ),
            const SizedBox(height: 14),
            if (_progression case final progression?) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 12),
              Text(progression),
            ] else if (photo != null) ...[
              Text(photo.resultat.motif),
              Text(
                'Classe prédite · ${photo.resultat.classePredite} '
                '(${(photo.resultat.confiance * 100).toStringAsFixed(1)} %)',
              ),
            ] else
              const Text(
                'Photographiez un bac débordant ou un dépôt de déchets sur place. La position sera jointe au signalement.',
              ),
            if (position != null)
              Text(
                'GPS · ${position.latitude.toStringAsFixed(5)}, '
                '${position.longitude.toStringAsFixed(5)} '
                '(± ${position.accuracy.round()} m)',
              ),
            if (_erreur case final erreur?) ...[
              const SizedBox(height: 12),
              Text(
                erreur,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: occupe ? null : _capturer,
              icon: const Icon(Icons.camera_alt_outlined),
              label: Text(
                photo == null ? 'Prendre une photo' : 'Reprendre la photo',
              ),
            ),
            if (photo != null && position != null)
              FilledButton.icon(
                onPressed: occupe ? null : _envoyer,
                icon: const Icon(Icons.send_outlined),
                label: const Text('Envoyer le signalement'),
              ),
          ],
        ),
      ),
    );
  }
}
