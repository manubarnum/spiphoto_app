import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';

/// Préférences du calculateur d'exposition (shared_preferences), lues à la
/// première ouverture du calculateur, pas au démarrage de l'appli.
class PreferencesCalculateur {
  PreferencesCalculateur._internal();

  static final PreferencesCalculateur instance =
      PreferencesCalculateur._internal();

  static const String _clePasTiers = 'spiphoto-calculateur-pas-tiers';

  /// Pas des réglages : 1 IL par défaut.
  final ValueNotifier<Pas> pas = ValueNotifier<Pas>(Pas.unIL);

  bool _charge = false;

  Future<void> charger() async {
    if (_charge) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    pas.value = (prefs.getBool(_clePasTiers) ?? false) ? Pas.tiersIL : Pas.unIL;
    _charge = true;
  }

  Future<void> choisirPas(Pas nouveau) async {
    pas.value = nouveau;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_clePasTiers, nouveau == Pas.tiersIL);
  }
}
