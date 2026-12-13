// Position du soleil et créneaux de lumière : logique pure (aucun import
// Flutter), comme exposition.dart.
//
// Algorithme de la NOAA (feuille de calcul « NOAA Solar Calculations »,
// d'après Jean Meeus) : déclinaison et équation du temps à partir du siècle
// julien, puis angle horaire pour une hauteur donnée. Chaque instant est
// recalculé trois fois avec la déclinaison du moment, ce qui donne une
// précision de l'ordre de la minute.
//
// Hauteurs retenues (soleil sur l'horizon, en degrés) :
//   heure dorée : de +6 à −4 ;
//   heure bleue : de −4 à −6 ;
//   lever et coucher : −0,833 (réfraction et rayon du disque).
//
// Les calculs se font en UTC ; les instants rendus sont à l'heure du
// téléphone (toLocal).

import 'dart:math';

/// Hauteur du soleil au lever et au coucher, en degrés.
const double hauteurLever = -0.833;

/// Haut de l'heure dorée, en degrés.
const double hauteurDoreeHaut = 6;

/// Limite entre heure dorée et heure bleue, en degrés.
const double hauteurDoreeBas = -4;

/// Bas de l'heure bleue, en degrés.
const double hauteurBleueBas = -6;

/// Position du soleil : hauteur sur l'horizon (sans réfraction) et azimut
/// compté depuis le nord vers l'est, en degrés.
class PositionSoleil {
  final double hauteur;
  final double azimut;

  const PositionSoleil(this.hauteur, this.azimut);
}

/// Un créneau de lumière, du [debut] à la [fin] (heure du téléphone).
class Creneau {
  final DateTime debut;
  final DateTime fin;

  const Creneau(this.debut, this.fin);

  Duration get duree => fin.difference(debut);

  @override
  String toString() => 'Creneau($debut → $fin)';
}

/// Créneaux de lumière d'une journée en un lieu. Un créneau ou un instant
/// jamais atteint ce jour-là (régions polaires) vaut null.
class CreneauxLumiere {
  final Creneau? bleueMatin;
  final Creneau? doreeMatin;
  final Creneau? doreeSoir;
  final Creneau? bleueSoir;
  final DateTime? lever;
  final DateTime? coucher;

  /// Azimut du soleil au lever et au coucher, en degrés depuis le nord.
  final double? azimutLever;
  final double? azimutCoucher;

  /// Passage du soleil au plus haut (midi solaire).
  final DateTime midiSolaire;

  /// Hauteur du soleil à midi solaire, en degrés.
  final double hauteurMidi;

  const CreneauxLumiere({
    required this.bleueMatin,
    required this.doreeMatin,
    required this.doreeSoir,
    required this.bleueSoir,
    required this.lever,
    required this.coucher,
    required this.azimutLever,
    required this.azimutCoucher,
    required this.midiSolaire,
    required this.hauteurMidi,
  });
}

double _rad(double deg) => deg * pi / 180;
double _deg(double rad) => rad * 180 / pi;

/// Déclinaison (degrés) et équation du temps (minutes) à l'instant [utc].
({double declinaison, double equationTemps}) _soleil(DateTime utc) {
  final double jourJulien = utc.millisecondsSinceEpoch / 86400000.0 + 2440587.5;
  final double t = (jourJulien - 2451545) / 36525;

  final double l0 = (280.46646 + t * (36000.76983 + t * 0.0003032)) % 360;
  final double m = 357.52911 + t * (35999.05029 - 0.0001537 * t);
  final double e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t);
  final double c = sin(_rad(m)) * (1.914602 - t * (0.004817 + 0.000014 * t)) +
      sin(_rad(2 * m)) * (0.019993 - 0.000101 * t) +
      sin(_rad(3 * m)) * 0.000289;
  final double longitudeVraie = l0 + c;
  final double omega = 125.04 - 1934.136 * t;
  final double longitudeApparente =
      longitudeVraie - 0.00569 - 0.00478 * sin(_rad(omega));
  final double obliquiteMoyenne = 23 +
      (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60;
  final double obliquite = obliquiteMoyenne + 0.00256 * cos(_rad(omega));

  final double declinaison =
      _deg(asin(sin(_rad(obliquite)) * sin(_rad(longitudeApparente))));

  final double y = pow(tan(_rad(obliquite / 2)), 2).toDouble();
  final double equationTemps = 4 *
      _deg(y * sin(2 * _rad(l0)) -
          2 * e * sin(_rad(m)) +
          4 * e * y * sin(_rad(m)) * cos(2 * _rad(l0)) -
          0.5 * y * y * sin(4 * _rad(l0)) -
          1.25 * e * e * sin(2 * _rad(m)));

  return (declinaison: declinaison, equationTemps: equationTemps);
}

