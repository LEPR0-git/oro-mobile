# Rapport de réalisation du terminal mobile ORO

## Point de départ et architecture

La base fournie était un prototype Flutter composé de trois écrans. La connexion et la confirmation d’envoi pouvaient réussir localement malgré une erreur réseau. L’analyse retournait un score fixe pour les fichiers suffisamment gros et une permission GPS refusée produisait les coordonnées 0,0.

La réalisation conserve Flutter et sépare les écrans, les modèles de données, le client HTTP et le service d’inférence. Le parcours commence par le compte fourni par l’API Auth, puis récupère l’historique depuis l’API Réception. La création passe par la caméra, une position GPS réelle et une analyse locale. Après prévisualisation, l’utilisateur décide d’envoyer le JPEG et ses coordonnées. L’écran affiche la réussite après le HTTP 201 et une réponse valide du serveur.

Le client envoie les champs multipart `photo`, `utilisateur_id`, `latitude`, `longitude`, `ia_est_valide`, `ia_classe` et `ia_confiance`. Il utilise le statut et la date retournés par le service. Une erreur de capture, de localisation, d’inférence ou de transmission s’affiche dans le parcours concerné. Une transmission interrompue peut avoir abouti côté serveur. Le client demande alors de vérifier l’historique et évite tout renvoi automatique. Il faudrait une clé d’idempotence reconnue par l’API pour fiabiliser un renvoi automatique.

```mermaid
sequenceDiagram
    actor C as Citoyen
    participant M as Terminal ORO
    participant A as Auth
    participant R as Réception
    C->>M: Se connecter
    M->>A: Envoyer les identifiants
    A-->>M: Compte et solde
    C->>M: Photographier
    M->>M: GPS et analyse LiteRT
    M-->>C: Aperçu et avis local
    C->>M: Confirmer l’envoi
    M->>R: Envoyer le JPEG, le GPS et l’avis local
    R-->>M: Signalement créé
    M->>R: Demander l’historique
    R-->>M: Statuts et récompenses
```

## Modèle embarqué

J’ai retenu **EfficientNet-Lite0 préentraîné sur ImageNet, dans sa variante quantifiée 8 bits publiée pour MediaPipe**. Le fichier fait environ 5,2 Mio. Il s’installe avec le paquet de l’application et s’exécute sur le téléphone via LiteRT. Le script de préparation vérifie la somme SHA-256 avant de mettre en place les poids et les libellés. Aucune requête réseau n’intervient pendant l’inférence.

La photo est corrigée selon son orientation puis redimensionnée en RGB 224 × 224. Le modèle produit 1 000 scores quantifiés. L’application déquantifie le score de la classe dominante selon les paramètres du tenseur de sortie. Elle considère l’avis local comme positif lorsque la classe dominante est `ashcan` et que le score est au moins de 0,65. Si l’avis est incertain, le mobile envoie `ia_est_valide=false` et la prédiction mesurée avec le signalement. La décision finale relève de la validation serveur. Le décodage et l’inférence tournent dans un isolate Dart. Le JPEG envoyé est régénéré à partir des pixels pour retirer les métadonnées originales de la caméra.

**Portée actuelle.** Ce filtre reconnaît une catégorie générique de poubelles. Une poubelle vide peut être acceptée. La mesure du remplissage et la reconnaissance des dépôts sauvages ou des tas de déchets au sol demandent un modèle dédié. Le seuil reprend le contrat API et n’a pas été calibré sur des scènes ORO. Le score du réseau est un score de classification, sans garantie de fiabilité sur le terrain.

Pour couvrir les catégories métier, l’équipe IA pourra livrer un modèle LiteRT entraîné sur des photos de bacs pleins, de dépôts sauvages et de tas au sol, ainsi que sur des exemples négatifs comme les bacs vides et les déchets isolés. Évaluer les faux refus et les faux accords sur des sites séparés de l’entraînement, puis mesurer la latence sur un Android d’entrée de gamme, permettra de décider du seuil avant déploiement. Les poids, les libellés et le prétraitement doivent évoluer ensemble.

Les poids proviennent de la [ressource officielle MediaPipe EfficientNet-Lite0, version 1](https://storage.googleapis.com/mediapipe-models/image_classifier/efficientnet_lite0/int8/1/efficientnet_lite0.tflite).

## Intégration avec les autres équipes

| Sujet | Comportement du terminal | Point d’intégration |
| --- | --- | --- |
| Authentification | La réponse de connexion ouvre une session locale en mémoire. | Le contrat doit encore définir l’inscription, le jeton d’accès et la validation du propriétaire côté service. Un identifiant transmis dans un champ ou une URL ne prouve pas l’identité. |
| Historique | Actualisation manuelle et après envoi. Étiquettes pour les quatre statuts documentés. | Confirmer la forme de la liste, notamment si l’API devient paginée. |
| Green Tokens | Chaque récompense est affichée selon `green_token_attribue`. Le total affiché vient du dernier login. | Le service Green Token garantit l’attribution unique. Une route de profil ou de solde est nécessaire pour actualiser le total en cours de session. Le PDF ne définit pas de registre de transactions. |
| Stockage et traitement | Le terminal envoie le JPEG à la réception et lit ses statuts. | Google Drive, MongoDB et la route PATCH appartiennent aux services externes. |
| Démonstration | Fixture HTTP locale avec compte et signalement fictifs. Le parcours photo utilise l’inférence embarquée. | Utiliser les URL HTTPS de l’équipe pour un essai d’intégration avec les vrais services. |

## Vérifications

- `flutter analyze` a terminé sans anomalie et les six tests Flutter ont réussi. Ils couvrent les champs de connexion, le refus d’accès, le multipart, la frontière du seuil, le tri de l’historique et la restitution des récompenses.
- Le serveur de démonstration a retourné 200 pour le compte fictif, 401 pour une connexion incorrecte et 201 pour un signalement multipart. Le nouveau signalement est réapparu dans la liste au statut `EN_TRAITEMENT`. Le test multipart de l’avis consultatif vérifie aussi la réception d’un avis incertain à 7,8 % et le refus des données invalides.
- Le bundle Flutter et l’APK Android ARM64 de débogage ont été générés. Le contrôle de l’APK a confirmé sa signature, la présence de la bibliothèque native LiteRT et l’empreinte SHA-256 des poids embarqués.
- L’inférence des poids LiteRT a été vérifiée séparément sur ordinateur. Deux photos de poubelles ont obtenu 91,8 % et 68,0 % pour `ashcan`. Une autre poubelle a été classée `bucket` et aurait été refusée avec l’ancien filtre. Ces exemples vérifient le chemin de calcul et illustrent les faux refus possibles. [Photo Bin.JPG](https://commons.wikimedia.org/wiki/File:Bin.JPG), [photo JavaClean 240 liter](https://commons.wikimedia.org/wiki/File:JavaClean_240_liter.jpg), [photo Garbage can](https://commons.wikimedia.org/wiki/File:Garbage_can.jpg).

Les essais sur téléphone physique, la compilation iOS et la validation contre les services déployés restent à effectuer. Les URL de ces services restent à renseigner.
