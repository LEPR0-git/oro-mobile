# ORO Mobile

Terminal citoyen Flutter pour photographier un bac débordant ou un dépôt de déchets sur place, vérifier la photo sur le téléphone et transmettre le signalement géolocalisé aux services ORO. Le tableau de bord présente les signalements, leur statut et les Green Tokens confirmés par le serveur.

## Démarrage

Installez Flutter 3.32.8 ou une version compatible avec Dart 3.8. Le build Android utilise Android SDK Platform 36, le NDK 27.0.12077973 et JDK 17. Le build iOS se fait sur macOS avec Xcode et CocoaPods. Python 3 sert à préparer les poids du modèle et à lancer la démonstration.

```bash
git clone https://github.com/LEPR0-git/oro-mobile.git
cd oro-mobile
python3 scripts/preparer_modele.py
flutter pub get
```

Utilisez cette commande si une passerelle HTTPS expose les deux services.

```bash
flutter run --dart-define=ORO_API_URL=https://api.votre-domaine.tld
```

Indiquez les deux URL si les services sont déployés séparément.

```bash
flutter run \
  --dart-define=ORO_AUTH_URL=https://auth.votre-domaine.tld \
  --dart-define=ORO_SIGNALEMENTS_URL=https://signalements.votre-domaine.tld
```

Renseignez les adresses des services sans le suffixe `/api/v1`. L’application l’ajoute. Les deux variables spécialisées priment chacune sur la passerelle commune. Les compilations distribuées exigent HTTPS. La session dure tant que l’application reste ouverte.

## Démonstration Android

L’API de démonstration est un serveur local distinct qui fournit un compte fictif et un exemple de récompense déjà attribuée. Les nouveaux signalements restent en mémoire jusqu’à son redémarrage. L’analyse photo utilise le vrai modèle, y compris avec ce serveur.

```bash
python3 scripts/api_demo.py
```

Dans un second terminal, lancez Flutter sur l’émulateur Android.

```bash
flutter run --dart-define=ORO_API_URL=http://10.0.2.2:8080
```

Sur un téléphone Android, activez le débogage USB et exécutez ces commandes.

```bash
adb reverse tcp:8080 tcp:8080
flutter run --dart-define=ORO_API_URL=http://127.0.0.1:8080
```

Connectez-vous avec `demo@oro.test` et `oro-demo`. Lors de la capture, autorisez la caméra et la localisation. Photographiez un bac débordant ou un dépôt de déchets. Après la capture et la géolocalisation, vérifiez l’aperçu puis envoyez le signalement, même si l’analyse locale est incertaine. Il apparaît au statut `EN_TRAITEMENT`.

## Contrat d’intégration

| Action | Route | Réponse utilisée |
| --- | --- | --- |
| Connexion | `POST /api/v1/auth/login` | Compte et solde de Green Tokens |
| Envoi | `POST /api/v1/signalements` | HTTP 201 et signalement créé |
| Historique | `GET /api/v1/signalements?utilisateur_id={id}` | Liste des signalements et indicateurs de récompense |

L’avis local est transmis dans `ia_est_valide`, avec la classe prédite et son score. L’API de démo accepte les deux valeurs. Avant le raccordement au service de réception réel, celui-ci doit accepter les deux valeurs et transmettre les cas incertains à la validation.

Le client accepte un tableau JSON ou un objet contenant `signalements` pour la liste, dont l’enveloppe reste à confirmer avec l’équipe Réception. La route de changement de statut et l’attribution des Green Tokens sont opérées côté serveur. Voir le [rapport technique](docs/RAPPORT_TECHNIQUE.md) pour les détails et les limites du modèle.

## Vérification

```bash
flutter analyze
flutter test
```

## Intégration MLOps

Le [contrat de collecte et la répartition du travail](docs/INTEGRATION_MLOPS.md) décrivent la version du modèle transmise par l'APK, le raccordement Auth/Réception et le parcours d'annotation du binôme.
