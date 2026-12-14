// Textes de l'outil capteurs et focales, en français (fonctions pures, sans
// import Flutter, testées). Virgule décimale ; espace insécable entre le
// nombre et l'unité ; ouvertures notées « f/5.6 » comme sur les objectifs.
import 'package:spiphoto_app/service/outils/capteurs.dart';
import 'package:spiphoto_app/service/outils/objectifs.dart';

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

/// Sous le schéma de l'angle : « 50 mm · 26,4° en largeur ».
String legendeAngle(double focale, Capteur c) => '${libelleFocaleMm(focale)} · '
    '${libelleAngle(angleDeChamp(focale, c).horizontal)} en largeur';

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

/// Nombre d'ouverture calculé (valeur affichée × coefficient), noté comme
/// sur un objectif : une décimale sous f/10 (« f/4.2 », « f/5.6 »), entier
/// au-delà (« f/119 »). Pas d'arrondi au tiers d'IL : on montre le calcul.
String libelleOuvertureCalculee(double n) {
  if (n >= 10) return 'f/${n.round()}';
  final String s = n.toStringAsFixed(1);
  return 'f/${s.endsWith('.0') ? s.substring(0, s.length - 2) : s}';
}

/// « f/2.8 sur Micro 4/3 floute l'arrière-plan comme f/5.6 en plein format,
/// à cadrage égal. » ; null en plein format. [ouverture] est la valeur
/// affichée (2.8, pas 2,83).
String? phraseOuvertureEquivalente(double ouverture, Capteur c) {
  if (c == Capteur.pleinFormat) return null;
  return '${libelleOuvertureCalculee(ouverture)} ${surCapteur(c)} floute '
      'l\'arrière-plan comme '
      '${libelleOuvertureCalculee(ouvertureEquivalente(ouverture, c))} '
      'en plein format, à cadrage égal.';
}

/// Bouton vers l'outil profondeur de champ ; précise le format retenu
/// quand ce n'est pas celui choisi ici.
String libelleLienProfondeur(Capteur c) => switch (c) {
      Capteur.apsCCanon =>
        'Voir la profondeur de champ (en APS-C, format le plus proche)',
      Capteur.unPouce =>
        'Voir la profondeur de champ (en Micro 4/3, format le plus proche)',
      _ => 'Voir la profondeur de champ',
    };

/// Sous le cadrage : ce que montre la photo, et si le champ la dépasse.
String legendeCadrage({required bool depasse}) =>
    'La photo entière est le champ d\'un 24\u00A0mm en plein format\u00A0; '
    'avec le même objectif, plus le capteur est petit, plus il recadre.'
    '${depasse ? ' À cette focale, le champ choisi dépasse la photo.' : ''}';

/// Nature d'un objectif du téléphone : avant, principal, sinon d'après sa
/// focale équivalente.
String natureObjectif(ObjectifTelephone o) {
  if (o.sens == SensObjectif.avant) return 'Caméra avant';
  if (o.principal) return 'Principal';
  final double eq = o.focaleEquivalente;
  if (eq < 20) return 'Ultra grand-angle';
  if (eq < 35) return 'Grand-angle';
  if (eq < 60) return 'Standard';
  return 'Téléobjectif';
}

/// « 6,9 mm réels · capteur 9,8 × 7,4 mm · ×3,5 ».
String detailObjectif(ObjectifTelephone o) =>
    '${_nombre(o.focale, 2)}\u00A0mm réels · capteur '
    '${_nombre(o.largeur, 1)}\u00A0×\u00A0${_nombre(o.hauteur, 1)}\u00A0mm'
    ' · ×${_nombre(o.coefficient, 1)}';

/// « ≈ 24 mm éq. ».
String equivalentObjectif(ObjectifTelephone o) =>
    '≈\u00A0${o.focaleEquivalente.round()}\u00A0mm éq.';

/// [v] avec au plus [decimales] décimales, virgule décimale, sans zéros
/// inutiles.
String _nombre(double v, int decimales) {
  String s = v.toStringAsFixed(decimales);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return s.replaceFirst('.', ',');
}
