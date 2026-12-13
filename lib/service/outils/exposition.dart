// Calculateur d'exposition : logique pure (aucun import Flutter), pour
// pouvoir servir telle quelle à d'autres outils (prise de vue) et plateformes.
//
// Principe : chaque réglage est un entier, sa position en tiers d'IL dans une
// table de valeurs nominales. Les écarts se calculent par différence
// d'index (3 crans = 1 IL), jamais à partir des valeurs affichées, qui sont
// arrondies (f/5.6 n'est pas exactement 2^2,5). Les tables commencent et
// finissent sur un IL entier : l'index 0 et tout multiple de 3 sont des IL
// entiers, le pas de 1 IL reste ainsi compatible avec le pas de 1/3.
//
// Sens des index (quantité de lumière reçue) :
//   - ouverture : index ↑ = diaphragme plus fermé = moins de lumière ;
//   - vitesse   : index ↑ = pose plus longue      = plus de lumière ;
//   - ISO       : index ↑ = sensibilité plus haute = plus de lumière.
// Exposition relative (tiers) = −Δouverture + Δvitesse + ΔISO.

/// Nombres d'ouverture nominaux, de f/1.4 à f/22, par tiers d'IL.
const List<double> ouvertures = [
  1.4, 1.6, 1.8, 2, 2.2, 2.5, 2.8, 3.2, 3.5, 4, 4.5, 5, 5.6, //
  6.3, 7.1, 8, 9, 10, 11, 13, 14, 16, 18, 20, 22,
];

/// Vitesses nominales, de 1/4000 s à 30 s, par tiers d'IL :
/// (libellé, durée en secondes).
const List<(String, double)> vitesses = [
  ('1/4000', 1 / 4000), ('1/3200', 1 / 3200), ('1/2500', 1 / 2500),
  ('1/2000', 1 / 2000), ('1/1600', 1 / 1600), ('1/1250', 1 / 1250),
  ('1/1000', 1 / 1000), ('1/800', 1 / 800), ('1/640', 1 / 640),
  ('1/500', 1 / 500), ('1/400', 1 / 400), ('1/320', 1 / 320),
  ('1/250', 1 / 250), ('1/200', 1 / 200), ('1/160', 1 / 160),
  ('1/125', 1 / 125), ('1/100', 1 / 100), ('1/80', 1 / 80),
  ('1/60', 1 / 60), ('1/50', 1 / 50), ('1/40', 1 / 40),
  ('1/30', 1 / 30), ('1/25', 1 / 25), ('1/20', 1 / 20),
  ('1/15', 1 / 15), ('1/13', 1 / 13), ('1/10', 1 / 10),
  ('1/8', 1 / 8), ('1/6', 1 / 6), ('1/5', 1 / 5),
  ('1/4', 1 / 4), ('0,3″', 0.3), ('0,4″', 0.4),
  ('0,5″', 0.5), ('0,6″', 0.6), ('0,8″', 0.8),
  ('1″', 1), ('1,3″', 1.3), ('1,6″', 1.6),
  ('2″', 2), ('2,5″', 2.5), ('3,2″', 3.2),
  ('4″', 4), ('5″', 5), ('6″', 6),
  ('8″', 8), ('10″', 10), ('13″', 13),
  ('15″', 15), ('20″', 20), ('25″', 25),
  ('30″', 30),
];

/// Sensibilités nominales, de ISO 100 à ISO 25 600, par tiers d'IL.
const List<int> sensibilites = [
  100, 125, 160, 200, 250, 320, 400, 500, 640, 800, 1000, 1250, 1600, //
  2000, 2500, 3200, 4000, 5000, 6400, 8000, 10000, 12800, 16000, 20000,
  25600,
];

/// Les trois réglages du triangle de l'exposition.
enum Reglage {
  ouverture(-1),
  vitesse(1),
  iso(1);

  /// Effet d'un cran vers le haut de la table sur la lumière reçue.
  final int sens;

  const Reglage(this.sens);

  /// Nombre de valeurs de la table du réglage.
  int get nombreDeCrans => switch (this) {
        Reglage.ouverture => ouvertures.length,
        Reglage.vitesse => vitesses.length,
        Reglage.iso => sensibilites.length,
      };

  /// Le troisième réglage, ni [a] ni [b] (qui doivent être différents).
  static Reglage autre(Reglage a, Reglage b) {
    if (a == b) throw ArgumentError('Réglages identiques : $a');
    return Reglage.values.firstWhere((r) => r != a && r != b);
  }
}

/// Pas de réglage proposé à l'utilisateur.
enum Pas {
  unIL(3),
  tiersIL(1);

  /// Nombre de crans (tiers d'IL) parcourus à chaque pas.
  final int crans;

  const Pas(this.crans);
}

/// Un réglage complet, en index dans les tables.
class Exposition {
  final int ouverture;
  final int vitesse;
  final int iso;

  const Exposition({
    required this.ouverture,
    required this.vitesse,
    required this.iso,
  });

  /// f/8, 1/125, ISO 100.
  static const Exposition depart =
      Exposition(ouverture: 15, vitesse: 15, iso: 0);

  int index(Reglage r) => switch (r) {
        Reglage.ouverture => ouverture,
        Reglage.vitesse => vitesse,
        Reglage.iso => iso,
      };

  /// Copie avec [r] placé à [nouvelIndex] (sans contrôle de bornes).
  Exposition avec(Reglage r, int nouvelIndex) => Exposition(
        ouverture: r == Reglage.ouverture ? nouvelIndex : ouverture,
        vitesse: r == Reglage.vitesse ? nouvelIndex : vitesse,
        iso: r == Reglage.iso ? nouvelIndex : iso,
      );

