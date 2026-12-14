// Balance des blancs : logique pure (aucun import Flutter), comme
// exposition.dart.
//
// Une photo bien équilibrée est « vue » sous une lumière de scène, puis
// corrigée par le réglage de l'appareil. Le résultat, par canal, est
// multiplié par couleur(scène) / couleur(réglage) : scène = réglage → image
// neutre ; réglage plus bas que la scène → bleu ; plus haut → orange.
//
// Couleur d'une lumière : point du locus de Planck (approximation de Kim et
// al., chromaticités CIE 1931 x, y), converti en sRGB linéaire. Les
// multiplicateurs sont en lumière linéaire ; l'affichage (filtre de couleur
// sur des valeurs sRGB) les élève à la puissance 1/2,2.

import 'dart:math';
import 'dart:typed_data';

/// Plage des réglages, en kelvins.
const double kelvinMin = 1900;
const double kelvinMax = 10000;

/// Kelvins → mireds (10⁶ / K) : échelle plus proche de la perception, où
/// un même écart se voit autant partout.
double mireds(double kelvin) => 1e6 / kelvin;

/// Mireds → kelvins.
double kelvinsDepuisMireds(double mireds) => 1e6 / mireds;

/// Une couleur ou des multiplicateurs, en lumière linéaire.
class Rvb {
  final double r;
  final double v;
  final double b;

  const Rvb(this.r, this.v, this.b);

  static const Rvb neutre = Rvb(1, 1, 1);

  /// Luminance relative (sRGB linéaire).
  double get luminance => 0.2126 * r + 0.7152 * v + 0.0722 * b;

  Rvb operator /(Rvb o) => Rvb(r / o.r, v / o.v, b / o.b);
  Rvb operator *(double k) => Rvb(r * k, v * k, b * k);

  @override
  String toString() => 'Rvb($r, $v, $b)';
}

/// Couleur d'une lumière de [kelvin] (1 900 à 10 000 K), sRGB linéaire, à
/// luminance 1. Les canaux sont bornés au-dessus de 0 : la lumière d'une
/// bougie n'a presque pas de bleu, sans en être dépourvue.
Rvb couleurDeLumiere(double kelvin) {
  final double t = kelvin.clamp(kelvinMin, kelvinMax);
  final double t2 = t * t;
  final double t3 = t2 * t;
  final double x = t <= 4000
      ? -0.2661239e9 / t3 - 0.2343589e6 / t2 + 0.8776956e3 / t + 0.179910
      : -3.0258469e9 / t3 + 2.1070379e6 / t2 + 0.2226347e3 / t + 0.240390;
  final double x2 = x * x;
  final double x3 = x2 * x;
  final double y = t <= 2222
      ? -1.1063814 * x3 - 1.34811020 * x2 + 2.18555832 * x - 0.20219683
      : t <= 4000
          ? -0.9549476 * x3 - 1.37418593 * x2 + 2.09137015 * x - 0.16748867
          : 3.0817580 * x3 - 5.87338670 * x2 + 3.75112997 * x - 0.37001483;
  // XYZ à Y = 1, puis sRGB linéaire (D65).
  final double cx = x / y;
  const double cy = 1;
  final double cz = (1 - x - y) / y;
  double borne(double c) => max(c, 0.02);
  final Rvb c = Rvb(
    borne(3.2406 * cx - 1.5372 * cy - 0.4986 * cz),
    borne(-0.9689 * cx + 1.8758 * cy + 0.0415 * cz),
    borne(0.0557 * cx - 0.2040 * cy + 1.0570 * cz),
  );
  return c * (1 / c.luminance);
}

/// Facteur sur le vert pour une teinte de -1 (magenta) à +1 (vert).
double _facteurTeinte(double teinte) => pow(2, 0.3 * teinte).toDouble();

/// Multiplicateurs (linéaires) d'une photo neutre vue sous une lumière de
/// scène [sceneK] (avec une teinte [teinteScene], ex. verte pour un néon)
/// et corrigée par le réglage [reglageK] et sa teinte [teinteReglage] ; à
/// luminance 1, pour garder la luminosité des gris.
Rvb coefficients(
  double sceneK,
  double reglageK, {
  double teinteScene = 0,
  double teinteReglage = 0,
}) {
  final Rvb m = couleurDeLumiere(sceneK) / couleurDeLumiere(reglageK);
  final Rvb t =
      Rvb(m.r, m.v * _facteurTeinte(teinteScene - teinteReglage), m.b);
  return t * (1 / t.luminance);
}

