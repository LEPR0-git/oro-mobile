import 'dart:isolate';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/analyse_ia_resultat.dart';

typedef PhotoAnalysee = ({Uint8List jpeg, AnalyseIaResultat resultat});

class AnalyseIaService {
  static const _dimension = 224;
  static const _classes = 1000;

  Future<PhotoAnalysee> analyser(Uint8List photo) async {
    final modele = await rootBundle.load('assets/model.tflite');
    final libelles = await rootBundle.loadString('assets/labels.txt');
    final poids = modele.buffer.asUint8List(
      modele.offsetInBytes,
      modele.lengthInBytes,
    );
    final cache = await getTemporaryDirectory();
    final dossier = await cache.createTemp('oro-modele-');
    try {
      final fichier = await File(
        '${dossier.path}/model.tflite',
      ).writeAsBytes(poids);
      final chemin = fichier.path;
      return await Isolate.run(() {
        final version = 'r1-${sha256.convert(poids)}';
        return _inferer(photo, chemin, libelles, version);
      });
    } finally {
      await dossier.delete(recursive: true);
    }
  }

  static PhotoAnalysee _inferer(
    Uint8List photo,
    String chemin,
    String libelles,
    String versionModele,
  ) {
    final decodee = img.decodeImage(photo);
    if (decodee == null) throw const FormatException('Photo illisible');
    final orientee = img.bakeOrientation(decodee);
    final entree = img
        .copyResize(
          orientee,
          width: _dimension,
          height: _dimension,
          interpolation: img.Interpolation.linear,
        )
        .getBytes(order: img.ChannelOrder.rgb);

    final labels = libelles.trim().split(RegExp(r'\r?\n'));
    if (labels.length != _classes) {
      throw const FormatException('Classes du modèle incompatibles');
    }

    final options = InterpreterOptions()..threads = 2;
    late final Interpreter interpreteur;
    try {
      interpreteur = Interpreter.fromFile(File(chemin), options: options);
    } finally {
      options.delete();
    }
    late final AnalyseIaResultat resultat;
    try {
      final sortie = Uint8List(_classes);
      interpreteur.run(entree.buffer, sortie.buffer);
      var index = 0;
      for (var i = 1; i < sortie.length; i++) {
        if (sortie[i] > sortie[index]) index = i;
      }
      final quantification = interpreteur.getOutputTensor(0).params;
      final confiance =
          (sortie[index] - quantification.zeroPoint) * quantification.scale;
      final classe = labels[index];
      final estValide =
          classe == 'ashcan' && confiance >= AnalyseIaResultat.seuil;
      resultat = AnalyseIaResultat(
        estValide: estValide,
        versionModele: versionModele,
        classePredite: classe,
        confiance: confiance,
        motif: estValide
            ? 'Bac à déchets reconnu. Vérifiez la photo et la position avant l’envoi.'
            : 'Analyse locale incertaine. Si la photo montre des déchets, vous pouvez l’envoyer pour validation.',
      );
    } finally {
      interpreteur.close();
    }
    // Repartir des pixels pour retirer les métadonnées de la caméra du JPEG.
    final sansMetadonnees = img.Image.fromBytes(
      width: orientee.width,
      height: orientee.height,
      numChannels: 3,
      bytes: orientee.getBytes(order: img.ChannelOrder.rgb).buffer,
    );
    return (
      jpeg: img.encodeJpg(sansMetadonnees, quality: 85),
      resultat: resultat,
    );
  }
}
