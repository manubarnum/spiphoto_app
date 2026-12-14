import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_exposition.dart'
    show ecartIL;
import 'package:spiphoto_app/interface/outils/textes_raw.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/outils/balance_blancs.dart'
    show PixelsPhoto;
import 'package:spiphoto_app/service/outils/pixels_photo_service.dart';
import 'package:spiphoto_app/service/outils/raw.dart';

/// Extraits de 256 px, affichés agrandis.
enum ExtraitRaw {
  bois('Bois', 'assets/outils/raw_bois.png'),
  vache('Vache', 'assets/outils/raw_vache.png');

  final String nom;
  final String asset;

  const ExtraitRaw(this.nom, this.asset);
}

/// Pixels RVBA → image affichable.
Future<ui.Image> imageDepuis(ImageLineaire im) {
  final Completer<ui.Image> fini = Completer<ui.Image>();
  ui.decodeImageFromPixels(versRgba(im), im.largeur, im.hauteur,
      ui.PixelFormat.rgba8888, fini.complete);
  return fini.future;
}

/// Outil « Du capteur à l'image » : parcours en étapes, des photosites au
/// fichier, sur un extrait agrandi.
class CapteurImageScreen extends StatefulWidget {
  const CapteurImageScreen({super.key});

  @override
  State<CapteurImageScreen> createState() => _CapteurImageScreenState();
}

class _CapteurImageScreenState extends State<CapteurImageScreen> {
  static const List<int> _bits = [8, 12, 14];

  EtapeRaw _etape = EtapeRaw.photosites;
  ExtraitRaw _extrait = ExtraitRaw.bois;
  ImageLineaire? _scene;

  /// Page 1 : exposition, en tiers d'IL.
  int _tiers = 0;

  /// Page 2 : filtres colorés visibles, sinon valeurs brutes en gris.
  bool _filtres = false;

  ui.Image? _image;
  final Map<int, ui.Image> _degrades = {};

  /// Numéro du dernier calcul : un résultat plus ancien est ignoré.
  int _calcul = 0;

  final TransformationController _zoom = TransformationController();
  double _cote = 0;

  double get _il => _tiers / 3;

