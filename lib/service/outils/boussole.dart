import 'package:flutter/services.dart';

/// Une lecture de la boussole du téléphone (EventChannel natif
/// « fr.enkirche/boussole », voir Boussole.kt).
class LectureBoussole {
  /// Faux sans magnétomètre ou capteur d'orientation : pas de boussole.
  final bool disponible;

  /// Cap du téléphone en degrés depuis le nord magnétique, vers l'est (le
  /// nord magnétique s'écarte de moins de 1° du nord géographique en
  /// France : pas de correction).
  final double? cap;

  /// Précision du magnétomètre, de 0 (non fiable) à 3 (haute).
  final int precision;

  const LectureBoussole({
    required this.disponible,
    this.cap,
    this.precision = 0,
  });

  static const LectureBoussole indisponible =
      LectureBoussole(disponible: false);

  /// Vrai si la boussole doit être étalonnée (précision faible ou nulle).
  bool get aEtalonner => disponible && precision <= 1;

  /// Événement natif ; indisponible s'il est illisible.
  static LectureBoussole depuisEvenement(Object? evenement) {
    if (evenement is! Map || evenement['disponible'] != true) {
      return indisponible;
    }
    final Object? cap = evenement['cap'];
    final Object? precision = evenement['precision'];
    if (cap is! num) return indisponible;
    return LectureBoussole(
      disponible: true,
      cap: cap.toDouble() % 360,
      precision: precision is int ? precision.clamp(0, 3) : 0,
    );
  }
}

/// Boussole du téléphone : les capteurs ne tournent que pendant l'écoute
/// du flux.
class Boussole {
  static const EventChannel _canal = EventChannel('fr.enkirche/boussole');

  static Stream<LectureBoussole> lectures() => _canal
      .receiveBroadcastStream()
      .map(LectureBoussole.depuisEvenement)
      .handleError((Object _) {}, test: (e) => e is PlatformException);
}

/// Angle de la [cible] (azimut, degrés) vu depuis le [cap] du téléphone,
/// de −180 à +180 : positif à droite, négatif à gauche.
double angleRelatif(double cible, double cap) {
  final double a = (cible - cap) % 360;
  return a > 180 ? a - 360 : a;
}
