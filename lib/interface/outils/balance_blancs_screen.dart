import 'dart:math';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_balance.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/outils/balance_blancs.dart';
import 'package:spiphoto_app/service/outils/pixels_photo_service.dart';
import 'package:spiphoto_app/service/outils/preferences_balance.dart';

/// Photos de référence, bien équilibrées, avec des zones neutres.
enum PhotoBalance {
  bles('Blés', 'assets/outils/balance_bles.jpg'),
  vallons('Vallons', 'assets/outils/balance_vallons.jpg');

  final String nom;
  final String asset;

  const PhotoBalance(this.nom, this.asset);
}

/// Icônes des préréglages, comme sur un boîtier.
IconData iconeLumiere(Lumiere l) => switch (l) {
      Lumiere.bougie => Icons.local_fire_department_outlined,
      Lumiere.ampoule => Icons.wb_incandescent_outlined,
      Lumiere.neon => Icons.wb_iridescent_outlined,
      Lumiere.soleil => Icons.wb_sunny_outlined,
      Lumiere.flash => Icons.flash_on,
      Lumiere.nuageux => Icons.wb_cloudy_outlined,
      Lumiere.ombre => Icons.wb_shade,
    };

/// Outil balance des blancs : une photo neutre vue sous une lumière de
/// scène, corrigée par le réglage de l'appareil.
class BalanceBlancsScreen extends StatefulWidget {
  const BalanceBlancsScreen({super.key});

  @override
  State<BalanceBlancsScreen> createState() => _BalanceBlancsScreenState();
}

/// Photos de la pipette, avec une dominante à corriger.
enum PhotoPipette {
  pont('Pont', 'assets/outils/balance_pont.jpg', 960 / 1440),
  vache('Vache', 'assets/outils/balance_vache.jpg', 1440 / 964);

  final String nom;
  final String asset;
  final double rapport;

  const PhotoPipette(this.nom, this.asset, this.rapport);
}

/// Résultat d'une mesure à la pipette.
enum _Mesure { neutralisee, tropColoree, brulee, tropSombre }

enum _Mode { decouverte, defi, pipette }

class _BalanceBlancsScreenState extends State<BalanceBlancsScreen> {
  _Mode _mode = _Mode.decouverte;

  /// Appui long sur la photo : la photo sans dominante.
  bool _avant = false;

  // ── Découverte ──
  PhotoBalance _photo = PhotoBalance.bles;

  Lumiere _scene = Lumiere.soleil;

  /// Préréglage choisi sur l'appareil, null en réglage libre.
  Lumiere? _prereglage = Lumiere.soleil;
  double _reglageK = Lumiere.soleil.kelvin;
  double _teinte = 0;

  /// Teinte dépliée à la main ; elle l'est d'office quand elle sert
  /// (scène au néon) ou qu'elle n'est pas neutre.
  bool _teinteOuverte = false;

  bool get _teinteUtile => _scene.teinte != 0 || _teinte != 0;

  // ── Défi ──
  final Random _hasard = Random();
  int _manche = 1;
  late double _sceneDefi = lumiereCachee(_hasard);
  double _reglageDefi = departDefi;

  /// Écarts des manches validées, en mireds.
  final List<double> _ecarts = [];
  bool get _valide => _ecarts.length == _manche;
  bool get _fini => _ecarts.length == manchesDefi;
  bool _record = false;

  /// Les photos alternent d'une manche à l'autre.
  PhotoBalance get _photoDefi =>
      PhotoBalance.values[(_manche - 1) % PhotoBalance.values.length];

  // ── Pipette ──
  PhotoPipette _photoPipette = PhotoPipette.pont;

  /// Point touché, de 0 à 1 sur chaque axe.
  Offset? _point;
  _Mesure? _mesure;
  Rvb? _correction;
  double? _estimeK;

  void _choisirPhotoPipette(PhotoPipette p) {
    PixelsPhotoService.charger(p.asset);
    setState(() {
      _photoPipette = p;
      _effacerMesure();
    });
  }

  void _effacerMesure() {
    _point = null;
    _mesure = null;
    _correction = null;
    _estimeK = null;
  }