/// Matrice 4 × 5 d'un filtre de couleur (ordre de `ColorFilter.matrix`)
/// appliquant [m] à des valeurs sRGB : chaque multiplicateur élevé à
/// 1/2,2, borné pour rester lisible.
List<double> matriceCouleur(Rvb m) {
  double g(double c) => pow(c, 1 / 2.2).toDouble().clamp(0.0, 4.0);
  return [
    g(m.r), 0, 0, 0, 0, //
    0, g(m.v), 0, 0, 0, //
    0, 0, g(m.b), 0, 0, //
    0, 0, 0, 1, 0, //
  ];
}

/// Lumières types, avec les préréglages des boîtiers.
enum Lumiere {
  bougie(1900),
  ampoule(3200),
  neon(4000, teinte: 0.5),
  soleil(5500),
  flash(5500),
  nuageux(6500),
  ombre(7500);

  final double kelvin;

  /// Teinte propre de la lumière (+ = verte) : les néons tirent au vert.
  final double teinte;

  const Lumiere(this.kelvin, {this.teinte = 0});
}

/// Lumière type de [kelvin] (préréglage du boîtier), ou null ; le soleil
/// plutôt que le flash, à la même température.
Lumiere? lumiereDe(double kelvin) =>
    Lumiere.values.where((l) => l.kelvin == kelvin).firstOrNull;

/// Dominante de la photo.
enum Dominante { neutre, bleue, orange }

/// Écart, en mireds, en dessous duquel la dominante ne se voit pas.
const double seuilDominante = 10;

/// Écart du réglage avec la scène, en mireds : positif quand le réglage est
/// plus bas (en kelvins) que la scène, d'où une photo bleue.
double ecartMireds(double sceneK, double reglageK) =>
    mireds(reglageK) - mireds(sceneK);

Dominante dominante(double sceneK, double reglageK) {
  final double e = ecartMireds(sceneK, reglageK);
  if (e.abs() < seuilDominante) return Dominante.neutre;
  return e > 0 ? Dominante.bleue : Dominante.orange;
}

/// Position d'un curseur de 0 (1 900 K, à gauche) à 1 (10 000 K), linéaire
/// en mireds.
double curseurDepuisKelvin(double kelvin) =>
    (mireds(kelvinMin) - mireds(kelvin.clamp(kelvinMin, kelvinMax))) /
    (mireds(kelvinMin) - mireds(kelvinMax));

/// Kelvins d'une position de curseur, arrondis à 50 K.
double kelvinDepuisCurseur(double position) {
  final double m = mireds(kelvinMin) -
      position.clamp(0.0, 1.0) * (mireds(kelvinMin) - mireds(kelvinMax));
  return ((kelvinsDepuisMireds(m) / 50).round() * 50)
      .toDouble()
      .clamp(kelvinMin, kelvinMax);
}

// ── Mode Défi ───────────────────────────────────────────────────────────

/// Manches d'une partie.
const int manchesDefi = 5;

/// Réglage de l'appareil au début de chaque manche.
const double departDefi = 5500;

/// Plage des lumières cachées : de l'ampoule chaude au ciel couvert.
const double defiMinK = 2500;
const double defiMaxK = 8000;

/// Écart minimal, en mireds, entre la lumière cachée et [departDefi] :
/// sans dominante visible au départ, la manche n'aurait pas d'intérêt.
const double ecartMinDefi = 25;

/// Lumière cachée d'une manche, tirée uniformément en mireds (chaque
/// teinte a ses chances), arrondie à 50 K, assez loin du départ.
double lumiereCachee(Random hasard) {
  while (true) {
    final double m = mireds(defiMaxK) +
        hasard.nextDouble() * (mireds(defiMinK) - mireds(defiMaxK));
    final double k = (kelvinsDepuisMireds(m) / 50).round() * 50.0;
    if (ecartMireds(k, departDefi).abs() >= ecartMinDefi) return k;
  }
}

/// Écart d'une manche, en mireds (toujours positif).
double ecartManche(double sceneK, double reglageK) =>
    ecartMireds(sceneK, reglageK).abs();

/// Score d'une partie : écart moyen des manches, en mireds (plus bas =
/// meilleur).
double scoreDefi(List<double> ecarts) =>
    ecarts.isEmpty ? 0 : ecarts.reduce((a, b) => a + b) / ecarts.length;

