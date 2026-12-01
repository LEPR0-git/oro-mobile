class Utilisateur {
  const Utilisateur({
    required this.id,
    required this.nom,
    required this.email,
    required this.greenTokens,
    this.accessToken,
  });

  final String id;
  final String nom;
  final String email;
  final int greenTokens;
  final String? accessToken;

  factory Utilisateur.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    if (id.trim().isEmpty) throw const FormatException('Identifiant vide');
    final solde = json['green_tokens'] as int;
    if (solde < 0) throw const FormatException('Solde invalide');
    return Utilisateur(
      id: id,
      nom: json['nom'] as String,
      email: json['email'] as String,
      greenTokens: solde,
      accessToken: json['access_token'] as String?,
    );
  }
}