  @override
  void initState() {
    super.initState();
    _chargerExtrait(_extrait);
    for (final int b in _bits) {
      imageDepuis(degradeOmbres(b)).then((im) {
        if (!mounted) return im.dispose();
        setState(() => _degrades[b] = im);
      });
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    for (final ui.Image im in _degrades.values) {
      im.dispose();
    }
    _zoom.dispose();
    super.dispose();
  }

  Future<void> _chargerExtrait(ExtraitRaw e) async {
    final PixelsPhoto p = await PixelsPhotoService.charger(e.asset);
    if (!mounted || e != _extrait) return;
    _scene = ImageLineaire.depuisRgba(p.rgba, p.largeur, p.hauteur);
    _recalculer();
  }

  Future<void> _recalculer() async {
    final ImageLineaire? scene = _scene;
    if (scene == null) return;
    final int n = ++_calcul;
    final ImageLineaire vue = switch (_etape) {
      EtapeRaw.photosites => photositesGris(scene, _il),
      EtapeRaw.bayer => mosaiqueVisible(capter(scene), enGris: !_filtres),
    };
    final ui.Image im = await imageDepuis(vue);
    if (!mounted || n != _calcul) return im.dispose();
    final ui.Image? ancienne = _image;
    setState(() => _image = im);
    ancienne?.dispose();
  }

  void _changer(VoidCallback modification) {
    setState(modification);
    _recalculer();
  }

  void _choisirExtrait(ExtraitRaw e) {
    if (e == _extrait) return;
    setState(() {
      _extrait = e;
      _scene = null;
    });
    _chargerExtrait(e);
  }

  void _allerA(EtapeRaw e) {
    _changer(() => _etape = e);
    // La mosaïque ne se voit qu'agrandie : la page 2 s'ouvre zoomée au
    // centre.
    _zoom.value = e == EtapeRaw.bayer && _cote > 0
        ? (Matrix4.identity()
          ..translateByDouble(-1.5 * _cote, -1.5 * _cote, 0, 1)
          ..scaleByDouble(4, 4, 1, 1))
        : Matrix4.identity();
  }

  void _reinitialiser() {
    _zoom.value = Matrix4.identity();
    _changer(() {
      _tiers = 0;
      _filtres = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final int i = _etape.index;
    final int n = EtapeRaw.values.length;
    return Scaffold(
      backgroundColor: context.spi.fond,
      appBar: barreOutil(
        context,
        titre: 'Du capteur à l\'image',
        aideReinitialiser: 'Revenir aux réglages de départ',
        onReinitialiser: _reinitialiser,
      ),
      body: DispositionOutil(
        apercu: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              '${i + 1}. ${titreEtape(_etape)}'.toUpperCase(),
              style: TextStyle(
                color: context.spi.accent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.0,
              ),
            ),
          ),
          _Puces(choisi: _extrait, onChoix: _choisirExtrait),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: LayoutBuilder(builder: (context, c) {
              _cote = c.maxWidth;
              return _VuePixels(image: _image, zoom: _zoom);
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              _etape == EtapeRaw.photosites && _scene != null
                  ? '${libelleSaturation(partSatureeGris(_scene!, _il))} '
                      '(en rouge). $aideZoom'
                  : aideZoom,
              style: TextStyle(
                color: context.spi.encreTertiaire,
                fontSize: 11,
              ),
            ),
          ),
        ],
        reglages: [
          Card(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                explicationEtape(_etape),
                style: TextStyle(
                  color: context.spi.encre,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
          ),
          ...switch (_etape) {
            EtapeRaw.photosites => _reglagesPhotosites(context),
            EtapeRaw.bayer => _reglagesBayer(context),
          },
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: i > 0 ? () => _allerA(EtapeRaw.values[i - 1]) : null,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Précédent'),
              ),
              Expanded(
                child: Text(
                  '${i + 1} / $n',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.spi.encreSecondaire),
                ),
              ),
              FilledButton.icon(
                onPressed:
                    i < n - 1 ? () => _allerA(EtapeRaw.values[i + 1]) : null,
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Suivant'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _reglagesPhotosites(BuildContext context) => [
        CarteReglage(
          nom: 'Exposition',
          valeur: ecartIL(_tiers),
          curseur: (_tiers + 9).toDouble(),
          max: 18,
          divisions: 18,
          etiquetteCurseur: ecartIL(_tiers),
          aideMoins: 'Moins de lumière',
          aidePlus: 'Plus de lumière',
          onMoins: _tiers > -9 ? () => _changer(() => _tiers--) : null,
          onPlus: _tiers < 9 ? () => _changer(() => _tiers++) : null,
          onCurseur: (v) {
            final int t = v.round() - 9;
            if (t != _tiers) _changer(() => _tiers = t);
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: Text(
            'NIVEAUX DES OMBRES',
            style: TextStyle(
              color: context.spi.encreSecondaire,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
        ),
        for (final int b in _bits)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  libelleNiveaux(b),
                  style: TextStyle(color: context.spi.encre, fontSize: 12),
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 22,
                    width: double.infinity,
                    child: RawImage(
                      image: _degrades[b],
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Text(
            legendeNiveaux,
            style: TextStyle(
              color: context.spi.encreTertiaire,
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ),
      ];

  List<Widget> _reglagesBayer(BuildContext context) => [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Valeurs brutes')),
              ButtonSegment(value: true, label: Text('Filtres colorés')),
            ],
            selected: {_filtres},
            showSelectedIcon: false,
            onSelectionChanged: (v) => _changer(() => _filtres = v.first),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _SchemaBayer(),
            const SizedBox(width: 16),
            Flexible(
              child: Text(
                repartitionBayer,
                style: TextStyle(color: context.spi.encre, fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
      ];
}

/// L'extrait agrandi, pixels nets, zoom par pincement.
class _VuePixels extends StatelessWidget {
  final ui.Image? image;
  final TransformationController zoom;

  const _VuePixels({required this.image, required this.zoom});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: AspectRatio(
        aspectRatio: 1,
        child: ColoredBox(
          color: context.spi.surfaceAlt,
          child: image == null
              ? const Center(child: CircularProgressIndicator())
              : InteractiveViewer(
                  transformationController: zoom,
                  maxScale: 16,
                  child: RawImage(
                    image: image,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.none,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Motif RGGB sur 4 × 4 photosites.
class _SchemaBayer extends StatelessWidget {
  const _SchemaBayer();

  @override
  Widget build(BuildContext context) {
    const List<(String, Color)> filtres = [
      ('R', Color(0xFFD64541)),
      ('V', Color(0xFF3E9B4F)),
      ('B', Color(0xFF3D6FD1)),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int y = 0; y < 4; y++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int x = 0; x < 4; x++)
                Container(
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.all(1),
                  alignment: Alignment.center,
                  color: filtres[canalBayer(x, y)].$2,
                  child: Text(
                    filtres[canalBayer(x, y)].$1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Puces extends StatelessWidget {
  final ExtraitRaw choisi;
  final ValueChanged<ExtraitRaw> onChoix;

  const _Puces({required this.choisi, required this.onChoix});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (final ExtraitRaw e in ExtraitRaw.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(e.nom),
                selected: e == choisi,
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: e == choisi ? SpiColors.texte : context.spi.encre,
                  fontSize: 13,
                ),
                onSelected: (_) => onChoix(e),
              ),
            ),
        ],
      ),
    );
  }
}
