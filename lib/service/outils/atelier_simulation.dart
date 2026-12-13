import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:spiphoto_app/service/outils/detourage.dart';
import 'package:spiphoto_app/service/outils/simulation.dart';
import 'package:spiphoto_app/service/outils/traitement_image.dart';

/// Rendu des simulations d'une photo prise : aperçu rapide à l'écran,
/// pleine définition pour l'enregistrer ou la partager. Les calculs se font
/// dans un isolate ; la photo réduite et les moyennes de rafale déjà
/// calculées sont gardées pour que changer un réglage reste rapide.
class AtelierSimulation {
  /// JPEG du téléphone.
  final Uint8List jpeg;

  /// Images du viseur prises juste avant la photo (vide si le téléphone
  /// ne les fournit pas).
  final List<ImageFlux> rafale;

  AtelierSimulation({required this.jpeg, required this.rafale});

  /// Plus grand côté de l'aperçu, en pixels.
  static const int coteApercu = 1280;

  ImageRgb? _photoApercu;
  int? _rotation;
  final Map<int, ImageRgb> _moyennes = {};

  /// Nombre d'images de rafale réellement utilisables pour [p].
  int imagesUtilisables(ParametresSimulation p) => min(p.images, rafale.length);

  Future<Detourage>? _detourage;

  /// Détourage du sujet, fait une seule fois (sur la photo réduite).
  Future<Detourage> detourage() =>
      _detourage ??= _photoReduite().then(Detourage.detourer);

  // Masque à appliquer pour [p] : seulement s'il y a du flou à simuler.
  Future<MasqueSujet?> _masque(ParametresSimulation p) async =>
      p.rayonFlou > 0 ? (await detourage()).masque : null;

  /// Aperçu de la simulation, en BMP (rapide à produire et à afficher).
  Future<Uint8List> apercu(ParametresSimulation p) async {
    final ImageRgb base = await _baseFloueApercu(p);
    final double gain = p.gain, grain = p.grain;
    return Isolate.run(() => _rendre(base, null, 0, gain, grain, jpeg: false));
  }

  // Dernière base floutée de l'aperçu : changer l'exposition ou l'ISO ne
  // refait pas le flou.
  (int, double, ImageRgb)? _derniereFloue;

  Future<ImageRgb> _baseFloueApercu(ParametresSimulation p) async {
    final int n = imagesUtilisables(p);
    final ImageRgb base = await _baseApercu(n);
    final MasqueSujet? masque = await _masque(p);
    if (masque == null) return base;
    final double rayon = p.rayonFlou;
    final derniere = _derniereFloue;
    if (derniere != null && derniere.$1 == n && derniere.$2 == rayon) {
      return derniere.$3;
    }
    final ImageRgb floue =
        await Isolate.run(() => flouterArrierePlan(base, masque, rayon));
    _derniereFloue = (n, rayon, floue);
    return floue;
  }

  /// Simulation en pleine définition, en JPEG : la photo entière, ou la
  /// moyenne de la rafale dans la définition du viseur.
  Future<Uint8List> pleineDefinition(ParametresSimulation p) async {
    final int n = imagesUtilisables(p);
    final MasqueSujet? masque = await _masque(p);
    final double rayon = p.rayonFlou, gain = p.gain, grain = p.grain;
    if (n <= 1) {
      final Uint8List photo = jpeg;
      return Isolate.run(() =>
          _rendre(decoderPhoto(photo), masque, rayon, gain, grain, jpeg: true));
    }
    final int rotation = await _rotationFlux();
    final List<ImageFlux> images = rafale.sublist(0, n);
    return Isolate.run(() => _rendre(
        tourner(moyenneFlux(images), rotation), masque, rayon, gain, grain,
        jpeg: true));
  }

  Future<ImageRgb> _photoReduite() async {
    final ImageRgb? enCache = _photoApercu;
    if (enCache != null) return enCache;
    final Uint8List photo = jpeg;
    final ImageRgb reduite =
        await Isolate.run(() => decoderPhoto(photo, cote: coteApercu));
    return _photoApercu = reduite;
  }

  Future<int> _rotationFlux() async {
    final int? connue = _rotation;
    if (connue != null) return connue;
    final ImageRgb photo = await _photoReduite();
    final ImageFlux premiere = rafale.first;
    final int rotation =
        await Isolate.run(() => rotationVers(moyenneFlux([premiere]), photo));
    return _rotation = rotation;
  }

  Future<ImageRgb> _baseApercu(int n) async {
    if (n <= 1) return _photoReduite();
    final ImageRgb? enCache = _moyennes[n];
    if (enCache != null) return enCache;
    final int rotation = await _rotationFlux();
    final List<ImageFlux> images = rafale.sublist(0, n);
    return _moyennes[n] = await Isolate.run(
        () => reduire(tourner(moyenneFlux(images), rotation), coteApercu));
  }
}

// Dans l'ordre d'un appareil : flou de l'arrière-plan (optique), gain
// (exposition), grain (ISO), sur une copie de [base] ; encodée en JPEG ou
// en BMP.
Uint8List _rendre(
    ImageRgb base, MasqueSujet? masque, double rayon, double gain, double grain,
    {required bool jpeg}) {
  final ImageRgb floue =
      masque == null ? base : flouterArrierePlan(base, masque, rayon);
  final ImageRgb image =
      ImageRgb(floue.largeur, floue.hauteur, Uint8List.fromList(floue.octets));
  if (gain != 1) appliquerTable(image, tableGain(gain));
  ajouterGrain(image, grain);
  final img.Image sortie = image.versImage();
  return jpeg ? img.encodeJpg(sortie, quality: 92) : img.encodeBmp(sortie);
}
