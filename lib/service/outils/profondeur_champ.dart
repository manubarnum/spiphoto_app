// Profondeur de champ : logique pure (aucun import Flutter), comme
// exposition.dart.
//
// Formules classiques (optique mince), en millimètres :
//   hyperfocale H = f² / (N·c) + f
//   limite proche = s·(H − f) / (H + s − 2f)
//   limite lointaine = s·(H − f) / (H − s), infinie dès que s ≥ H
// avec f la focale réelle, N le nombre d'ouverture exact, c le cercle de
// confusion et s la distance de mise au point.
//
// Le cercle de confusion vaut 0,030 mm en plein format et se divise par le
// facteur de recadrage du capteur (focale équivalente / focale réelle) :
// 0,020 mm en APS-C, 0,015 mm en Micro 4/3, quelques millièmes de mm sur
// un téléphone.

import 'dart:math';

import 'package:spiphoto_app/service/outils/exposition.dart';

/// Cercle de confusion du plein format (24 × 36), en mm.
const double cerclePleinFormat = 0.030;

/// Une focale : réelle et équivalente en plein format, en mm.
class Focale {
  final double mm;
  final double equivalent;

  const Focale(this.mm, this.equivalent);

  /// Cercle de confusion du capteur qui porte cette focale, en mm.
  double get cercle => cerclePleinFormat * mm / equivalent;

  @override
  bool operator ==(Object other) =>
      other is Focale && other.mm == mm && other.equivalent == equivalent;

  @override
  int get hashCode => Object.hash(mm, equivalent);

  @override
  String toString() => 'Focale($mm mm ≈ $equivalent mm)';
}

/// Focales courantes des objectifs d'appareils photo, en mm.
const List<double> _focalesObjectifs = [
  14, 16, 18, 20, 24, 28, 35, 40, 50, 55, 70, 85, 100, 105, 135, 150, //
  200, 300, 400, 500, 600,
];

List<Focale> _focalesBoitier(double facteur) =>
    [for (final f in _focalesObjectifs) Focale(f, f * facteur)];

/// Formats de capteur proposés.
enum FormatCapteur {
  pleinFormat,
  apsC,
  microQuatreTiers,
  smartphone;

  /// Format par défaut : le plus courant chez les amateurs.
  static const FormatCapteur parDefaut = FormatCapteur.apsC;

  /// Focales proposées pour ce format. Téléphone : focales réelles des
  /// modules ultra grand-angle, principal et téléobjectif (leur capteur
  /// diffère, d'où un équivalent propre à chacun).
  List<Focale> get focales => switch (this) {
        FormatCapteur.pleinFormat => _focalesBoitier(1),
        FormatCapteur.apsC => _focalesBoitier(1.5),
        FormatCapteur.microQuatreTiers => _focalesBoitier(2),
        FormatCapteur.smartphone => const [
            Focale(2.5, 14),
            Focale(6, 26),
            Focale(9, 70),
          ],
      };

  /// Focale de départ : 50 mm, ou le module principal d'un téléphone.
  int get focaleDeDepart => switch (this) {
        FormatCapteur.smartphone => 1,
        _ => _focalesObjectifs.indexOf(50),
      };

  /// Index, dans ce format, de la focale qui cadre le plus comme [f]
  /// (focale équivalente la plus proche, en rapport) : à cadrage égal, on
  /// compare la profondeur de champ des capteurs.
  int focaleEquivalenteA(Focale f) {
    final List<Focale> liste = focales;
    int meilleur = 0;
    double ecart = double.infinity;
    for (int i = 0; i < liste.length; i++) {
      final double e = (log(liste[i].equivalent / f.equivalent)).abs();
      if (e < ecart) {
        ecart = e;
        meilleur = i;
      }
    }
    return meilleur;
  }
}

/// Nombre d'ouverture exact de l'index [i] de la table [ouvertures] :
/// √2 par IL, f/1.4 valant √2. Les valeurs affichées (f/5.6, f/11…) sont
/// arrondies ; le calcul utilise les valeurs exactes (5,66, 11,3…).
double nombreOuvertureExact(int i) => pow(2, (i + 3) / 6).toDouble();

/// Distance minimale de mise au point retenue pour [f], en m : environ
/// 8 fois la focale réelle (ordre de grandeur des objectifs courants),
/// jamais moins de 25 cm. Évite les distances absurdes au téléobjectif.
double distanceMinimale(Focale f) => max(0.25, 8 * f.mm / 1000);

/// Distance maximale proposée, en m.
const double distanceMaximale = 100;

/// Crans de distance des boutons − / +, en m.
const List<double> distancesCrans = [
  0.25, 0.3, 0.35, 0.4, 0.5, 0.6, 0.7, 0.8, 1, 1.2, 1.5, 2, 2.5, 3, 4, 5, //
  7, 10, 15, 20, 30, 50, 100,
];

/// Cran suivant (plus loin) après [distance], ou null au bout.
double? cranSuivant(double distance) {
  for (final d in distancesCrans) {
    if (d > distance * 1.0001) return d;
  }
  return null;
}

/// Cran précédent (plus près) avant [distance], sans descendre sous
/// [minimum], ou null au bout.
double? cranPrecedent(double distance, {double minimum = 0}) {
  for (final d in distancesCrans.reversed) {
    if (d < distance * 0.9999) return d >= minimum ? d : null;
  }
  return null;
}

/// Résultat du calcul, en mètres ; [lointain] peut être infini.
class ZoneNette {
  final double proche;
  final double lointain;
  final double hyperfocale;
  final double miseAuPoint;

  const ZoneNette({
    required this.proche,
    required this.lointain,
    required this.hyperfocale,
    required this.miseAuPoint,
  });

  bool get jusquALInfini => lointain.isInfinite;

  /// Profondeur de champ totale (infinie si [jusquALInfini]).
  double get total => lointain - proche;

  /// Zone nette devant le plan de mise au point.
  double get avant => miseAuPoint - proche;

  /// Zone nette derrière le plan de mise au point (infinie si
  /// [jusquALInfini]).
  double get arriere => lointain - miseAuPoint;

  @override
  String toString() =>
      'ZoneNette($proche m → $lointain m, H = $hyperfocale m)';
}

/// Hyperfocale, en m : mise au point à cette distance, tout est net de la
/// moitié de cette distance à l'infini.
double hyperfocale(Focale f, int ouverture) {
  final double fmm = f.mm;
  final double n = nombreOuvertureExact(ouverture);
  return (fmm * fmm / (n * f.cercle) + fmm) / 1000;
}

/// Zone nette pour la focale [f], l'ouverture d'index [ouverture] et la
/// mise au point à [distance] m (supérieure à la focale).
ZoneNette zoneNette(Focale f, int ouverture, double distance) {
  final double fmm = f.mm;
  final double h = hyperfocale(f, ouverture) * 1000;
  final double s = distance * 1000;
  if (s <= fmm) throw ArgumentError('Distance inférieure à la focale');
  final double proche = s * (h - fmm) / (h + s - 2 * fmm);
  final double lointain =
      s >= h ? double.infinity : s * (h - fmm) / (h - s);
  return ZoneNette(
    proche: proche / 1000,
    lointain: lointain / 1000,
    hyperfocale: h / 1000,
    miseAuPoint: distance,
  );
}
