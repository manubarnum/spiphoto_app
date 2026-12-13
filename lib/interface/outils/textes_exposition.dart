// Textes du calculateur d'exposition, en français (fonctions pures, sans
// import Flutter, testées). Espaces insécables :   (avant « IL »,
// avant les deux-points),   (séparateur des milliers).
import 'package:spiphoto_app/service/outils/exposition.dart';

String libelleOuverture(int i) => 'f/${_nombre(ouvertures[i])}';

String libelleVitesse(int i) => vitesses[i].$1;

String libelleIso(int i) => 'ISO ${_milliers(sensibilites[i])}';

String libelleReglage(Reglage r, int i) => switch (r) {
      Reglage.ouverture => libelleOuverture(i),
      Reglage.vitesse => libelleVitesse(i),
      Reglage.iso => libelleIso(i),
    };

String nomReglage(Reglage r) => switch (r) {
      Reglage.ouverture => 'Ouverture',
      Reglage.vitesse => 'Vitesse',
      Reglage.iso => 'ISO',
    };

/// Quantité en IL, sans signe : « 1 IL », « 2/3 IL », « 1 IL 1/3 ».
String quantiteIL(int tiers) {
  final int t = tiers.abs();
  final int il = t ~/ 3;
  final int reste = t % 3;
  if (reste == 0) return '$il IL';
  if (il == 0) return '$reste/3 IL';
  return '$il IL $reste/3';
}

/// Écart signé : « +1 IL », « −2/3 IL », « 0 IL ».
String ecartIL(int tiers) => switch (tiers.sign) {
      1 => '+${quantiteIL(tiers)}',
      -1 => '−${quantiteIL(tiers)}',
      _ => quantiteIL(0),
    };

/// Libellé de la jauge du mode Libre.
String libelleEcart(int tiers) => switch (tiers.sign) {
      1 => 'Surexposée de ${quantiteIL(tiers)}',
      -1 => 'Sous-exposée de ${quantiteIL(tiers)}',
      _ => 'Exposition correcte',
    };

/// Explication du mode Équivalence, de [avant] à [apres] quand
/// l'utilisateur a modifié [modifie] :
/// « f/8 → f/11 : −1 IL · donc 1/250 → 1/125 : +1 IL ».
/// Null si [modifie] n'a pas changé.
String? explicationEquivalence(
  Exposition avant,
  Exposition apres,
  Reglage modifie,
) {
  String etape(Reglage r) {
    final int delta = apres.index(r) - avant.index(r);
    return '${libelleReglage(r, avant.index(r))} → '
        '${libelleReglage(r, apres.index(r))} : ${ecartIL(r.sens * delta)}';
  }

  if (apres.index(modifie) == avant.index(modifie)) return null;
  final Reglage? compense = Reglage.values
      .where((r) => r != modifie && apres.index(r) != avant.index(r))
      .firstOrNull;
  if (compense == null) return etape(modifie);
  return '${etape(modifie)} · donc ${etape(compense)}';
}

String _nombre(double v) =>
    v == v.truncateToDouble() ? v.toInt().toString() : v.toString();

// Pas de séparateur à 4 chiffres (« ISO 6400 »), comme l'usage.
String _milliers(int n) {
  if (n < 10000) return '$n';
  final String s = '$n';
  return '${s.substring(0, s.length - 3)} ${s.substring(s.length - 3)}';
}
