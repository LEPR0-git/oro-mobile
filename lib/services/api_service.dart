import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/analyse_ia_resultat.dart';
import '../models/signalement.dart';
import '../models/utilisateur.dart';

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
}

class ApiService {
  ApiService({
    required http.Client client,
    String authUrl = const String.fromEnvironment(
      'ORO_AUTH_URL',
      defaultValue: String.fromEnvironment('ORO_API_URL'),
    ),
    String signalementsUrl = const String.fromEnvironment(
      'ORO_SIGNALEMENTS_URL',
      defaultValue: String.fromEnvironment('ORO_API_URL'),
    ),
  }) : _client = client,
       _authUrl = authUrl,
       _signalementsUrl = signalementsUrl;

  final http.Client _client;
  final String _authUrl;
  final String _signalementsUrl;

  Uri _route(String base, String path, [Map<String, String>? query]) {
    final uri = Uri.tryParse(base);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && !(kDebugMode && uri.scheme == 'http')) ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.userInfo.isNotEmpty) {
      throw const ApiException('Adresse du service ORO manquante ou invalide.');
    }
    final prefix = uri.path.replaceFirst(RegExp(r'/+$'), '');
    return uri.replace(path: '$prefix/api/v1/$path', queryParameters: query);
  }

  Future<T> _executer<T>(
    Future<http.Response> Function() appeler,
    int statutAttendu,
    T Function(dynamic) lire,
  ) async {
    try {
      final reponse = await appeler().timeout(const Duration(seconds: 25));
      if (reponse.statusCode != statutAttendu) {
        throw ApiException(switch (reponse.statusCode) {
          401 || 403 => 'Identifiants incorrects ou accès refusé.',
          413 => 'La photo dépasse la taille autorisée par le serveur.',
          400 || 422 => 'Le serveur a refusé les données envoyées.',
          _ => 'Service ORO indisponible (HTTP ${reponse.statusCode}).',
        });
      }
      return lire(jsonDecode(utf8.decode(reponse.bodyBytes)));
    } on TimeoutException {
      throw const ApiException('Le serveur met trop de temps à répondre.');
    } on http.ClientException {
      throw const ApiException('Connexion au serveur impossible.');
    } on FormatException {
      throw const ApiException('La réponse du serveur est invalide.');
    } on TypeError {
      throw const ApiException('La réponse du serveur est incomplète.');
    }
  }

  Future<Utilisateur> seConnecter(String email, String password) {
    final uri = _route(_authUrl, 'auth/login');
    return _executer(
      () => _client.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'email': email, 'password': password}),
      ),
      200,
      (json) => Utilisateur.fromJson(json as Map<String, dynamic>),
    );
  }

  Map<String, String> _entetesSignalements(Uri uri, String? accessToken) {
    if (accessToken != null && uri.scheme != 'https') {
      throw const ApiException('HTTPS est requis pour envoyer le jeton ORO.');
    }
    return {
      'Accept': 'application/json',
      if (accessToken != null) 'Authorization': 'Bearer $accessToken',
    };
  }

  Future<List<Signalement>> lister(
    String utilisateurId, {
    String? accessToken,
  }) {
    final uri = _route(_signalementsUrl, 'signalements', {
      'utilisateur_id': utilisateurId,
    });
    final demande = http.Request('GET', uri)
      ..followRedirects = false
      ..headers.addAll(_entetesSignalements(uri, accessToken));
    return _executer(
      () async => http.Response.fromStream(await _client.send(demande)),
      200,
      (json) {
        final lignes = json is Map<String, dynamic>
            ? json['signalements']
            : json;
        final resultats = (lignes as List).map((ligne) {
          final resultat = Signalement.fromJson(ligne as Map<String, dynamic>);
          if (resultat.utilisateurId != utilisateurId) {
            throw const FormatException('Signalement hors compte');
          }
          return resultat;
        }).toList();
        return resultats
          ..sort((a, b) => b.dateCreation.compareTo(a.dateCreation));
      },
    );
  }

  Future<Signalement> envoyer({
    required Uint8List jpeg,
    required String utilisateurId,
    required double latitude,
    required double longitude,
    required AnalyseIaResultat analyse,
    String? accessToken,
  }) {
    if (!analyse.confiance.isFinite ||
        analyse.confiance < 0 ||
        (analyse.estValide && analyse.confiance < AnalyseIaResultat.seuil) ||
        analyse.confiance > 1 ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180 ||
        jpeg.length < 3 ||
        jpeg[0] != 0xff ||
        jpeg[1] != 0xd8 ||
        jpeg[2] != 0xff) {
      throw const ApiException('Photo, analyse ou coordonnées invalides.');
    }
    final uri = _route(_signalementsUrl, 'signalements');
    final entetes = _entetesSignalements(uri, accessToken);
    final demande = http.MultipartRequest('POST', uri)
      ..headers.addAll(entetes)
      ..fields.addAll({
        'utilisateur_id': utilisateurId,
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'ia_est_valide': analyse.estValide.toString(),
        'ia_classe': analyse.classePredite,
        'ia_confiance': analyse.confiance.toString(),
        'ia_modele_version': analyse.versionModele,
      })
      ..files.add(
        http.MultipartFile.fromBytes(
          'photo',
          jpeg,
          filename: 'signalement.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      );
    demande.followRedirects = false;
    return _executer(
      () async => http.Response.fromStream(await _client.send(demande)),
      201,
      (json) {
        final resultat = Signalement.fromJson(json as Map<String, dynamic>);
        if (resultat.utilisateurId != utilisateurId) {
          throw const FormatException('Signalement hors compte');
        }
        return resultat;
      },
    );
  }
}
