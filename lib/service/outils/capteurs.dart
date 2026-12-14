// Capteurs et focales : logique pure (aucun import Flutter), comme
// exposition.dart et profondeur_champ.dart.
//
// Deux grandeurs par capteur :
// - ses dimensions réelles, en mm : elles servent aux angles de champ et
//   aux dessins à l'échelle ;
// - son coefficient (« crop factor ») tel que l'annoncent les fabricants
//   (×1,5, ×1,6, ×2…) : il sert aux équivalences. Calculé depuis les
//   dimensions, il différerait de quelques pour cent (×1,53 pour l'APS-C
//   Nikon) ; la valeur annoncée est celle que connaissent les photographes
//   et celle de l'outil profondeur de champ.

import 'dart:math';

import 'package:spiphoto_app/service/outils/profondeur_champ.dart';

/// Diagonale du plein format 24 × 36, en mm.
final double diagonalePleinFormat = sqrt(36 * 36 + 24 * 24);

/// Formats de capteur comparés.
enum Capteur {
  pleinFormat(36, 24, 1),
  apsC(23.5, 15.6, 1.5),
  apsCCanon(22.3, 14.9, 1.6),
  microQuatreTiers(17.3, 13, 2),
  unPouce(13.2, 8.8, 2.7),

  /// Capteur 1/2″ (6,4 × 4,8 mm), courant sur les téléphones de milieu de
  /// gamme ; les vrais modules d'un téléphone ont chacun le leur.
  smartphone(6.4, 4.8, 5.4);

  /// Largeur et hauteur, en mm.
  final double largeur;
  final double hauteur;

  /// Coefficient annoncé : focale équivalente / focale réelle.
  final double coefficient;

  const Capteur(this.largeur, this.hauteur, this.coefficient);

  /// Format par défaut : le plus courant chez les amateurs.
  static const Capteur parDefaut = Capteur.apsC;

  double get diagonale => sqrt(largeur * largeur + hauteur * hauteur);

  /// Surface, en mm².
  double get surface => largeur * hauteur;

  /// Crans de focale réelle (en mm) des boutons − / + : objectifs courants
  /// de 8 à 600 mm ; pour un téléphone, de 3 à 7 mm.
  List<double> get crans =>
      this == Capteur.smartphone ? _cransTelephone : _cransBoitier;

  double get focaleMin => crans.first;
  double get focaleMax => crans.last;

  /// Focale de départ : 50 mm, ou environ 26 mm équivalent sur téléphone
  /// (module principal).
  double get focaleDeDepart => this == Capteur.smartphone ? 5 : 50;
}

const List<double> _cransBoitier = [
  8, 10, 12, 14, 16, 18, 20, 24, 28, 35, 40, 50, 55, 70, 85, 100, 105, //
  135, 150, 200, 300, 400, 500, 600,
];

// Focales réelles plausibles pour un capteur 1/2″ (≈ 16 à 38 mm éq.) :
// les ultra grand-angles et les téléobjectifs des téléphones ont des
// capteurs plus petits, d'où des focales réelles hors de cette plage.
const List<double> _cransTelephone = [3, 3.5, 4, 4.5, 5, 5.5, 6, 6.5, 7];

/// Focale équivalente en plein format (même cadrage), en mm.
double focaleEquivalente(double focale, Capteur capteur) =>
    focale * capteur.coefficient;

/// Focale réelle qui, sur [capteur], cadre comme [equivalente] en plein
/// format.
double focalePourEquivalente(double equivalente, Capteur capteur) =>
    equivalente / capteur.coefficient;

/// Angles de champ, en degrés.
class AngleDeChamp {
  final double diagonal;
  final double horizontal;
  final double vertical;

  const AngleDeChamp(this.diagonal, this.horizontal, this.vertical);

  @override
  String toString() =>
      'AngleDeChamp(diag. $diagonal°, horiz. $horizontal°, vert. $vertical°)';
}

/// Angles de champ de [focale] (réelle, en mm) sur [capteur], mise au
/// point à l'infini, d'après les dimensions réelles du capteur.
AngleDeChamp angleDeChamp(double focale, Capteur capteur) {
  if (focale <= 0) throw ArgumentError('Focale nulle ou négative');
  double angle(double cote) => 2 * atan(cote / (2 * focale)) * 180 / pi;
  return AngleDeChamp(
    angle(capteur.diagonale),
    angle(capteur.largeur),
    angle(capteur.hauteur),
  );
}

/// Ouverture équivalente en plein format : même flou d'arrière-plan à
/// cadrage égal (nombre d'ouverture × coefficient). Ex. f/2.8 en Micro 4/3
/// floute comme f/5.6 en plein format.
double ouvertureEquivalente(double ouverture, Capteur capteur) =>
    ouverture * capteur.coefficient;

/// Champ de [capteur] derrière une focale réelle [focale], en part de celui
/// du plein format derrière [focaleReference] : (largeur, hauteur). Au-delà
/// de 1, le champ est plus large que la référence.
(double, double) champRelatif(
  double focale,
  Capteur capteur, {
  required double focaleReference,
}) {
  final double k = focaleReference / focale;
  return (
    capteur.largeur / Capteur.pleinFormat.largeur * k,
    capteur.hauteur / Capteur.pleinFormat.hauteur * k,
  );
}

/// Cran suivant (plus long) après [focale], ou null au bout.
double? focaleSuivante(double focale, Capteur capteur) {
  for (final c in capteur.crans) {
    if (c > focale * 1.0001) return c;
  }
  return null;
}

/// Cran précédent (plus court) avant [focale], ou null au bout.
double? focalePrecedente(double focale, Capteur capteur) {
  for (final c in capteur.crans.reversed) {
    if (c < focale * 0.9999) return c;
  }
  return null;
}

/// Cran le plus proche de [focale] (en rapport) : sert à caler le curseur.
double cranLePlusProche(double focale, Capteur capteur) {
  double meilleur = capteur.crans.first;
  double ecart = double.infinity;
  for (final c in capteur.crans) {
    final double e = log(c / focale).abs();
    if (e < ecart) {
      ecart = e;
      meilleur = c;
    }
  }
  return meilleur;
}

/// Format de l'outil profondeur de champ le plus proche de [capteur] :
/// l'APS-C Canon y devient APS-C, le 1 pouce Micro 4/3.
FormatCapteur formatProfondeur(Capteur capteur) => switch (capteur) {
      Capteur.pleinFormat => FormatCapteur.pleinFormat,
      Capteur.apsC || Capteur.apsCCanon => FormatCapteur.apsC,
      Capteur.microQuatreTiers ||
      Capteur.unPouce =>
        FormatCapteur.microQuatreTiers,
      Capteur.smartphone => FormatCapteur.smartphone,
    };

/// Index, dans les focales de [formatProfondeur], de celle qui cadre le
/// plus comme [focale] sur [capteur].
int focaleProfondeur(double focale, Capteur capteur) =>
    formatProfondeur(capteur)
        .focaleEquivalenteA(Focale(focale, focaleEquivalente(focale, capteur)));