/// Position du soleil à l'instant [instant] vue de ([latitude], [longitude]),
/// en degrés (longitude positive à l'est).
PositionSoleil positionSoleil(
    DateTime instant, double latitude, double longitude) {
  final DateTime utc = instant.toUtc();
  final s = _soleil(utc);
  final double minutesUtc =
      utc.hour * 60 + utc.minute + utc.second / 60 + utc.millisecond / 60000;
  final double tempsSolaire =
      (minutesUtc + s.equationTemps + 4 * longitude) % 1440;
  final double angleHoraire = tempsSolaire / 4 - 180;

  final double phi = _rad(latitude);
  final double delta = _rad(s.declinaison);
  final double h = _rad(angleHoraire);
  final double sinHauteur =
      sin(phi) * sin(delta) + cos(phi) * cos(delta) * cos(h);
  final double hauteur = _deg(asin(sinHauteur.clamp(-1.0, 1.0)));

  // Azimut depuis le nord, vers l'est.
  final double azimut =
      (_deg(atan2(sin(h), cos(h) * sin(phi) - tan(delta) * cos(phi))) + 180) %
          360;
  return PositionSoleil(hauteur, azimut);
}

/// Midi solaire (UTC) du jour [jourUtc] (minuit UTC) à la [longitude] :
/// recalculé avec l'équation du temps du moment.
DateTime _midiSolaire(DateTime jourUtc, double longitude) {
  DateTime midi = jourUtc.add(Duration(minutes: (720 - 4 * longitude).round()));
  for (int i = 0; i < 3; i++) {
    final double minutes = 720 - 4 * longitude - _soleil(midi).equationTemps;
    midi = jourUtc.add(Duration(milliseconds: (minutes * 60000).round()));
  }
  return midi;
}

/// Instant (UTC) où le soleil passe par la [hauteur] en montant
/// ([matin] vrai) ou en descendant, le jour [jourUtc] (minuit UTC) ; null
/// si cette hauteur n'est pas atteinte ce jour-là.
DateTime? _passage(
    DateTime jourUtc, double latitude, double longitude, double hauteur,
    {required bool matin}) {
  final double phi = _rad(latitude);
  DateTime instant = _midiSolaire(jourUtc, longitude);
  for (int i = 0; i < 4; i++) {
    final s = _soleil(instant);
    final double delta = _rad(s.declinaison);
    final double cosH =
        (sin(_rad(hauteur)) - sin(phi) * sin(delta)) / (cos(phi) * cos(delta));
    if (cosH.isNaN || cosH < -1 || cosH > 1) return null;
    final double angleHoraire = _deg(acos(cosH));
    // Midi solaire avec l'équation du temps de l'instant estimé.
    final double minutes = 720 -
        4 * longitude -
        s.equationTemps +
        (matin ? -1 : 1) * 4 * angleHoraire;
    instant = jourUtc.add(Duration(milliseconds: (minutes * 60000).round()));
  }
  return instant;
}

