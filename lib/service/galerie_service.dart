import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Issue d'un enregistrement dans la galerie.
enum ResultatEnregistrement { enregistre, ancienAndroid, echec }

/// Enregistrement d'une image dans la galerie du téléphone (dossier
/// Images/SPIPHOTO), par le canal natif `fr.enkirche/galerie` (Galerie.kt).
class GalerieService {
  static const MethodChannel _canal = MethodChannel('fr.enkirche/galerie');

  /// Enregistre le JPEG [octets] sous [nom] (ex. « SPIPHOTO_….jpg »).
  static Future<ResultatEnregistrement> enregistrer(
      Uint8List octets, String nom) async {
    try {
      await _canal
          .invokeMethod<void>('enregistrer', {'octets': octets, 'nom': nom});
      return ResultatEnregistrement.enregistre;
    } on PlatformException catch (e) {
      if (e.code == 'ANCIEN_ANDROID') {
        return ResultatEnregistrement.ancienAndroid;
      }
      debugPrint('Galerie : ${e.code} ${e.message}');
      return ResultatEnregistrement.echec;
    } on MissingPluginException {
      return ResultatEnregistrement.echec;
    }
  }

  /// Nom de fichier daté : « SPIPHOTO_simulation_20261213_154530.jpg ».
  static String nomFichier(DateTime date) {
    String d(int n) => n.toString().padLeft(2, '0');
    return 'SPIPHOTO_simulation_${date.year}${d(date.month)}${d(date.day)}_'
        '${d(date.hour)}${d(date.minute)}${d(date.second)}.jpg';
  }
}
