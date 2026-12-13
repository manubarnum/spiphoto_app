import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:spiphoto_app/service/outils/exif_photo.dart';
import 'package:spiphoto_app/service/outils/simulation.dart';
import 'package:spiphoto_app/service/outils/traitement_image.dart';

/// État de l'appareil photo.
enum EtatPriseDeVue {
  /// Caméra libérée (écran masqué, appli en arrière-plan).
  fermee,

  /// Démarrage en cours (demande d'autorisation comprise).
  ouverture,

  /// Viseur affiché, prise de vue possible.
  prete,

  /// Le membre a refusé l'accès à l'appareil photo.
  refusee,

  /// Aucun appareil photo sur ce téléphone.
  aucuneCamera,

  /// Échec du démarrage.
  erreur,
}

/// Une photo prise : le JPEG du téléphone, ses réglages réels et la
/// rafale d'images du viseur prise juste avant (pour simuler une pose
/// longue).
class PhotoPrise {
  final Uint8List jpeg;

  /// Réglages lus dans les EXIF ; null si le téléphone ne les écrit pas.
  final ReglagesPhoto? reglages;

  /// Images du viseur, dans l'ordre ; vide si le téléphone ne les fournit
  /// pas dans un format connu.
  final List<ImageFlux> rafale;

  const PhotoPrise({
    required this.jpeg,
    this.reglages,
    this.rafale = const [],
  });
}

/// Accès à l'appareil photo de l'outil Prise de vue. Version 1 :
/// [PriseDeVueCamera], réglages automatiques ; plus tard une version
/// native avec vitesse et ISO manuels. Les simulations (simulation.dart)
/// ne dépendent pas du mode de capture.
abstract class ServicePriseDeVue {
  ValueListenable<EtatPriseDeVue> get etat;

  /// Démarre l'appareil photo (demande l'autorisation la première fois).
  Future<void> ouvrir();

  /// Prend une photo ; seulement quand [etat] vaut [EtatPriseDeVue.prete].
  Future<PhotoPrise> prendre();

  /// Libère l'appareil photo (batterie, autres applis).
  Future<void> fermer();
}

/// Prise de vue avec le paquet camera : objectif principal arrière,
/// réglages automatiques, sans micro.
class PriseDeVueCamera implements ServicePriseDeVue {
  final ValueNotifier<EtatPriseDeVue> _etat =
      ValueNotifier(EtatPriseDeVue.fermee);
  CameraController? _controleur;

  // Ouvertures et fermetures enchaînées dans l'ordre des demandes : l'écran
  // peut être masqué pendant que l'appareil démarre.
  Future<void> _file = Future.value();

  @override
  ValueListenable<EtatPriseDeVue> get etat => _etat;

  /// Contrôleur du viseur ; null tant que l'appareil n'est pas prêt.
  CameraController? get controleur =>
      _etat.value == EtatPriseDeVue.prete ? _controleur : null;

  Future<void> _enchainer(Future<void> Function() action) =>
      _file = _file.then((_) => action()).catchError((Object _) {});

  @override
  Future<void> ouvrir() => _enchainer(() async {
        if (_controleur != null) return;
        _etat.value = EtatPriseDeVue.ouverture;
        try {
          final List<CameraDescription> cameras = await availableCameras();
          if (cameras.isEmpty) {
            _etat.value = EtatPriseDeVue.aucuneCamera;
            return;
          }
          // Le premier objectif arrière est l'objectif principal.
          final CameraDescription camera = cameras.firstWhere(
            (c) => c.lensDirection == CameraLensDirection.back,
            orElse: () => cameras.first,
          );
          final controleur = CameraController(
            camera,
            ResolutionPreset.max,
            enableAudio: false,
          );
          _controleur = controleur;
          await controleur.initialize();
          _etat.value = EtatPriseDeVue.prete;
        } on CameraException catch (e) {
          await _liberer();
          _etat.value = etatPourErreur(e.code);
        } catch (e) {
          debugPrint('Prise de vue : $e');
          await _liberer();
          _etat.value = EtatPriseDeVue.erreur;
        }
      });

  @override
  Future<PhotoPrise> prendre() async {
    final CameraController? camera = controleur;
    if (camera == null) throw StateError('Appareil photo non prêt');
    final List<ImageFlux> rafale = await _rafale(camera);
    final XFile fichier = await camera.takePicture();
    final Uint8List jpeg = await fichier.readAsBytes();
    // Copie temporaire du plugin : la photo n'est gardée qu'en mémoire
    // jusqu'à ce que le membre l'enregistre.
    File(fichier.path).delete().ignore();
    return PhotoPrise(
      jpeg: jpeg,
      reglages: reglagesDepuisJpeg(jpeg),
      rafale: rafale,
    );
  }

  // Jusqu'à maxImagesRafale images du viseur (une demi-seconde environ),
  // copiées : le plugin réutilise ses tampons. En cas d'échec, pas de
  // rafale : seule la pose longue ne sera pas simulée.
  static Future<List<ImageFlux>> _rafale(CameraController camera) async {
    final List<ImageFlux> images = [];
    final Completer<void> fini = Completer();
    try {
      await camera.startImageStream((CameraImage image) {
        if (fini.isCompleted) return;
        final ImageFlux? copie = copierImageFlux(image);
        if (copie == null) {
          fini.complete();
          return;
        }
        images.add(copie);
        if (images.length >= maxImagesRafale) fini.complete();
      });
      await fini.future.timeout(const Duration(seconds: 2), onTimeout: () {});
      await camera.stopImageStream();
    } catch (e) {
      debugPrint('Prise de vue, rafale : $e');
      return const [];
    }
    return images;
  }

  /// Copie d'une image du viseur YUV 4:2:0 à trois plans ; null pour un
  /// autre format.
  static ImageFlux? copierImageFlux(CameraImage image) {
    if (image.format.group != ImageFormatGroup.yuv420 ||
        image.planes.length != 3) {
      return null;
    }
    final [Plane y, Plane u, Plane v] = image.planes;
    return ImageFlux(
      largeur: image.width,
      hauteur: image.height,
      y: Uint8List.fromList(y.bytes),
      u: Uint8List.fromList(u.bytes),
      v: Uint8List.fromList(v.bytes),
      ligneY: y.bytesPerRow,
      ligneUV: u.bytesPerRow,
      pasUV: u.bytesPerPixel ?? 1,
    );
  }

  @override
  Future<void> fermer() => _enchainer(() async {
        await _liberer();
        _etat.value = EtatPriseDeVue.fermee;
      });

  Future<void> _liberer() async {
    final CameraController? controleur = _controleur;
    _controleur = null;
    await controleur?.dispose();
  }

  /// État correspondant à un code d'erreur du paquet camera.
  @visibleForTesting
  static EtatPriseDeVue etatPourErreur(String code) => switch (code) {
        'CameraAccessDenied' ||
        'CameraAccessDeniedWithoutPrompt' ||
        'CameraAccessRestricted' =>
          EtatPriseDeVue.refusee,
        _ => EtatPriseDeVue.erreur,
      };
}
