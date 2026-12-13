// Textes de l'outil heure dorée et heure bleue : fonctions pures, testées
// (test/textes_soleil_test.dart). Espaces insécables en \u00A0.

import 'package:spiphoto_app/service/outils/lieux.dart';
import 'package:spiphoto_app/service/outils/lieux_service.dart';
import 'package:spiphoto_app/service/outils/soleil.dart';

const List<String> _jours = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

const List<String> _mois = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

/// Seize points cardinaux, du nord vers l'est.
const List<String> _points = [
  'N',
  'NNE',
  'NE',
  'ENE',
  'E',
  'ESE',
  'SE',
  'SSE',
  'S',
  'SSO',
  'SO',
  'OSO',
  'O',
  'ONO',
  'NO',
  'NNO',
];

/// « 7 h 05 », « 21 h 58 » (minutes arrondies).
String libelleHeure(DateTime d) {
  final DateTime arrondi = d.add(const Duration(seconds: 30));
  return '${arrondi.hour}\u00A0h\u00A0'
      '${arrondi.minute.toString().padLeft(2, '0')}';
}

/// « 7 h 09 – 7 h 23 ».
String libelleCreneau(Creneau c) =>
    '${libelleHeure(c.debut)} – ${libelleHeure(c.fin)}';

/// « 38 min », « 1 h 12 », « 2 h », « moins d'1 min ».
String libelleDuree(Duration d) {
  final int minutes = (d.inSeconds / 60).round();
  if (minutes < 1) return 'moins d\'1\u00A0min';
  if (minutes < 60) return '$minutes\u00A0min';
  final int h = minutes ~/ 60;
  final int m = minutes % 60;
  return m == 0
      ? '$h\u00A0h'
      : '$h\u00A0h\u00A0${m.toString().padLeft(2, '0')}';
}

/// Point cardinal (16 directions) d'un azimut en degrés depuis le nord.
String pointCardinal(double azimut) =>
    _points[((azimut % 360) / 22.5).round() % 16];

/// « 127° SE ».
String libelleCap(double azimut) =>
    '${(azimut % 360).round() % 360}°\u00A0${pointCardinal(azimut)}';

/// « samedi 13 décembre », avec l'année si elle diffère de celle de
/// [maintenant] ; « aujourd'hui », « demain », « hier » en tête au besoin.
String libelleDate(DateTime date, DateTime maintenant) {
  final String jour = date.day == 1 ? '1er' : '${date.day}';
  String texte = '${_jours[date.weekday - 1]} $jour ${_mois[date.month - 1]}';
  if (date.year != maintenant.year) texte += ' ${date.year}';
  final int ecart = DateTime.utc(date.year, date.month, date.day)
      .difference(
          DateTime.utc(maintenant.year, maintenant.month, maintenant.day))
      .inDays;
  return switch (ecart) {
    0 => 'Aujourd\'hui, $texte',
    1 => 'Demain, $texte',
    -1 => 'Hier, $texte',
    _ => texte[0].toUpperCase() + texte.substring(1),
  };
}

/// Nom affiché d'un lieu.
String libelleLieu(Lieu lieu) =>
    lieu.estPosition ? 'Position du téléphone' : lieu.nom;

/// « 76440 · Seine-Maritime » ; coordonnées pour la position du téléphone.
String detailLieu(Lieu lieu) {
  if (lieu.estPosition) return libelleCoordonnees(lieu);
  return [lieu.codePostal, lieu.departement]
      .whereType<String>()
      .where((t) => t.isNotEmpty)
      .join(' · ');
}

/// « 49,61° N · 1,55° E ».
String libelleCoordonnees(Lieu lieu) {
  String angle(double v, String positif, String negatif) =>
      '${v.abs().toStringAsFixed(2).replaceFirst('.', ',')}°\u00A0'
      '${v >= 0 ? positif : negatif}';
  return '${angle(lieu.latitude, 'N', 'S')} · '
      '${angle(lieu.longitude, 'E', 'O')}';
}

/// Vrai quand le lieu n'est pas à l'heure du téléphone le [jour] (commune
/// d'outre-mer cherchée depuis la métropole, téléphone réglé à l'étranger).
bool fuseauDouteux(Lieu lieu, DateTime jour, Duration decalageTelephone) {
  final Duration? decalage = lieu.decalageHoraire(jour);
  return decalage != null && decalage != decalageTelephone;
}

const String avertissementFuseau =
    'Heures données à l\'heure du téléphone, qui n\'est sans doute pas '
    'celle de ce lieu.';

/// Message quand un instant manque (régions polaires) : le soleil ne se
/// lève pas ou ne se couche pas de la journée.
String soleilSansLeverNiCoucher(CreneauxLumiere c) =>
    c.hauteurMidi < hauteurLever
        ? 'Le soleil ne se lève pas ce jour-là.'
        : 'Le soleil ne se couche pas ce jour-là.';

/// Message d'une demande de position qui n'a pas abouti.
String? messagePosition(EtatPosition etat) => switch (etat) {
      EtatPosition.obtenue => null,
      EtatPosition.refusee =>
        'Sans l\'accès à la position, choisissez une commune ou un lieu '
            'enregistré.',
      EtatPosition.refuseeDefinitivement =>
        'L\'accès à la position est refusé pour SPIPHOTO. Vous pouvez '
            'l\'autoriser dans les réglages, ou choisir une commune.',
      EtatPosition.desactivee => 'La localisation du téléphone est désactivée.',
      EtatPosition.indisponible =>
        'Position introuvable pour le moment. Réessayez, ou choisissez une '
            'commune.',
    };

/// Message d'une recherche de commune qui n'a pas abouti.
String? messageRecherche(EtatRecherche etat) => switch (etat) {
      EtatRecherche.trouve => null,
      EtatRecherche.horsLigne =>
        'Pas de connexion\u00A0: la recherche d\'une commune a besoin du '
            'réseau. Les lieux enregistrés restent disponibles.',
      EtatRecherche.erreur =>
        'La recherche n\'a pas abouti. Réessayez dans un instant.',
    };

/// Aide sur l'heure dorée et l'heure bleue.
const String aideLumieres =
    'Heure dorée\u00A0: soleil bas, de 6° au-dessus de l\'horizon à 4° '
    'au-dessous, lumière chaude et rasante. Heure bleue\u00A0: soleil de '
    '4° à 6° sous l\'horizon, ciel bleu profond et lumières de la ville.';

/// Consigne de la boussole en direct d'après l'angle [relatif] (degrés, de
/// −180 à +180, positif à droite) du lever ([lever] vrai) ou du coucher.
String guideBoussole(double relatif, {required bool lever}) {
  final int angle = relatif.abs().round();
  if (angle <= 5) {
    return lever
        ? 'Vous faites face au lever du soleil.'
        : 'Vous faites face au coucher du soleil.';
  }
  return 'Tournez-vous de $angle° vers la '
      '${relatif > 0 ? 'droite' : 'gauche'}.';
}

/// « Téléphone orienté à 212° SO ».
String libelleCapTelephone(double cap) =>
    'Téléphone orienté à ${libelleCap(cap)}';

const String messageEtalonnage =
    'Calibrez la boussole\u00A0: faites un mouvement en 8 avec le '
    'téléphone.';

const String aideBoussole =
    'Tenez le téléphone à plat, haut de l\'écran vers l\'horizon, ou debout, '
    'objectif vers l\'horizon. Éloignez-le des objets métalliques et des '
    'aimants.';