  /// Vrai si chaque index est dans sa table.
  bool get estValide => Reglage.values
      .every((r) => index(r) >= 0 && index(r) < r.nombreDeCrans);

  /// Lumière reçue, en tiers d'IL, à une constante près.
  int get _lumiere => Reglage.values.fold(0, (s, r) => s + r.sens * index(r));

  /// Écart avec [reference], en tiers d'IL : positif = surexposé,
  /// négatif = sous-exposé, nul = même exposition.
  int ecartEnTiers(Exposition reference) => _lumiere - reference._lumiere;

  /// Chaque réglage ramené sur un IL entier (passage du pas de 1/3 au pas
  /// de 1 IL), vers le haut ou vers le bas : parmi les combinaisons, celle
  /// qui change le moins l'exposition, puis qui déplace le moins les
  /// réglages. Arrondir chaque réglage au plus proche, indépendamment, peut
  /// décaler l'exposition d'1 IL après plusieurs compensations au tiers.
  Exposition arrondiAuILEntier() {
    List<int> choix(int i) =>
        i % 3 == 0 ? [i] : [i - i % 3, i - i % 3 + 3];
    Exposition? meilleure;
    (int, int)? cout;
    for (final o in choix(ouverture)) {
      for (final v in choix(vitesse)) {
        for (final s in choix(iso)) {
          final e = Exposition(ouverture: o, vitesse: v, iso: s);
          final c = (
            e.ecartEnTiers(this).abs(),
            (o - ouverture).abs() + (v - vitesse).abs() + (s - iso).abs(),
          );
          if (cout == null || c.$1 < cout.$1 ||
              (c.$1 == cout.$1 && c.$2 < cout.$2)) {
            meilleure = e;
            cout = c;
          }
        }
      }
    }
    return meilleure!;
  }

  @override
  bool operator ==(Object other) =>
      other is Exposition &&
      other.ouverture == ouverture &&
      other.vitesse == vitesse &&
      other.iso == iso;

  @override
  int get hashCode => Object.hash(ouverture, vitesse, iso);

  @override
  String toString() =>
      'Exposition(f/${ouvertures[ouverture]}, ${vitesses[vitesse].$1}, '
      'ISO ${sensibilites[iso]})';
}

/// Mode Équivalence : place [modifie] à [nouvelIndex] et compense sur le
/// seul réglage ni modifié ni [verrouille], pour garder la même exposition.
/// Renvoie null si [nouvelIndex] ou la compensation sort de sa table
/// (butée). [modifie] et [verrouille] doivent être différents.
Exposition? compenser(
  Exposition e,
  Reglage modifie,
  int nouvelIndex,
  Reglage verrouille,
) {
  final Reglage compense = Reglage.autre(modifie, verrouille);
  if (nouvelIndex < 0 || nouvelIndex >= modifie.nombreDeCrans) return null;
  // Lumière gagnée par le changement, à reperdre sur le réglage compensé.
  final int gain = modifie.sens * (nouvelIndex - e.index(modifie));
  final int indexCompense = e.index(compense) - gain * compense.sens;
  if (indexCompense < 0 || indexCompense >= compense.nombreDeCrans) {
    return null;
  }
  return e.avec(modifie, nouvelIndex).avec(compense, indexCompense);
}

// ── Intensités des effets (0 à 1) ──────────────────────────────────────────
// Pour illustrer les réglages (vignette du calculateur) et, plus tard, les
// simuler sur une photo. Ordres de grandeur parlants, pas d'optique exacte.

/// Index de 1/500 s : en dessous (plus rapide), le mouvement est figé.
final int _vitesseFigee = vitesses.indexWhere((v) => v.$1 == '1/500');

/// Index de 0,5 s : au-delà, le sujet est entièrement filé.
final int _vitesseFilee = vitesses.indexWhere((v) => v.$1 == '0,5″');

/// Flou de l'arrière-plan : 1 à f/1.4, 0 à f/22.
double intensiteFlou(int ouverture) =>
    (ouvertures.length - 1 - ouverture) / (ouvertures.length - 1);

/// Traînée d'un sujet en mouvement : 0 jusqu'à 1/500, 1 à partir de 0,5 s.
double intensiteFile(int vitesse) =>
    ((vitesse - _vitesseFigee) / (_vitesseFilee - _vitesseFigee))
        .clamp(0.0, 1.0);

/// Grain : 0 à ISO 100, 1 à ISO 25 600.
double intensiteGrain(int iso) => iso / (sensibilites.length - 1);

// ── Mode du boîtier équivalent ─────────────────────────────────────────────

/// Mode d'un reflex qui ferait le même calcul que le calculateur.
enum ModeBoitier { prioriteOuverture, prioriteVitesse, manuelIsoAuto, manuel }

/// Mode du boîtier équivalent. En mode Libre ([libre]), tout est réglé à
/// la main : M. En mode Équivalence, le boîtier choisit le réglage qui
/// compense (ni [modifie] ni [verrouille]) : la vitesse en A / Av,
/// l'ouverture en S / Tv, l'ISO en M + ISO auto. Null tant qu'aucun
/// réglage non verrouillé n'a été modifié.
ModeBoitier? modeBoitier({
  required bool libre,
  required Reglage verrouille,
  Reglage? modifie,
}) {
  if (libre) return ModeBoitier.manuel;
  if (modifie == null || modifie == verrouille) return null;
  return switch (Reglage.autre(modifie, verrouille)) {
    Reglage.vitesse => ModeBoitier.prioriteOuverture,
    Reglage.ouverture => ModeBoitier.prioriteVitesse,
    Reglage.iso => ModeBoitier.manuelIsoAuto,
  };
}
