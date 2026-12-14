import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Préférences de l'outil balance des blancs (shared_preferences) : le
/// meilleur score du mode Défi, lu à la première ouverture de l'outil.
class PreferencesBalance {
  PreferencesBalance._internal();

  static final PreferencesBalance instance = PreferencesBalance._internal();

  static const String _cleMeilleurScore = 'spiphoto-balance-meilleur-score';

  /// Meilleur score (écart moyen en mireds, plus bas = meilleur), null
  /// avant la première partie.
  final ValueNotifier<double?> meilleurScore = ValueNotifier<double?>(null);

  bool _charge = false;

  Future<void> charger() async {
    if (_charge) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    meilleurScore.value = prefs.getDouble(_cleMeilleurScore);
    _charge = true;
  }

  /// Enregistre [score] s'il bat le meilleur ; vrai si c'est un record.
  Future<bool> proposerScore(double score) async {
    final double? actuel = meilleurScore.value;
    if (actuel != null && score >= actuel) return false;
    meilleurScore.value = score;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_cleMeilleurScore, score);
    return true;
  }
}
