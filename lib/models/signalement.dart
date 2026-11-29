class Signalement {
  const Signalement({
    required this.id,
    required this.utilisateurId,
    required this.statut,
    required this.greenTokenAttribue,
    required this.dateCreation,
  });

  final String id;
  final String utilisateurId;
  final String statut;
  final bool greenTokenAttribue;
  final DateTime dateCreation;

  factory Signalement.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    if (id.trim().isEmpty) throw const FormatException('Identifiant vide');
    return Signalement(
      id: id,
      utilisateurId: json['utilisateur_id'] as String,
      statut: json['statut'] as String,
      greenTokenAttribue: json['green_token_attribue'] as bool,
      dateCreation: DateTime.parse(json['date_creation'] as String),
    );
  }
}