  Future<void> _mesurer(Offset point) async {
    final PhotoPipette photo = _photoPipette;
    final PixelsPhoto pixels = await PixelsPhotoService.charger(photo.asset);
    if (!mounted || photo != _photoPipette) return;
    final int x = (point.dx * (pixels.largeur - 1)).round();
    final int y = (point.dy * (pixels.hauteur - 1)).round();
    final Rvb gris = moyenneLineaire(pixels, x, y);
    setState(() {
      _point = point;
      if (gris.luminance < luminanceMinPipette) {
        _mesure = _Mesure.tropSombre;
      } else if (zoneBrulee(pixels, x, y)) {
        _mesure = _Mesure.brulee;
      } else {
        final ({double kelvin, double ecart}) e = temperatureEstimee(gris);
        _correction = neutralisation(gris);
        _estimeK = e.kelvin;
        _mesure = e.ecart > ecartMaxPipette
            ? _Mesure.tropColoree
            : _Mesure.neutralisee;
      }
    });
  }

  void _changerMode(_Mode mode) {
    if (mode == _Mode.pipette) PixelsPhotoService.charger(_photoPipette.asset);
    setState(() => _mode = mode);
  }

  @override
  void initState() {
    super.initState();
    PreferencesBalance.instance.charger();
  }

  void _choisirPrereglage(Lumiere l) => setState(() {
        _prereglage = l;
        _reglageK = l.kelvin;
        _teinte = l.teinte;
      });

  void _changerKelvin(double kelvin) => setState(() {
        _reglageK = kelvin.clamp(kelvinMin, kelvinMax);
        _prereglage = null;
      });

  void _changerTeinte(double teinte) =>
      setState(() => _teinte = (teinte * 10).round().clamp(-10, 10) / 10);

  void _changerKelvinDefi(double kelvin) =>
      setState(() => _reglageDefi = kelvin.clamp(kelvinMin, kelvinMax));

  Future<void> _valider() async {
    setState(() => _ecarts.add(ecartManche(_sceneDefi, _reglageDefi)));
    if (!_fini) return;
    final bool record =
        await PreferencesBalance.instance.proposerScore(scoreDefi(_ecarts));
    if (mounted) setState(() => _record = record);
  }

  void _mancheSuivante() => setState(() {
        _manche++;
        _sceneDefi = lumiereCachee(_hasard);
        _reglageDefi = departDefi;
      });

  void _nouvellePartie() => setState(() {
        _manche = 1;
        _ecarts.clear();
        _record = false;
        _sceneDefi = lumiereCachee(_hasard);
        _reglageDefi = departDefi;
      });

  void _reinitialiser() {
    if (_mode == _Mode.defi) return _nouvellePartie();
    if (_mode == _Mode.pipette) return setState(_effacerMesure);
    setState(() {
      _scene = Lumiere.soleil;
      _prereglage = Lumiere.soleil;
      _reglageK = Lumiere.soleil.kelvin;
      _teinte = 0;
      _teinteOuverte = false;
    });
  }

