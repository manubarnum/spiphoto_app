// Prise de vue : logique pure (aucun import Flutter) des simulations
// appliquées à une photo prise en automatique par le téléphone.
//
// La photo porte ses réglages réels (EXIF : ouverture, durée de pose, ISO),
// qui servent de référence. Les réglages choisis par le membre sont des
// index des tables d'exposition.dart ; leur écart avec la référence est
// simulé sur l'image :
//   - exposition : luminosité × 2^écart ;
//   - pose plus longue : rafale d'images du viseur moyennées (filé) ;
//   - pose plus courte : impossible à simuler (le flou est déjà dans la
//     photo), signalé ;
//   - ouverture : flou de l'arrière-plan détouré, d'autant plus fort que le
//     diaphragme est ouvert ;
//   - ISO plus haut : grain ajouté.
// Les réglages réels sont placés sur l'index le plus proche de chaque table,
// et les écarts se calculent par différence d'index, comme dans le
// calculateur : les arrondis (jusqu'à 1/6 d'IL par réglage) ne créent pas
// d'écart au départ. Seule la part hors des tables (un téléphone pose à
// 1/8000 s ou à ISO 50) s'ajoute en valeur exacte.

import 'dart:math';

import 'package:spiphoto_app/service/outils/exposition.dart';
import 'package:spiphoto_app/service/outils/profondeur_champ.dart'
    show nombreOuvertureExact;

double _log2(num x) => log(x) / ln2;

/// Durée de pose exacte de l'index [i] de la table des vitesses (1/4000 s
/// à l'index 0, un tiers d'IL par cran).
double dureeExacte(int i) => pow(2, i / 3) / 4000;

/// Sensibilité exacte de l'index [i] (ISO 100 à l'index 0).
double isoExact(int i) => 100 * pow(2, i / 3).toDouble();

/// Réglages réels d'une photo, lus dans ses données EXIF.
class ReglagesPhoto {
  /// Nombre d'ouverture (FNumber), ex. 1.8.
  final double ouverture;

  /// Durée de pose en secondes (ExposureTime), ex. 0.008.
  final double duree;

  /// Sensibilité (ISOSpeedRatings), ex. 125.
  final double iso;

  const ReglagesPhoto({
    required this.ouverture,
    required this.duree,
    required this.iso,
  });

  /// Réglages à partir des valeurs EXIF ; null si l'une manque ou n'a pas
  /// de sens (nulle, négative).
  static ReglagesPhoto? depuisValeurs({
    double? ouverture,
    double? duree,
    num? iso,
  }) {
    if (ouverture == null || duree == null || iso == null) return null;
    if (!(ouverture > 0 && duree > 0 && iso > 0)) return null;
    return ReglagesPhoto(
        ouverture: ouverture, duree: duree, iso: iso.toDouble());
  }

  // Position de la valeur réelle dans la table de [r], en tiers d'IL, non
  // arrondie et non bornée (négative sous la première valeur).
  double _indexReel(Reglage r) => switch (r) {
        Reglage.ouverture => 6 * _log2(ouverture) - 3,
        Reglage.vitesse => 3 * _log2(duree * 4000),
        Reglage.iso => 3 * _log2(iso / 100),
      };

  double _indexBorne(Reglage r) =>
      _indexReel(r).clamp(0, r.nombreDeCrans - 1).toDouble();

  /// Réglages des tables les plus proches, bornés aux tables : point de
  /// départ du membre.
  Exposition versExposition() => Exposition(
        ouverture: _indexBorne(Reglage.ouverture).round(),
        vitesse: _indexBorne(Reglage.vitesse).round(),
        iso: _indexBorne(Reglage.iso).round(),
      );

  /// Lumière perdue ou gagnée en bornant la photo aux tables, en tiers
  /// d'IL : 0 quand ses réglages sont dans les tables.
  double get _horsTables => Reglage.values
      .fold(0, (s, r) => s + r.sens * (_indexBorne(r) - _indexReel(r)));

  /// Écart d'exposition de [choisie] avec la photo, en tiers d'IL :
  /// positif = image plus claire. Nul pour [versExposition].
  int ecartEnTiers(Exposition choisie) =>
      choisie.ecartEnTiers(versExposition()) + _horsTables.round();

  @override
  String toString() => 'ReglagesPhoto(f/$ouverture, ${duree}s, ISO $iso)';
}

