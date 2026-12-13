// Lecture des réglages réels d'une photo JPEG dans ses données EXIF.
// Dart pur (paquet image, aucun import Flutter).

import 'dart:typed_data';

import 'package:image/image.dart' show IfdValue, decodeJpgExif;
import 'package:spiphoto_app/service/outils/simulation.dart';

/// Ouverture, durée de pose et ISO lus dans les EXIF de [jpeg] ; null si
/// l'un manque (photo retouchée, téléphone qui ne les écrit pas).
ReglagesPhoto? reglagesDepuisJpeg(Uint8List jpeg) {
  final exif = decodeJpgExif(jpeg);
  if (exif == null) return null;
  // Normalement dans le sous-répertoire EXIF ; certains appareils les
  // mettent dans le répertoire principal.
  IfdValue? lire(String tag) => exif.exifIfd[tag] ?? exif.imageIfd[tag];
  return ReglagesPhoto.depuisValeurs(
    ouverture: lire('FNumber')?.toDouble(),
    duree: lire('ExposureTime')?.toDouble(),
    iso: lire('ISOSpeed')?.toInt(),
  );
}
