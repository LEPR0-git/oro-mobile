import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oro_mobile/models/analyse_ia_resultat.dart';
import 'package:oro_mobile/services/api_service.dart';

Map<String, dynamic> signalement(String id, String statut, String date) => {
  'id': id,
  'utilisateur_id': 'usr_1',
  'statut': statut,
  'green_token_attribue': statut == 'TRAITE',
  'date_creation': date,
};

ApiService api(MockClient client) => ApiService(
  client: client,
  authUrl: 'https://auth.example',
  signalementsUrl: 'https://signalements.example',
);

const jpegMinimal = [0xff, 0xd8, 0xff];

AnalyseIaResultat resultat(double score) => AnalyseIaResultat(
  estValide: true,
  classePredite: 'ashcan',
  versionModele: 'r1-test',
  confiance: score,
  motif: '',
);

void main() {
  test('connexion JSON et lecture du solde serveur', () async {
    final service = api(
      MockClient((request) async {
        expect(
          request.url.toString(),
          'https://auth.example/api/v1/auth/login',
        );
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'email': 'oro@example.org',
          'password': 'demo',
        });
        return http.Response(
          jsonEncode({
            'id': 'usr_1',
            'nom': 'ORO',
            'email': 'oro@example.org',
            'green_tokens': 12,
            'access_token': 'jeton-test',
          }),
          200,
        );
      }),
    );
    final utilisateur = await service.seConnecter('oro@example.org', 'demo');
    expect(utilisateur.greenTokens, 12);
    expect(utilisateur.accessToken, 'jeton-test');
  });

  test('un refus Auth ne fabrique aucune session', () async {
    final service = api(MockClient((_) async => http.Response('{}', 401)));
    await expectLater(
      service.seConnecter('oro@example.org', 'incorrect'),
      throwsA(isA<ApiException>()),
    );
  });

  test('envoi multipart avec une photo et validation du 201', () async {
    final service = api(
      MockClient((request) async {
        expect(
          request.url.toString(),
          'https://signalements.example/api/v1/signalements',
        );
        expect(request.method, 'POST');
        expect(request.headers['authorization'], 'Bearer jeton-test');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data; boundary='),
        );
        final corps = latin1.decode(request.bodyBytes);
        for (final champ in {
          'utilisateur_id': 'usr_1',
          'latitude': '3.8',
          'longitude': '11.5',
          'ia_est_valide': 'true',
          'ia_classe': 'ashcan',
          'ia_confiance': '0.65',
          'ia_modele_version': 'r1-test',
        }.entries) {
          expect(
            corps,
            contains('name="${champ.key}"\r\n\r\n${champ.value}\r\n'),
          );
        }
        expect(corps, contains('name="photo"; filename="signalement.jpg"'));
        expect(corps, contains('content-type: image/jpeg'));
        expect(corps, contains(latin1.decode(jpegMinimal)));
        return http.Response(
          jsonEncode(
            signalement('sig_1', 'EN_TRAITEMENT', '2026-11-28T15:45:00Z'),
          ),
          201,
        );
      }),
    );
    final resultatEnvoi = await service.envoyer(
      jpeg: Uint8List.fromList(jpegMinimal),
      utilisateurId: 'usr_1',
      latitude: 3.8,
      longitude: 11.5,
      analyse: resultat(0.65),
      accessToken: 'jeton-test',
    );
    expect(resultatEnvoi.statut, 'EN_TRAITEMENT');
  });

  test('envoi d’un avis incertain avec son score original', () async {
    final service = api(
      MockClient((request) async {
        final corps = latin1.decode(request.bodyBytes);
        expect(corps, contains('name="ia_est_valide"\r\n\r\nfalse\r\n'));
        expect(corps, contains('name="ia_classe"\r\n\r\nbucket\r\n'));
        expect(corps, contains('name="ia_confiance"\r\n\r\n0.078\r\n'));
        return http.Response(
          jsonEncode(
            signalement('sig_2', 'EN_TRAITEMENT', '2026-11-28T15:45:00Z'),
          ),
          201,
        );
      }),
    );
    final resultatEnvoi = await service.envoyer(
      jpeg: Uint8List.fromList(jpegMinimal),
      utilisateurId: 'usr_1',
      latitude: 3.8,
      longitude: 11.5,
      analyse: AnalyseIaResultat(
        estValide: false,
        classePredite: 'bucket',
        versionModele: 'r1-test',
        confiance: 0.078,
        motif: 'Analyse locale incertaine.',
      ),
    );
    expect(resultatEnvoi.statut, 'EN_TRAITEMENT');
  });

  test('un avis positif incohérent ne déclenche aucun POST', () {
    final service = api(MockClient((_) async => fail('POST inattendu')));
    expect(
      () => service.envoyer(
        jpeg: Uint8List.fromList(jpegMinimal),
        utilisateurId: 'usr_1',
        latitude: 3.8,
        longitude: 11.5,
        analyse: resultat(0.649),
      ),
      throwsA(isA<ApiException>()),
    );
  });

  test('un jeton ne part pas vers une API HTTP', () {
    final service = ApiService(
      client: MockClient((_) async => fail('Requête HTTP inattendue')),
      signalementsUrl: 'http://192.168.1.10:8080',
    );
    expect(
      () => service.lister('usr_1', accessToken: 'jeton-test'),
      throwsA(isA<ApiException>()),
    );
  });

  test('historique trié et récompense issue du serveur', () async {
    final service = api(
      MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.headers['authorization'], 'Bearer jeton-test');
        expect(request.url.queryParameters, {'utilisateur_id': 'usr_1'});
        return http.Response(
          jsonEncode([
            signalement('ancien', 'EN_TRAITEMENT', '2026-11-27T15:45:00Z'),
            signalement('recent', 'TRAITE', '2026-11-28T15:45:00Z'),
          ]),
          200,
        );
      }),
    );
    final historique = await service.lister('usr_1', accessToken: 'jeton-test');
    expect(historique.map((s) => s.id), ['recent', 'ancien']);
    expect(historique.first.greenTokenAttribue, isTrue);
  });
}