/// Azimut (degrés depuis le nord) du soleil à la [hauteur] donnée, le matin
/// ou le soir, d'après la déclinaison à l'[instant].
double _azimutA(DateTime instant, double latitude, double hauteur,
    {required bool matin}) {
  final double phi = _rad(latitude);
  final double delta = _rad(_soleil(instant).declinaison);
  final double h = _rad(hauteur);
  final double cosA =
      ((sin(delta) - sin(phi) * sin(h)) / (cos(phi) * cos(h))).clamp(-1.0, 1.0);
  final double a = _deg(acos(cosA));
  return matin ? a : 360 - a;
}

/// Créneau du soleil entre [bas] et [haut] le matin (en montant) ou le soir
/// (en descendant). Une borne non franchie est remplacée par l'instant où
/// le soleil est au plus près d'elle (midi ou minuit solaire), si le soleil
/// passe bien dans la plage ; sinon null.
Creneau? _creneau(
    DateTime jourUtc,
    DateTime midi,
    double latitude,
    double longitude,
    double bas,
    double haut,
    double hauteurMidi,
    double hauteurMinuit,
    {required bool matin}) {
  // Le soleil n'entre jamais dans la plage ce jour-là.
  if (hauteurMidi < bas || hauteurMinuit > haut) return null;

  final DateTime? passageBas =
      _passage(jourUtc, latitude, longitude, bas, matin: matin);
  final DateTime? passageHaut =
      _passage(jourUtc, latitude, longitude, haut, matin: matin);
  final DateTime minuit = midi.add(Duration(hours: matin ? -12 : 12));

  // Matin : du bas (ou minuit solaire) au haut (ou midi solaire) ;
  // soir : du haut (ou midi solaire) au bas (ou minuit solaire).
  final DateTime debut = matin ? (passageBas ?? minuit) : (passageHaut ?? midi);
  final DateTime fin = matin ? (passageHaut ?? midi) : (passageBas ?? minuit);
  if (!fin.isAfter(debut)) return null;
  return Creneau(debut.toLocal(), fin.toLocal());
}

/// Créneaux de lumière du jour [date] (seuls l'année, le mois et le jour
/// comptent) en ([latitude], [longitude]), en degrés, longitude positive à
/// l'est. Les instants rendus sont à l'heure du téléphone.
CreneauxLumiere creneaux(DateTime date, double latitude, double longitude) {
  final DateTime jourUtc = DateTime.utc(date.year, date.month, date.day);
  final DateTime midi = _midiSolaire(jourUtc, longitude);

  final double declinaison = _soleil(midi).declinaison;
  final double hauteurMidi = 90 - (latitude - declinaison).abs();
  // Au plus bas, à minuit solaire : sin h = −cos(latitude + déclinaison).
  final double hauteurMinuit = (latitude + declinaison).abs() - 90;

  Creneau? creneau(double bas, double haut, {required bool matin}) => _creneau(
      jourUtc, midi, latitude, longitude, bas, haut, hauteurMidi, hauteurMinuit,
      matin: matin);

  final DateTime? lever =
      _passage(jourUtc, latitude, longitude, hauteurLever, matin: true);
  final DateTime? coucher =
      _passage(jourUtc, latitude, longitude, hauteurLever, matin: false);

  return CreneauxLumiere(
    bleueMatin: creneau(hauteurBleueBas, hauteurDoreeBas, matin: true),
    doreeMatin: creneau(hauteurDoreeBas, hauteurDoreeHaut, matin: true),
    doreeSoir: creneau(hauteurDoreeBas, hauteurDoreeHaut, matin: false),
    bleueSoir: creneau(hauteurBleueBas, hauteurDoreeBas, matin: false),
    lever: lever?.toLocal(),
    coucher: coucher?.toLocal(),
    azimutLever: lever == null
        ? null
        : _azimutA(lever, latitude, hauteurLever, matin: true),
    azimutCoucher: coucher == null
        ? null
        : _azimutA(coucher, latitude, hauteurLever, matin: false),
    midiSolaire: midi.toLocal(),
    hauteurMidi: hauteurMidi,
  );
}