/// Réglages de départ venus d'un autre outil : [ouverture] et [vitesse]
/// (index des tables) remplacent ceux de la photo quand ils sont donnés,
/// et l'ISO compense, comme un ISO auto, pour garder l'exposition de la
/// photo décalée de [ecartEnTiers] (écart du mode Libre du calculateur).
/// L'ISO est borné à sa table : l'écart obtenu peut alors différer.
Exposition departSouhaite(
  ReglagesPhoto reel, {
  int? ouverture,
  int? vitesse,
  int ecartEnTiers = 0,
}) {
  Exposition e = reel.versExposition();
  if (ouverture == null && vitesse == null && ecartEnTiers == 0) return e;
  if (ouverture != null) e = e.avec(Reglage.ouverture, ouverture);
  if (vitesse != null) e = e.avec(Reglage.vitesse, vitesse);
  // Chaque cran d'ISO ajoute un tiers d'IL.
  final int iso = e.iso + ecartEnTiers - reel.ecartEnTiers(e);
  return e.avec(Reglage.iso, iso.clamp(0, sensibilites.length - 1));
}

// ── Paramètres des effets ───────────────────────────────────────────────────

/// Durée d'une image du flux du viseur (30 images par seconde).
const double dureeImageFlux = 1 / 30;

/// Nombre maximal d'images moyennées : au-delà, mémoire et temps de calcul
/// deviennent excessifs. 16 images = un peu plus d'une demi-seconde.
const int maxImagesRafale = 16;

/// Rayon du flou de l'arrière-plan à f/1.4, en fraction du grand côté de
/// l'image : ordre de grandeur d'un portrait au 50 mm plein format.
const double rayonFlouMax = 0.025;

/// Écart-type du grain à l'intensité 1 (sur des niveaux de 0 à 1).
const double grainMax = 0.12;

/// Ce qu'il faut appliquer à la photo pour simuler les réglages choisis.
class ParametresSimulation {
  /// Écart d'exposition en tiers d'IL (0 = même luminosité).
  final int ecartEnTiers;

  /// Nombre d'images du viseur à moyenner (1 = pas de rafale).
  final int images;

  /// Vrai si la durée choisie dépasse ce que la rafale peut couvrir : le
  /// filé simulé est celui de [images] × [dureeImageFlux].
  final bool rafalePlafonnee;

  /// Vrai si la pose choisie est plus courte que celle de la photo : un
  /// mouvement flou ne peut pas être figé après coup.
  final bool vitesseNonSimulable;

  /// Rayon du flou de l'arrière-plan, en fraction du grand côté (0 = net).
  final double rayonFlou;

  /// Écart-type du grain ajouté, sur des niveaux de 0 à 1 (0 = aucun).
  final double grain;

  const ParametresSimulation({
    required this.ecartEnTiers,
    required this.images,
    required this.rafalePlafonnee,
    required this.vitesseNonSimulable,
    required this.rayonFlou,
    required this.grain,
  });

  /// Facteur de luminosité : 2^écart.
  double get gain => pow(2, ecartEnTiers / 3).toDouble();

  /// Durée de pose effectivement simulée par la rafale, en secondes.
  double get dureeSimulee => images * dureeImageFlux;

  /// Vrai si aucun effet n'est à appliquer.
  bool get neutre =>
      ecartEnTiers == 0 && images == 1 && rayonFlou == 0 && grain == 0;
}

/// Paramètres pour simuler [choisie] sur une photo prise avec [reel].
ParametresSimulation parametresSimulation(
    ReglagesPhoto reel, Exposition choisie) {
  final double duree = dureeExacte(choisie.vitesse);
  // Moins d'un demi-tiers d'IL d'écart : même vitesse, aux arrondis près.
  final double ecartVitesse = _log2(duree / reel.duree);

  final int images = (duree / dureeImageFlux).round().clamp(1, 1 << 30);

  return ParametresSimulation(
    ecartEnTiers: reel.ecartEnTiers(choisie),
    images: min(images, maxImagesRafale),
    rafalePlafonnee: images > maxImagesRafale,
    vitesseNonSimulable: ecartVitesse < -1 / 6,
    rayonFlou: rayonFlouMax * intensiteFlouOptique(choisie.ouverture),
    grain: grainMax * intensiteGrainAjoute(reel.iso, choisie.iso),
  );
}

/// Flou de l'arrière-plan selon l'ouverture, de 1 à f/1.4 à 0 à f/22 : le
/// diamètre du flou varie comme 1/N (diamètre de la pupille), et non
/// linéairement avec l'index comme dans la vignette du calculateur.
double intensiteFlouOptique(int ouverture) {
  final double n = nombreOuvertureExact(ouverture);
  final double nMin = nombreOuvertureExact(0);
  final double nMax = nombreOuvertureExact(ouvertures.length - 1);
  return ((1 / n - 1 / nMax) / (1 / nMin - 1 / nMax)).clamp(0.0, 1.0);
}

/// Grain à ajouter pour passer de [isoReel] à l'index [isoChoisi], de 0 à
/// 1 : le grain déjà présent dans la photo compte, rien n'est ajouté si
/// l'ISO choisi n'est pas plus haut. 1 = 8 IL de plus (ISO 100 → 25 600).
double intensiteGrainAjoute(double isoReel, int isoChoisi) {
  final double ecart = _log2(isoExact(isoChoisi) / isoReel);
  return (ecart / 8).clamp(0.0, 1.0);
}
