import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spiphoto_app/service/outils/profondeur_champ.dart';

/// Préférences de l'outil profondeur de champ (shared_preferences), lues à
/// la première ouverture de l'outil.
class PreferencesProfondeur {
  PreferencesProfondeur._internal();

  static final PreferencesProfondeur instance =
      PreferencesProfondeur._internal();

  static const String _cleFormat = 'spiphoto-profondeur-format';

  /// Format du capteur : APS-C par défaut.
  final ValueNotifier<FormatCapteur> format =
      ValueNotifier<FormatCapteur>(FormatCapteur.parDefaut);

  bool _charge = false;

  Future<void> charger() async {
    if (_charge) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? nom = prefs.getString(_cleFormat);
    format.value =
        FormatCapteur.values.where((f) => f.name == nom).firstOrNull ??
            FormatCapteur.parDefaut;
    _charge = true;
  }

  Future<void> choisirFormat(FormatCapteur nouveau) async {
    format.value = nouveau;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cleFormat, nouveau.name);
  }
}
