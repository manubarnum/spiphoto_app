// Textes de l'outil profondeur de champ, en français (fonctions pures, sans
// import Flutter, testées). Virgule décimale ; espace insécable
// entre le nombre et l'unité.
import 'package:spiphoto_app/service/outils/profondeur_champ.dart';

String libelleFormat(FormatCapteur format) => switch (format) {
      FormatCapteur.pleinFormat => 'Plein format',
      FormatCapteur.apsC => 'APS-C',
      FormatCapteur.microQuatreTiers => 'Micro 4/3',
      FormatCapteur.smartphone => 'Smartphone',
    };

/// Focale réelle : « 50 mm », « 2,5 mm ».
String libelleFocale(Focale f) => '${_nombre(f.mm, 1)}\u00A0mm';

/// Focale équivalente plein format : « ≈ 75 mm éq. » ; null en plein
/// format, où elle ne dit rien de plus.
String? libelleEquivalent(Focale f, FormatCapteur format) =>
    format == FormatCapteur.pleinFormat
        ? null
        : '≈\u00A0${f.equivalent.round()}\u00A0mm éq.';

/// Distance : « 85 cm » sous 1 m, « 2,34 m », « 10,5 m », « 120 m »,
/// « ∞ ». Zéros inutiles retirés (« 3 m », « 2,5 m »).
String libelleDistance(double metres) {
  if (metres.isInfinite) return '∞';
  final int cm = (metres * 100).round();
  if (cm < 100) return '$cm\u00A0cm';
  final int decimales = metres < 10 ? 2 : (metres < 100 ? 1 : 0);
  return '${_nombre(metres, decimales)}\u00A0m';
}

/// « Net de 2,34 m à 4,19 m », « Net de 5,23 m à l'infini ».
String libelleZone(ZoneNette z) => z.jusquALInfini
    ? 'Net de ${libelleDistance(z.proche)} à l\'infini'
    : 'Net de ${libelleDistance(z.proche)} à ${libelleDistance(z.lointain)}';

/// Profondeur totale : « 1,85 m », « infinie ».
String libelleTotal(ZoneNette z) =>
    z.jusquALInfini ? 'infinie' : libelleDistance(z.total);

/// Répartition autour du plan de mise au point :
/// « 66 cm devant · 1,19 m derrière » ; jusqu'à l'infini, seulement
/// « 5,23 m devant » (l'arrière infini est déjà dit par la profondeur).
String libelleRepartition(ZoneNette z) => z.jusquALInfini
    ? '${libelleDistance(z.avant)} devant'
    : '${libelleDistance(z.avant)} devant · '
        '${libelleDistance(z.arriere)} derrière';

/// Aide sur l'hyperfocale.
const String aideHyperfocale =
    'Mise au point à l\'hyperfocale, tout est net de la moitié de cette '
    'distance à l\'infini : le réglage idéal en paysage.';

/// [v] avec au plus [decimales] décimales, virgule décimale, sans zéros
/// inutiles.
String _nombre(double v, int decimales) {
  String s = v.toStringAsFixed(decimales);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return s.replaceFirst('.', ',');
}
