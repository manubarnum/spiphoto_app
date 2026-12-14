// Objectifs du téléphone (outil capteurs et focales, réutilisable par la
// prise de vue) : logique pure, sans import Flutter. Les données viennent du
// canal natif `fr.enkirche/objectifs` (Objectifs.kt) ; leur lecture est
// testée ici sur des cartes comme celles qu'il renvoie.

import 'dart:math';

import 'package:spiphoto_app/service/outils/capteurs.dart';

/// Côté de l'objectif.
enum SensObjectif { arriere, avant, externe }

/// Un objectif du téléphone : focale réelle et capteur, en mm.
class ObjectifTelephone {
  final String id;
  final SensObjectif sens;
  final double focale;
  final double largeur;
  final double hauteur;

  /// Caméra logique, qui regroupe des caméras physiques.
  final bool logique;

  /// Objectif principal : la première caméra arrière que donne Android
  /// (par convention la caméra « 0 »).
  final bool principal;

  const ObjectifTelephone({
    required this.id,
    required this.sens,
    required this.focale,
    required this.largeur,
    required this.hauteur,
    this.logique = false,
    this.principal = false,
  });

  ObjectifTelephone _commePrincipal() => ObjectifTelephone(
        id: id,
        sens: sens,
        focale: focale,
        largeur: largeur,
        hauteur: hauteur,
        logique: logique,
        principal: true,
      );

  double get diagonale => sqrt(largeur * largeur + hauteur * hauteur);

  /// Coefficient calculé depuis les dimensions (pas de valeur annoncée
  /// pour un téléphone).
  double get coefficient => diagonalePleinFormat / diagonale;

  /// Focale équivalente en plein format, en mm.
  double get focaleEquivalente => focale * coefficient;

  /// Lecture d'une carte du canal ; null si une valeur manque ou est
  /// absurde.
  static ObjectifTelephone? depuisCarte(Map<Object?, Object?> carte) {
    final Object? focales = carte['focales'];
    final Object? largeur = carte['largeur'];
    final Object? hauteur = carte['hauteur'];
    if (focales is! List || focales.isEmpty) return null;
    final Object? focale = focales.first;
    if (focale is! num || largeur is! num || hauteur is! num) return null;
    if (focale <= 0 || largeur <= 0 || hauteur <= 0) return null;
    return ObjectifTelephone(
      id: '${carte['id'] ?? ''}',
      sens: switch (carte['sens']) {
        'arriere' => SensObjectif.arriere,
        'avant' => SensObjectif.avant,
        _ => SensObjectif.externe,
      },
      focale: focale.toDouble(),
      largeur: largeur.toDouble(),
      hauteur: hauteur.toDouble(),
      logique: carte['logique'] == true,
    );
  }

  bool _memeQue(ObjectifTelephone o) =>
      o.sens == sens &&
      (o.focale - focale).abs() < 0.05 &&
      (o.largeur - largeur).abs() < 0.05 &&
      (o.hauteur - hauteur).abs() < 0.05;

  @override
  String toString() => 'ObjectifTelephone($id, $sens, $focale mm, '
      '$largeur × $hauteur mm ≈ ${focaleEquivalente.round()} mm éq.)';
}

/// Objectifs lus sur le canal : caméras logiques retirées quand leurs
/// caméras physiques sont listées du même côté, doublons retirés ; la
/// première caméra arrière restante est la principale. Arrière d'abord,
/// puis avant, chacun du plus court au plus long.
List<ObjectifTelephone> objectifsDepuisCanal(List<Object?> brut) {
  final List<ObjectifTelephone> lus = brut
      .whereType<Map<Object?, Object?>>()
      .map(ObjectifTelephone.depuisCarte)
      .whereType<ObjectifTelephone>()
      .toList();
  final List<ObjectifTelephone> retenus = [];
  for (final ObjectifTelephone o in lus) {
    if (o.logique && lus.any((p) => !p.logique && p.sens == o.sens)) continue;
    if (retenus.any(o._memeQue)) continue;
    retenus.add(o);
  }
  final int i = retenus.indexWhere((o) => o.sens == SensObjectif.arriere);
  if (i >= 0) retenus[i] = retenus[i]._commePrincipal();
  retenus.sort((a, b) {
    final int s = a.sens.index.compareTo(b.sens.index);
    return s != 0 ? s : a.focaleEquivalente.compareTo(b.focaleEquivalente);
  });
  return retenus;
}
