import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spiphoto_app/service/outils/lieux.dart';
import 'package:spiphoto_app/service/sources/source_photos.dart';
import 'package:spiphoto_app/service/sources/sources_service.dart';

/// Résultat d'une recherche de commune.
enum EtatRecherche { trouve, horsLigne, erreur }

class ResultatRecherche {
  final EtatRecherche etat;
  final List<Lieu> lieux;

  const ResultatRecherche(this.etat, [this.lieux = const []]);
}

/// Résultat d'une demande de position du téléphone.
enum EtatPosition {
  obtenue,

  /// Permission refusée : elle peut être redemandée.
  refusee,

  /// Permission refusée définitivement : seuls les réglages d'Android
  /// peuvent la rendre.
  refuseeDefinitivement,

  /// Localisation désactivée sur le téléphone.
  desactivee,

  /// Aucune position obtenue à temps.
  indisponible,
}

class ResultatPosition {
  final EtatPosition etat;
  final Lieu? lieu;

  const ResultatPosition(this.etat, [this.lieu]);
}

/// Lieux de l'outil heure dorée : lieu courant (le dernier utilisé), lieux
/// enregistrés, recherche de commune et position du téléphone.
///
/// La recherche passe par l'API de géocodage de la Géoplateforme (IGN),
/// gratuite et sans clé ; seul le texte cherché est envoyé. La position du
/// téléphone est approximative et ne quitte pas le téléphone.
class LieuxService {
  LieuxService._internal();

  static final LieuxService instance = LieuxService._internal();

  static const String cleLieux = 'spiphoto-lieux';
  static const String cleLieuCourant = 'spiphoto-lieu-courant';

  static final Uri adresseRecherche =
      Uri.parse('https://data.geopf.fr/geocodage/search');

  /// Nombre de caractères minimal d'une recherche (exigé par l'API).
  static const int longueurMinimale = 3;

  /// Lieu de départ tant qu'aucun n'a été choisi : Forges-les-Eaux, au
  /// cœur du Pays de Bray.
  static const Lieu lieuParDefaut = Lieu(
    nom: 'Forges-les-Eaux',
    codePostal: '76440',
    departement: 'Seine-Maritime',
    latitude: 49.61255,
    longitude: 1.552617,
  );

  final ValueNotifier<Lieu> _courant = ValueNotifier<Lieu>(lieuParDefaut);
  final ValueNotifier<List<Lieu>> _enregistres =
      ValueNotifier<List<Lieu>>(const []);

  ValueListenable<Lieu> get courant => _courant;
  ValueListenable<List<Lieu>> get enregistres => _enregistres;

  bool _charge = false;

  Future<void> charger() async {
    if (_charge) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _enregistres.value = Lieu.listeDepuisJson(prefs.getString(cleLieux));
    final String? courant = prefs.getString(cleLieuCourant);
    if (courant != null) {
      _courant.value =
          Lieu.depuisJson(jsonDecodeOuNull(courant)) ?? lieuParDefaut;
    }
    _charge = true;
  }

  /// Choisit [lieu] : il devient le lieu courant, gardé pour la prochaine
  /// ouverture.
  Future<void> choisir(Lieu lieu) async {
    _courant.value = lieu;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(cleLieuCourant, jsonEncode(lieu.toJson()));
  }

  bool estEnregistre(Lieu lieu) => _enregistres.value.contains(lieu);

  Future<void> enregistrer(Lieu lieu) async {
    if (estEnregistre(lieu)) return;
    await _sauver([..._enregistres.value, lieu]);
  }

  Future<void> retirer(Lieu lieu) =>
      _sauver(_enregistres.value.where((l) => l != lieu).toList());

  Future<void> _sauver(List<Lieu> lieux) async {
    _enregistres.value = List.unmodifiable(lieux);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        cleLieux, jsonEncode(lieux.map((l) => l.toJson()).toList()));
  }

  /// Communes dont le nom ressemble à [texte] ; liste vide sous
  /// [longueurMinimale] caractères.
  Future<ResultatRecherche> rechercher(String texte) async {
    final String q = texte.trim();
    if (q.length < longueurMinimale) {
      return const ResultatRecherche(EtatRecherche.trouve);
    }
    final Uri uri = adresseRecherche.replace(queryParameters: {
      'q': q,
      'type': 'municipality',
      'limit': '10',
    });
    try {
      final http.Response reponse = await http.get(uri, headers: {
        'User-Agent': userAgentSources,
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 15));
      if (reponse.statusCode != 200) {
        return const ResultatRecherche(EtatRecherche.erreur);
      }
      return ResultatRecherche(EtatRecherche.trouve,
          Lieu.depuisGeoplateforme(utf8.decode(reponse.bodyBytes)));
    } on SocketException {
      return const ResultatRecherche(EtatRecherche.horsLigne);
    } on http.ClientException {
      return const ResultatRecherche(EtatRecherche.horsLigne);
    } on TimeoutException {
      return const ResultatRecherche(EtatRecherche.horsLigne);
    } on FormatException {
      return const ResultatRecherche(EtatRecherche.erreur);
    }
  }

  /// Position approximative du téléphone ; demande la permission au
  /// besoin.
  Future<ResultatPosition> positionTelephone() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const ResultatPosition(EtatPosition.desactivee);
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const ResultatPosition(EtatPosition.refuseeDefinitivement);
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        return const ResultatPosition(EtatPosition.refusee);
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 15),
          ),
        );
      } on TimeoutException {
        position = await Geolocator.getLastKnownPosition();
      }
      if (position == null) {
        return const ResultatPosition(EtatPosition.indisponible);
      }
      return ResultatPosition(EtatPosition.obtenue,
          Lieu.position(position.latitude, position.longitude));
    } on PermissionDeniedException {
      return const ResultatPosition(EtatPosition.refusee);
    } on LocationServiceDisabledException {
      // Localisation active, mais l'utilisateur a refusé la « précision
      // de la localisation » que proposent les services Google : sans
      // elle, pas de position approximative.
      return const ResultatPosition(EtatPosition.indisponible);
    } catch (_) {
      return const ResultatPosition(EtatPosition.indisponible);
    }
  }

  /// Ouvre les réglages de l'appli (permission refusée définitivement).
  Future<bool> ouvrirReglagesAppli() => Geolocator.openAppSettings();

  /// Ouvre les réglages de localisation du téléphone.
  Future<bool> ouvrirReglagesLocalisation() =>
      Geolocator.openLocationSettings();
}