/// Niveau d'un score.
enum NiveauDefi { excellent, tresBien, bien, aTravailler }

NiveauDefi niveauDefi(double score) => score < 5
    ? NiveauDefi.excellent
    : score < 10
        ? NiveauDefi.tresBien
        : score < 20
            ? NiveauDefi.bien
            : NiveauDefi.aTravailler;

// ── Mode Pipette ────────────────────────────────────────────────────────

/// Pixels d'une photo décodée, RVBA 8 bits ligne par ligne.
class PixelsPhoto {
  final Uint8List rgba;
  final int largeur;
  final int hauteur;

  const PixelsPhoto(this.rgba, this.largeur, this.hauteur);
}

/// Valeur sRGB 8 bits → lumière linéaire (0 à 1).
double lineaire(int v) {
  final double c = v / 255;
  return c <= 0.04045
      ? c / 12.92
      : pow((c + 0.055) / 1.055, 2.4).toDouble();
}

/// Moyenne, en lumière linéaire, du carré de (2 × [rayon] + 1) pixels de
/// côté centré sur ([x], [y]) (5 × 5 par défaut), rogné aux bords.
Rvb moyenneLineaire(PixelsPhoto p, int x, int y, {int rayon = 2}) {
  double r = 0, v = 0, b = 0;
  int n = 0;
  for (int j = max(0, y - rayon); j <= min(p.hauteur - 1, y + rayon); j++) {
    for (int i = max(0, x - rayon); i <= min(p.largeur - 1, x + rayon); i++) {
      final int k = (j * p.largeur + i) * 4;
      r += lineaire(p.rgba[k]);
      v += lineaire(p.rgba[k + 1]);
      b += lineaire(p.rgba[k + 2]);
      n++;
    }
  }
  return n == 0 ? Rvb.neutre : Rvb(r / n, v / n, b / n);
}

/// Vrai si l'un des canaux du carré mesuré est saturé (zone brûlée : sa
/// couleur n'est plus fiable).
bool zoneBrulee(PixelsPhoto p, int x, int y, {int rayon = 2}) {
  for (int j = max(0, y - rayon); j <= min(p.hauteur - 1, y + rayon); j++) {
    for (int i = max(0, x - rayon); i <= min(p.largeur - 1, x + rayon); i++) {
      final int k = (j * p.largeur + i) * 4;
      if (p.rgba[k] >= 250 || p.rgba[k + 1] >= 250 || p.rgba[k + 2] >= 250) {
        return true;
      }
    }
  }
  return false;
}

/// Luminance en dessous de laquelle une zone est trop sombre pour mesurer
/// sa couleur.
const double luminanceMinPipette = 0.01;

/// Multiplicateurs qui rendent [gris] neutre, à luminance 1 : le principe
/// de la balance personnalisée sur une charte grise.
Rvb neutralisation(Rvb gris) {
  final Rvb m = Rvb(1 / gris.r, 1 / gris.v, 1 / gris.b);
  return m * (1 / m.luminance);
}

/// Réglage supposé de l'appareil pour estimer la lumière : soleil.
const double reglageReferenceK = 5500;

/// Écart (logarithmique) au-delà duquel la zone est trop colorée pour être
/// un gris sous une lumière naturelle.
const double ecartMaxPipette = 0.15;

/// Température de la lumière qui donnerait cette couleur à un gris photographié
/// avec l'appareil réglé sur [reglageReferenceK], et l'écart (logarithmique)
/// de la couleur mesurée à cette lumière : au-delà de [ecartMaxPipette], la
/// zone touchée n'était sans doute pas grise.
({double kelvin, double ecart}) temperatureEstimee(Rvb gris) {
  final Rvb ref = couleurDeLumiere(reglageReferenceK);
  final double rv = log(gris.r / gris.v);
  final double bv = log(gris.b / gris.v);
  double meilleurK = reglageReferenceK;
  double meilleur = double.infinity;
  // Pas de 1 mired sur toute la plage.
  for (double m = mireds(kelvinMax); m <= mireds(kelvinMin); m += 1) {
    final double k = kelvinsDepuisMireds(m);
    final Rvb c = couleurDeLumiere(k) / ref;
    final double d =
        pow(log(c.r / c.v) - rv, 2) + pow(log(c.b / c.v) - bv, 2).toDouble();
    if (d < meilleur) {
      meilleur = d;
      meilleurK = k;
    }
  }
  return (kelvin: (meilleurK / 50).round() * 50.0, ecart: sqrt(meilleur));
}
