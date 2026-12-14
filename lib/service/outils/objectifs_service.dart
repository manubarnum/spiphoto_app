import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:spiphoto_app/service/outils/objectifs.dart';

/// Lecture des objectifs du téléphone par le canal natif
/// `fr.enkirche/objectifs` (Objectifs.kt). Aucune permission : la caméra
/// n'est pas ouverte. Liste vide si l'information manque.
class ObjectifsService {
  static const MethodChannel _canal = MethodChannel('fr.enkirche/objectifs');

  static Future<List<ObjectifTelephone>> lire() async {
    try {
      final List<Object?>? brut =
          await _canal.invokeListMethod<Object?>('lister');
      return objectifsDepuisCanal(brut ?? const []);
    } on PlatformException catch (e) {
      debugPrint('Objectifs : ${e.code} ${e.message}');
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }
}