  /// Photo [photo] vue à travers les multiplicateurs [m] ; appui long :
  /// sans dominante.
  Widget _photoFiltree(PhotoBalance photo, Rvb m) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: GestureDetector(
        onLongPressStart: (_) => setState(() => _avant = true),
        onLongPressEnd: (_) => setState(() => _avant = false),
        onLongPressCancel: () => setState(() => _avant = false),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: AspectRatio(
            aspectRatio: 3 / 2,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColorFiltered(
                  colorFilter: ColorFilter.matrix(
                      matriceCouleur(_avant ? Rvb.neutre : m)),
                  child: Image.asset(
                    photo.asset,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
                if (_avant)
                  const Positioned(
                    left: 8,
                    top: 8,
                    child: _Badge('Sans dominante'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _aidePhoto(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
        child: Text(
          'Appui long sur la photo\u00A0: la photo sans dominante.',
          style: TextStyle(color: context.spi.encreTertiaire, fontSize: 11),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.spi.fond,
      appBar: barreOutil(
        context,
        titre: 'Balance des blancs',
        aideReinitialiser: switch (_mode) {
          _Mode.decouverte => 'Revenir au plein soleil',
          _Mode.defi => 'Nouvelle partie',
          _Mode.pipette => 'Annuler la correction',
        },
        onReinitialiser: _reinitialiser,
      ),
      body: DispositionOutil(
        apercu: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentedButton<_Mode>(
              segments: const [
                ButtonSegment(
                  value: _Mode.decouverte,
                  label: Text('Découverte'),
                ),
                ButtonSegment(
                  value: _Mode.defi,
                  label: Text('Défi'),
                ),
                ButtonSegment(
                  value: _Mode.pipette,
                  label: Text('Pipette'),
                ),
              ],
              selected: {_mode},
              showSelectedIcon: false,
              onSelectionChanged: (choix) => _changerMode(choix.first),
            ),
          ),
          ...switch (_mode) {
            _Mode.decouverte => _apercuDecouverte(context),
            _Mode.defi => _apercuDefi(context),
            _Mode.pipette => _apercuPipette(context),
          },
        ],
        reglages: switch (_mode) {
          _Mode.decouverte => _reglagesDecouverte(),
          _Mode.defi => _reglagesDefi(),
          _Mode.pipette => _reglagesPipette(context),
        },
      ),
    );
  }

  List<Widget> _apercuDecouverte(BuildContext context) {
    final Rvb m = coefficients(
      _scene.kelvin,
      _reglageK,
      teinteScene: _scene.teinte,
      teinteReglage: _teinte,
    );
    return [
      _Puces<PhotoBalance>(
        valeurs: PhotoBalance.values,
        choisie: _photo,
        libelle: (p) => p.nom,
        onChoix: (p) => setState(() => _photo = p),
      ),
      _photoFiltree(_photo, m),
      _aidePhoto(context),
      _Message(
        sceneK: _scene.kelvin,
        reglageK: _reglageK,
        teinteScene: _scene.teinte,
        teinteReglage: _teinte,
      ),
    ];
  }

  List<Widget> _reglagesDecouverte() => [
        const _Titre('Lumière de la scène'),
        _Puces<Lumiere>(
          valeurs: Lumiere.values,
          choisie: _scene,
          libelle: nomLumiere,
          icone: iconeLumiere,
          onChoix: (l) => setState(() => _scene = l),
        ),
        const _Titre('Réglage de l\'appareil'),
        _Puces<Lumiere>(
          valeurs: Lumiere.values,
          choisie: _prereglage,
          libelle: nomLumiere,
          icone: iconeLumiere,
          onChoix: _choisirPrereglage,
        ),
        const SizedBox(height: 4),
        _CarteTemperature(
          kelvin: _reglageK,
          detail: _prereglage == null
              ? 'Réglage libre'
              : 'Préréglage ${nomLumiere(_prereglage!).toLowerCase()}',
          onKelvin: _changerKelvin,
        ),
        if (!_teinteUtile)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: TextButton.icon(
                onPressed: () =>
                    setState(() => _teinteOuverte = !_teinteOuverte),
                icon: Icon(
                    _teinteOuverte ? Icons.expand_less : Icons.expand_more),
                label: const Text('Teinte (néons)'),
              ),
            ),
          ),
        if (_teinteOuverte || _teinteUtile)
          CarteReglage(
            nom: 'Teinte',
            valeur: libelleTeinte(_teinte),
            detail: 'Vert ↔ magenta (néons)',
            curseur: _teinte + 1,
            max: 2,
            divisions: 20,
            etiquetteCurseur: libelleTeinte(_teinte),
            aideMoins: 'Vers le vert',
            aidePlus: 'Vers le magenta',
            onMoins: _teinte > -1 ? () => _changerTeinte(_teinte - 0.1) : null,
            onPlus: _teinte < 1 ? () => _changerTeinte(_teinte + 0.1) : null,
            onCurseur: (v) => _changerTeinte(v - 1),
          ),
      ];

  List<Widget> _apercuDefi(BuildContext context) {
    final TextStyle principal = TextStyle(
      color: context.spi.encre,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.35,
    );
    final TextStyle secondaire = TextStyle(
      color: context.spi.encreSecondaire,
      fontSize: 12,
      height: 1.4,
    );
    final double? meilleur = PreferencesBalance.instance.meilleurScore.value;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
        child: Text(
          libelleManche(_manche).toUpperCase(),
          style: TextStyle(
            color: context.spi.accent,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.0,
          ),
        ),
      ),
      _photoFiltree(_photoDefi, coefficients(_sceneDefi, _reglageDefi)),
      _aidePhoto(context),
      Card(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_valide) ...[
                Text(
                  'Une lumière inconnue éclaire la scène. Réglez la '
                  'température pour que les blancs redeviennent blancs, '
                  'puis validez.',
                  style: principal,
                ),
              ] else ...[
                Text(resultatManche(_sceneDefi, _reglageDefi),
                    style: principal),
                if (_fini) ...[
                  const SizedBox(height: 10),
                  Text(
                    '${libelleScore(scoreDefi(_ecarts))} · '
                    '${nomNiveau(niveauDefi(scoreDefi(_ecarts)))}',
                    style: principal.copyWith(fontSize: 16),
                  ),
                  if (meilleur != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _record
                            ? 'Nouveau record\u00A0!'
                            : 'Record\u00A0: ${libelleMireds(meilleur)}',
                        style: secondaire,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(explicationMireds, style: secondaire),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: !_valide
                    ? FilledButton.icon(
                        onPressed: _valider,
                        icon: const Icon(Icons.check),
                        label: const Text('Valider'),
                      )
                    : _fini
                        ? FilledButton.icon(
                            onPressed: _nouvellePartie,
                            icon: const Icon(Icons.replay),
                            label: const Text('Rejouer'),
                          )
                        : FilledButton.icon(
                            onPressed: _mancheSuivante,
                            icon: const Icon(Icons.arrow_forward),
                            label: const Text('Manche suivante'),
                          ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _reglagesDefi() => [
        const _Titre('Réglage de l\'appareil'),
        _CarteTemperature(
          kelvin: _reglageDefi,
          actif: !_valide,
          onKelvin: _changerKelvinDefi,
        ),
      ];

  List<Widget> _apercuPipette(BuildContext context) {
    final TextStyle principal = TextStyle(
      color: context.spi.encre,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.35,
    );
    final TextStyle secondaire = TextStyle(
      color: context.spi.encreSecondaire,
      fontSize: 12,
      height: 1.4,
    );
    final String? alerte = switch (_mesure) {
      _Mesure.tropColoree => pipetteTropColoree,
      _Mesure.brulee => pipetteBrulee,
      _Mesure.tropSombre => pipetteTropSombre,
      _ => null,
    };
    return [
      _Puces<PhotoPipette>(
        valeurs: PhotoPipette.values,
        choisie: _photoPipette,
        libelle: (p) => p.nom,
        onChoix: _choisirPhotoPipette,
      ),
      _PhotoPipette(
        photo: _photoPipette,
        correction: _correction,
        point: _point,
        avant: _avant,
        onMesure: _mesurer,
        onAvant: (v) => setState(() => _avant = v),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
        child: Text(
          _correction == null
              ? aidePipette
              : 'Appui long sur la photo\u00A0: la photo sans correction.',
          style: TextStyle(color: context.spi.encreTertiaire, fontSize: 11),
        ),
      ),
      if (_mesure != null)
        Card(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_estimeK != null && _mesure == _Mesure.neutralisee)
                  Text(messagePipette(_estimeK!), style: principal),
                if (_mesure == _Mesure.neutralisee)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(pipetteNeutralisee, style: secondaire),
                  ),
                if (alerte != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            size: 18, color: context.spi.accent),
                        const SizedBox(width: 6),
                        Expanded(child: Text(alerte, style: secondaire)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _reglagesPipette(BuildContext context) => [
        const _Titre('Balance personnalisée'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            explicationPipette,
            style: TextStyle(
              color: context.spi.encreSecondaire,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
      ];
}

/// Photo de la pipette, entière (la photo en hauteur est limitée en
/// hauteur), touchée pour mesurer ; appui long : sans correction.
class _PhotoPipette extends StatelessWidget {
  final PhotoPipette photo;
  final Rvb? correction;
  final Offset? point;
  final bool avant;
  final ValueChanged<Offset> onMesure;
  final ValueChanged<bool> onAvant;

  const _PhotoPipette({
    required this.photo,
    required this.correction,
    required this.point,
    required this.avant,
    required this.onMesure,
    required this.onAvant,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 440),
          child: AspectRatio(
            aspectRatio: photo.rapport,
            child: LayoutBuilder(builder: (context, c) {
              final Size taille = c.biggest;
              return GestureDetector(
                onTapUp: (d) => onMesure(Offset(
                  (d.localPosition.dx / taille.width).clamp(0.0, 1.0),
                  (d.localPosition.dy / taille.height).clamp(0.0, 1.0),
                )),
                onLongPressStart: (_) => onAvant(true),
                onLongPressEnd: (_) => onAvant(false),
                onLongPressCancel: () => onAvant(false),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColorFiltered(
                        colorFilter: ColorFilter.matrix(matriceCouleur(
                            avant || correction == null
                                ? Rvb.neutre
                                : correction!)),
                        child: Image.asset(
                          photo.asset,
                          fit: BoxFit.fill,
                          gaplessPlayback: true,
                        ),
                      ),
                      if (point != null)
                        Positioned(
                          left: point!.dx * taille.width - 12,
                          top: point!.dy * taille.height - 12,
                          child: IgnorePointer(
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2),
                                boxShadow: const [
                                  BoxShadow(
                                      color: Colors.black54, blurRadius: 3),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (avant)
                        const Positioned(
                          left: 8,
                          top: 8,
                          child: _Badge('Sans correction'),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Température de l'appareil : boutons par 100 K, curseur en mireds.
class _CarteTemperature extends StatelessWidget {
  final double kelvin;
  final String? detail;
  final bool actif;
  final ValueChanged<double> onKelvin;

  const _CarteTemperature({
    required this.kelvin,
    this.detail,
    this.actif = true,
    required this.onKelvin,
  });

  @override
  Widget build(BuildContext context) {
    return CarteReglage(
      nom: 'Température',
      valeur: libelleKelvin(kelvin),
      detail: detail,
      actif: actif,
      curseur: curseurDepuisKelvin(kelvin),
      max: 1,
      etiquetteCurseur: libelleKelvin(kelvin),
      aideMoins: 'Température plus basse',
      aidePlus: 'Température plus haute',
      onMoins: kelvin > kelvinMin
          ? () => onKelvin(((kelvin - 1) / 100).floor() * 100.0)
          : null,
      onPlus: kelvin < kelvinMax
          ? () => onKelvin(((kelvin + 1) / 100).ceil() * 100.0)
          : null,
      onCurseur: (p) => onKelvin(kelvinDepuisCurseur(p)),
    );
  }
}

/// Message sous la photo : dominante, pourquoi, teinte restante.
class _Message extends StatelessWidget {
  final double sceneK;
  final double reglageK;
  final double teinteScene;
  final double teinteReglage;

  const _Message({
    required this.sceneK,
    required this.reglageK,
    required this.teinteScene,
    required this.teinteReglage,
  });

  @override
  Widget build(BuildContext context) {
    final String? explication = explicationBalance(sceneK, reglageK);
    final String? teinte = messageTeinte(teinteScene, teinteReglage);
    final Color pastille = switch (dominante(sceneK, reglageK)) {
      Dominante.neutre => context.spi.encreTertiaire,
      Dominante.bleue => const Color(0xFF4A8FD9),
      Dominante.orange => const Color(0xFFE08A2E),
    };
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Icon(Icons.circle, size: 12, color: pastille),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    messageBalance(sceneK, reglageK),
                    style: TextStyle(
                      color: context.spi.encre,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  for (final String? s in [explication, teinte])
                    if (s != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          s,
                          style: TextStyle(
                            color: context.spi.encreSecondaire,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Titre extends StatelessWidget {
  final String texte;

  const _Titre(this.texte);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Text(
        texte.toUpperCase(),
        style: TextStyle(
          color: context.spi.encreSecondaire,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.0,
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String texte;

  const _Badge(this.texte);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        texte,
        style: const TextStyle(color: Colors.white, fontSize: 11),
      ),
    );
  }
}

/// Rangée de puces défilante ; [choisie] null : aucune sélectionnée.
class _Puces<T> extends StatelessWidget {
  final List<T> valeurs;
  final T? choisie;
  final String Function(T) libelle;
  final IconData Function(T)? icone;
  final ValueChanged<T> onChoix;

  const _Puces({
    required this.valeurs,
    required this.choisie,
    required this.libelle,
    this.icone,
    required this.onChoix,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final T v in valeurs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: icone == null
                    ? null
                    : Icon(
                        icone!(v),
                        size: 18,
                        color: v == choisie
                            ? SpiColors.texte
                            : context.spi.encreSecondaire,
                      ),
                label: Text(libelle(v)),
                selected: v == choisie,
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: v == choisie ? SpiColors.texte : context.spi.encre,
                  fontSize: 13,
                ),
                onSelected: (_) => onChoix(v),
              ),
            ),
        ],
      ),
    );
  }
}
