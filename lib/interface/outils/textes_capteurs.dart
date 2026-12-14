// Textes de l'outil capteurs et focales, en français (fonctions pures, sans
// import Flutter, testées). Virgule décimale ; espace insécable entre le
// nombre et l'unité ; ouvertures notées « f/5.6 » comme sur les objectifs.
import 'dart:math';

import 'package:spiphoto_app/service/outils/capteurs.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';

String libelleCapteur(Capteur c) => switch (c) {
      Capteur.pleinFormat => 'Plein format',
      Capteur.apsC => 'APS-C',
      Capteur.apsCCanon => 'APS-C Canon',
      Capteur.microQuatreTiers => 'Micro 4/3',
      Capteur.unPouce => '1 pouce',
      Capteur.smartphone => 'Smartphone',
    };

/// « sur APS-C », « en plein format », « sur un téléphone »…
String surCapteur(Capteur c) => switch (c) {
      Capteur.pleinFormat => 'en plein format',
      Capteur.unPouce => 'sur un capteur 1 pouce',
      Capteur.smartphone => 'sur un téléphone',
      _ => 'sur ${libelleCapteur(c)}',
    };

/// « 23,5 × 15,6 mm · ×1,5 ».
String detailCapteur(Capteur c) =>
    '${_nombre(c.largeur, 1)}\u00A0×\u00A0${_nombre(c.hauteur, 1)}\u00A0mm'
    ' · ×${_nombre(c.coefficient, 1)}';

/// Focale : « 50 mm », « 2,5 mm » ; au-delà de 10 mm, arrondie au mm.
String libelleFocaleMm(double mm) => '${_nombre(mm, mm < 10 ? 1 : 0)}\u00A0mm';

/// Focale équivalente : « ≈ 75 mm éq. » ; null en plein format, où elle ne
/// dit rien de plus.
String? libelleEquivalente(double focale, Capteur c) => c == Capteur.pleinFormat
    ? null
    : '≈\u00A0${focaleEquivalente(focale, c).round()}\u00A0mm éq.';

/// Angle : « 46,8° », « 114° » au-delà de 100°.
String libelleAngle(double degres) =>
    '${_nombre(degres, degres < 100 ? 1 : 0)}°';

/// « Un 50 mm sur APS-C cadre comme un 75 mm en plein format. »
String phraseEquivalence(double focale, Capteur c) {
  final String f = libelleFocaleMm(focale);
  if (c == Capteur.pleinFormat) {
    return 'Le plein format (24\u00A0×\u00A036) sert de référence\u00A0: '
        'un $f y cadre comme un $f.';
  }
  final String eq = libelleFocaleMm(focaleEquivalente(focale, c));
  return 'Un $f ${surCapteur(c)} cadre comme un $eq en plein format.';
}

// Ouvertures nominales au tiers d'IL, prolongées au-delà de f/22 pour les
// équivalences des petits capteurs (f/2.8 × 5,4 ≈ f/16, f/22 × 5,4 ≈ f/114).
final List<double> _ouverturesEtendues = [
  ...ouvertures,
  25, 29, 32, 36, 40, 45, 51, 57, 64, 72, 80, 90, 101, 114, 128, //
];

/// Nombre d'ouverture [n] (exact ou non) arrondi à la valeur nominale la
/// plus proche au tiers d'IL : 5,66 → « f/5.6 », 9,7 → « f/10 ».
String libelleOuvertureProche(double n) {
  // f/1.4 vaut √2 (index 0) ; un tiers d'IL multiplie par 2^(1/6).
  final int i =
      (6 * log(n) / ln2 - 3).round().clamp(0, _ouverturesEtendues.length - 1);
  final double v = _ouverturesEtendues[i];
  return 'f/${v == v.truncateToDouble() ? v.toInt() : v}';
}

/// « f/2.8 sur Micro 4/3 floute l'arrière-plan comme f/5.6 en plein format,
/// à cadrage égal. » ; null en plein format.
String? phraseOuvertureEquivalente(double ouverture, Capteur c) {
  if (c == Capteur.pleinFormat) return null;
  return '${libelleOuvertureProche(ouverture)} ${surCapteur(c)} floute '
      'l\'arrière-plan comme '
      '${libelleOuvertureProche(ouvertureEquivalente(ouverture, c))} '
      'en plein format, à cadrage égal.';
}

/// [v] avec au plus [decimales] décimales, virgule décimale, sans zéros
/// inutiles.
String _nombre(double v, int decimales) {
  String s = v.toStringAsFixed(decimales);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return s.replaceFirst('.', ',');
}
