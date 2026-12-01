# ORO Mobile et le suivi MLOps

## Ce que le terminal fournit

Le mobile transmet une photo JPEG géolocalisée et un avis consultatif dans le multipart de `POST /api/v1/signalements`. Un avis incertain peut être envoyé. Le serveur conserve la responsabilité de sa décision et renvoie l'identifiant du signalement.

| Champ | Utilisation |
| --- | --- |
| `ia_est_valide` | Avis local positif ou incertain, envoyé sous forme de texte `true` ou `false`. |
| `ia_classe` et `ia_confiance` | Classe dominante et score réel entre 0 et 1. Le score correspond à cette classe. |
| `ia_modele_version` | Nouveau champ multipart. Sa valeur est composée de `r1-` et du SHA-256 des poids effectivement chargés. `r1` désigne le prétraitement et la règle de décision actuels. Incrémenter cette révision si ces éléments changent. |

Le fichier `api_demo.py` restitue la version avec le signalement créé ; un ancien APK peut omettre le champ. La démo permet de contrôler le transport, et garde ses enregistrements en mémoire. Pour constituer un dataset, utiliser les photos conservées par le service de Réception avec les accès prévus par l'équipe.

## Vérification du contrat serveur

Référence examinée : [Réception et Validation au commit 09485dd](https://github.com/madariyatigue-source/Micro-service-de-mod-les-de-traitement-de-signalement-photo-localisation/commit/09485dd2095e6a81d1436f7cab53518830981363).

| Point | Ce que le code serveur fournit | Intervention attendue |
| --- | --- | --- |
| Avis local | Le POST accepte `false`, conserve les trois champs historiques sous `ia_embarquee` et déclenche la validation serveur. | Ajouter `ia_modele_version` en champ facultatif et le conserver sous `ia_embarquee.modele_version`. Les lignes historiques pourront porter une version absente. |
| Prédiction serveur | La phase image calcule `waste_score`, `model_version` et la concordance si l'avis mobile existe. Le suivi interne par ID donne des détails de prévalidation et de décision métier. | Fournir au binôme un export interne paginé, ou un accès en lecture dédié. Inclure l'identifiant, une référence photo exploitable, les deux avis, leurs versions et, séparément, le statut métier. Exposer un verdict image explicite pour distinguer les prédictions des erreurs techniques. |
| Auth | Le POST et le GET mobiles exigent un Bearer RS256 et contrôlent l'identité. Le service examiné ne délivre pas le jeton de connexion. | Valider avec l'équipe Auth : `POST /api/v1/auth/login` retourne le profil attendu et `access_token` à la racine. Confirmer la clé publique, l'issuer, l'audience, la durée et le claim utilisateur. Le mobile conserve ce jeton en mémoire et transmet le Bearer sur POST et GET signalements via HTTPS. La connexion démo reste utilisable sans jeton. |
| Validation déployée | Le code de stockage et de validation existe. | Vérifier le service déployé, le modèle serveur chargé, l'accès aux photos et les échanges Auth, Réception et Validation sur un signalement réel. |

La route publique GET liste les signalements du compte connecté. Elle ne fournit pas un export MLOps. La clé du suivi interne doit rester côté serveur. Le nouveau champ est émis par Flutter et accepté par la démo ; la révision du serveur examinée ne le conserve pas encore.

## Travail du binôme chargé du MLOps

1. **Collecter.** Avec l'équipe Réception, définir un export interne limité aux photos utilisables pour cet objectif. Importer par identifiant pour dédupliquer les relances. Enregistrer les versions, l'origine, les références des photos et les prédictions disponibles. Un résultat image manquant reste absent.
2. **Annoter.** Configurer une file dans Label Studio ou une interface web équivalente. Afficher la photo, l'avis du mobile et, si disponible, la proposition serveur. Saisir séparément l'étiquette vérifiée (`pertinent`, `hors_sujet`, `a_revoir`) et le type de scène. Vérifier les désaccords et échantillonner aussi les accords. Un rejet métier lié au GPS, à la zone ou au doublon reste une information distincte.
3. **Mesurer.** Sur des scènes distinctes et un lot de test réservé, produire les deux ratios du préfiltre : hors-sujet écartés / hors-sujet examinés ; vrais dépôts bloqués / vrais dépôts examinés. Rapporter séparément les petits dépôts et les effectifs. Les seuils de revue et de publication sont à fixer avec l'équipe.
4. **Améliorer.** Si le bilan justifie une correction, versionner le lot annoté, entraîner un candidat sur le VPS et exporter une version LiteRT. Fournir les poids, les labels, la convention d'entrée et de sortie, les métriques par scène et la latence sur téléphone. Garder la validation humaine avant de publier et tester d'abord le filtre sans bloquer les envois.
5. **Livrer.** Un export reproductible, un projet d'annotation, un rapport comparatif et, quand le modèle est prêt, un paquet modèle avec ses critères d'acceptation. Un export identique relancé deux fois ne doit pas créer de doublons.

## Recette à faire ensemble

- Connecter l'APK via Auth, envoyer une photo avec avis incertain et constater HTTP 201 puis sa présence dans l'historique.
- Vérifier que l'identifiant du POST correspond à l'export et que les versions mobile et serveur sont renseignées indépendamment.
- Prendre un dépôt au sol reconnu par le serveur avec un avis mobile incertain ; contrôler le pré-étiquetage et la confirmation humaine.
- Vérifier qu'un rejet GPS avec déchets visibles conserve une étiquette image pertinente après annotation.
- Vérifier qu'un ancien APK sans version peut envoyer et que son enregistrement est identifiable comme historique.
