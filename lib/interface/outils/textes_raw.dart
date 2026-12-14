// Textes de l'outil « Du capteur à l'image », en français (fonctions pures,
// sans import Flutter, testées). Espace fine insécable pour les milliers
// (« 16 384 »), espace insécable avant « % » et les deux-points.
import 'package:spiphoto_app/service/outils/raw.dart';

/// Étapes du parcours, dans l'ordre.
enum EtapeRaw { photosites, bayer }

String titreEtape(EtapeRaw e) => switch (e) {
      EtapeRaw.photosites => 'Les photosites',
      EtapeRaw.bayer => 'La matrice de Bayer',
    };

String explicationEtape(EtapeRaw e) => switch (e) {
      EtapeRaw.photosites => 'Le capteur est une grille de photosites. '
          'Chacun compte la lumière qu\'il reçoit pendant la pose, sans en '
          'voir la couleur. Quand il est plein, il sature\u00A0: toute '
          'lumière en plus est perdue, c\'est une haute lumière brûlée.',
      EtapeRaw.bayer => 'Pour voir les couleurs, chaque photosite est '
          'coiffé d\'un filtre rouge, vert ou bleu, en damier\u00A0: la '
          'matrice de Bayer. Chaque photosite ne mesure donc qu\'une seule '
          'couleur. Le vert compte double, comme pour l\'œil, plus sensible '
          'au vert.',
    };

/// « 16 384 », « 256 ».
String _milliers(int n) {
  if (n < 1000) return '$n';
  final String s = '$n';
  return '${s.substring(0, s.length - 3)}\u202F${s.substring(s.length - 3)}';
}

/// « 14 bits : 16 384 niveaux ».
String libelleNiveaux(int bits) =>
    '$bits\u00A0bits\u00A0: ${_milliers(niveaux(bits))} niveaux';

/// Part des photosites saturés : « Aucun photosite saturé », « Moins de
/// 1 % des photosites saturés », « 12 % des photosites saturés ».
String libelleSaturation(double part) {
  if (part <= 0) return 'Aucun photosite saturé';
  final int p = (part * 100).round();
  if (p < 1) return 'Moins de 1\u00A0% des photosites saturés';
  return '$p\u00A0% des photosites saturés';
}

const String legendeNiveaux = 'Les ombres (le 1/64 le plus sombre de la '
    'plage) éclaircies pour l\'écran\u00A0: avec peu de niveaux, le '
    'dégradé se casse en marches.';

const String repartitionBayer = '50\u00A0% vert · 25\u00A0% rouge · 25\u00A0% bleu';

const String aideZoom = 'Pincez la photo pour voir les pixels.';
