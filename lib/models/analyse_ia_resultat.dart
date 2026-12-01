class AnalyseIaResultat {
  static const double seuil = 0.65;

  final bool estValide;
  final String classePredite;
  final double confiance;
  final String motif;
  final String versionModele;

  AnalyseIaResultat({
    required this.estValide,
    required this.classePredite,
    required this.confiance,
    required this.motif,
    required this.versionModele,
  });
}
