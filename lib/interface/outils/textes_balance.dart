// Textes de l'outil balance des blancs, en français (fonctions pures, sans
// import Flutter, testées). Espace fine insécable pour les milliers
// (« 5 500 K »), espace insécable avant l'unité.
import 'package:spiphoto_app/service/outils/balance_blancs.dart';

String nomLumiere(Lumiere l) => switch (l) {
      Lumiere.bougie => 'Bougie',
      Lumiere.ampoule => 'Ampoule',
      Lumiere.neon => 'Néon',
      Lumiere.soleil => 'Soleil',
      Lumiere.flash => 'Flash',
      Lumiere.nuageux => 'Nuageux',
      Lumiere.ombre => 'Ombre',
    };

/// « 5 500 K », « 10 000 K ».
String libelleKelvin(double kelvin) {
  final int k = kelvin.round();
  final String s = k >= 1000
      ? '${k ~/ 1000}\u202F${(k % 1000).toString().padLeft(3, '0')}'
      : '$k';
  return '$s\u00A0K';
}

/// Où l'on est : « en plein soleil (5 500 K) », « sous une lumière à
/// 4 300 K ».
String _sousLumiere(double kelvin) {
  final Lumiere? l = lumiereDe(kelvin);
  final String k = libelleKelvin(kelvin);
  return switch (l) {
    Lumiere.bougie => 'à la bougie ($k)',
    Lumiere.ampoule => 'sous une ampoule ($k)',
    Lumiere.neon => 'sous un néon ($k)',
    Lumiere.soleil || Lumiere.flash => 'en plein soleil ($k)',
    Lumiere.nuageux => 'par temps nuageux ($k)',
    Lumiere.ombre => 'à l\'ombre ($k)',
    null => 'sous une lumière à $k',
  };
}

/// « Réglage ampoule (3 200 K) », « Réglage à 4 300 K ».
String _reglage(double kelvin) {
  final Lumiere? l = lumiereDe(kelvin);
  final String k = libelleKelvin(kelvin);
  return l == null
      ? 'Réglage à $k'
      : 'Réglage ${nomLumiere(l).toLowerCase()} ($k)';
}

/// Message principal : « Réglage ampoule (3 200 K) en plein soleil
/// (5 500 K) : la photo bleuit. »
String messageBalance(double sceneK, double reglageK) =>
    switch (dominante(sceneK, reglageK)) {
      Dominante.neutre =>
        'Réglage accordé à la lumière\u00A0: les blancs restent blancs.',
      Dominante.bleue =>
        '${_reglage(reglageK)} ${_sousLumiere(sceneK)}\u00A0: la photo bleuit.',
      Dominante.orange => '${_reglage(reglageK)} ${_sousLumiere(sceneK)}'
          '\u00A0: la photo vire à l\'orange.',
    };

/// Pourquoi : l'appareil compense la lumière qu'il croit avoir.
String? explicationBalance(double sceneK, double reglageK) =>
    switch (dominante(sceneK, reglageK)) {
      Dominante.neutre => null,
      Dominante.bleue => 'L\'appareil croit la lumière plus chaude qu\'elle '
          'n\'est et ajoute du bleu pour la compenser.',
      Dominante.orange => 'L\'appareil croit la lumière plus froide qu\'elle '
          'n\'est et ajoute de l\'orange pour la compenser.',
    };

/// Teinte restante (néon) : null si elle ne se voit pas.
String? messageTeinte(double teinteScene, double teinteReglage) {
  final double e = teinteScene - teinteReglage;
  if (e.abs() < 0.2) return null;
  return e > 0
      ? 'Dominante verte\u00A0: poussez la teinte vers le magenta.'
      : 'Dominante magenta\u00A0: poussez la teinte vers le vert.';
}

/// Teinte du réglage, de -1 à +1, en crans de 0 à 10 : « Neutre »,
/// « Magenta 5 » (le réglage retire du vert), « Vert 3 ».
String libelleTeinte(double teinte) {
  final int n = (teinte.abs() * 10).round();
  if (n == 0) return 'Neutre';
  return teinte > 0 ? 'Magenta $n' : 'Vert $n';
}

// ── Mode Défi ───────────────────────────────────────────────────────────

/// « Manche 2 sur 5 ».
String libelleManche(int numero) => 'Manche $numero sur $manchesDefi';

/// « 12 mireds », « 1 mired ».
String libelleMireds(double m) {
  final int n = m.round();
  return '$n\u00A0mired${n > 1 ? 's' : ''}';
}

/// Résultat d'une manche : « Lumière cachée 4 200 K, votre réglage
/// 4 600 K : 400 K d'écart (21 mireds). »
String resultatManche(double sceneK, double reglageK) {
  final double ecartK = (reglageK - sceneK).abs();
  final String debut = 'Lumière cachée ${libelleKelvin(sceneK)}, votre '
      'réglage ${libelleKelvin(reglageK)}';
  if (ecartK == 0) return '$debut\u00A0: dans le mille\u00A0!';
  return '$debut\u00A0: ${libelleKelvin(ecartK)} d\'écart '
      '(${libelleMireds(ecartManche(sceneK, reglageK))}).';
}

String nomNiveau(NiveauDefi n) => switch (n) {
      NiveauDefi.excellent => 'Œil de lynx\u00A0!',
      NiveauDefi.tresBien => 'Très bien',
      NiveauDefi.bien => 'Bien',
      NiveauDefi.aTravailler => 'À travailler',
    };

/// « Écart moyen : 14 mireds ».
String libelleScore(double score) => 'Écart moyen\u00A0: ${libelleMireds(score)}';

/// Pourquoi le score est en mireds.
const String explicationMireds = 'Le mired (un million divisé par les '
    'kelvins) mesure l\'écart comme l\'œil le voit\u00A0: 300\u00A0K '
    'd\'écart se voient bien plus vers 3\u202F000\u00A0K que vers '
    '7\u202F000\u00A0K.';

// ── Mode Pipette ────────────────────────────────────────────────────────

const String aidePipette = 'Touchez une zone qui devrait être blanche ou '
    'grise\u00A0: nuage, mur, pierre, pelage clair…';

/// Après une mesure : « Lumière estimée : environ 6 600 K, si l'appareil
/// était réglé sur soleil. »
String messagePipette(double kelvin) =>
    'Lumière estimée\u00A0: environ ${libelleKelvin(kelvin)}, si '
    'l\'appareil était réglé sur soleil (${libelleKelvin(reglageReferenceK)}).';

const String pipetteNeutralisee =
    'La zone touchée est devenue neutre, et toute la photo avec elle.';

const String pipetteTropColoree = 'Cette zone est trop colorée pour être un '
    'gris\u00A0: la correction fausse les couleurs. Essayez un blanc ou un '
    'gris.';

const String pipetteBrulee = 'Zone brûlée (blanc pur)\u00A0: sa couleur '
    'n\'est plus fiable. Essayez un gris ou un blanc moins lumineux.';

const String pipetteTropSombre =
    'Zone trop sombre pour mesurer sa couleur\u00A0: essayez plus clair.';

const String explicationPipette = 'C\'est le principe de la balance des '
    'blancs personnalisée\u00A0: on photographie une charte grise sous la '
    'lumière de la scène, et l\'appareil calcule la correction qui la rend '
    'neutre. Attention aux blancs crème ou aux pelages\u00A0: ils ne sont pas '
    'tout à fait neutres, et la correction refroidit alors toute la photo.';
