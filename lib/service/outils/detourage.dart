import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_subject_segmentation/google_mlkit_subject_segmentation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:spiphoto_app/service/outils/traitement_image.dart';

/// Issue du détourage du sujet.
enum EtatDetourage {
  /// Sujet trouvé : le masque est disponible.
  sujet,

  /// Aucun sujet net au premier plan (paysage…) : pas de flou simulé.
  aucunSujet,

  /// ML Kit indisponible (module des services Google Play pas encore
  /// téléchargé, pas de services Google Play…).
  indisponible,
}

/// Masque du sujet d'une photo et ce qu'il en ressort.
class Detourage {
  final EtatDetourage etat;
  final MasqueSujet? masque;

  const Detourage(this.etat, [this.masque]);

  /// Plus grand côté de l'image détourée : le masque sert pour toutes les
  /// définitions (il est agrandi), et reste léger à transférer.
  static const int cote = 640;

  /// Part minimale de l'image occupée par le sujet pour qu'il compte.
  static const double partMinimale = 0.01;

  /// Détoure le sujet de [image] (déjà redressée) avec ML Kit, sur le
  /// téléphone (rien n'est envoyé).
  static Future<Detourage> detourer(ImageRgb image) async {
    final File fichier =
        File('${(await getTemporaryDirectory()).path}/detourage.jpg');
    final SubjectSegmenter segmenteur = SubjectSegmenter(
      options: SubjectSegmenterOptions(
        enableForegroundBitmap: false,
        enableForegroundConfidenceMask: true,
        enableMultipleSubjects: SubjectResultOptions(
            enableConfidenceMask: false, enableSubjectBitmap: false),
      ),
    );
    try {
      // Image réduite, sans EXIF : le masque a exactement sa taille.
      final ImageRgb petite = await Isolate.run(() => reduire(image, cote));
      await fichier.writeAsBytes(await Isolate.run(
          () => img.encodeJpg(petite.versImage(), quality: 90)));
      final SubjectSegmentationResult resultat =
          await segmenteur.processImage(InputImage.fromFilePath(fichier.path));
      final List<double>? confiance = resultat.foregroundConfidenceMask;
      if (confiance == null ||
          confiance.length != petite.largeur * petite.hauteur) {
        return const Detourage(EtatDetourage.indisponible);
      }
      final MasqueSujet masque = MasqueSujet(
          petite.largeur,
          petite.hauteur,
          confiance is Float32List
              ? confiance
              : Float32List.fromList(confiance));
      return masque.partSujet < partMinimale
          ? const Detourage(EtatDetourage.aucunSujet)
          : Detourage(EtatDetourage.sujet, masque);
    } catch (e) {
      debugPrint('Détourage : $e');
      return const Detourage(EtatDetourage.indisponible);
    } finally {
      segmenteur.close().ignore();
      fichier.delete().ignore();
    }
  }
}
