import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/balance_blancs_screen.dart';
import 'package:spiphoto_app/interface/outils/textes_balance.dart'
    show libelleKelvin;
import 'package:spiphoto_app/interface/outils/textes_exposition.dart'
    show ecartIL;
import 'package:spiphoto_app/interface/outils/textes_raw.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/outils/balance_blancs.dart';
import 'package:spiphoto_app/service/outils/pixels_photo_service.dart';
import 'package:spiphoto_app/service/outils/raw.dart';

/// Extraits de 256 px, affichés agrandis.
enum ExtraitRaw {
  bois('Bois', 'assets/outils/raw_bois.png', (216, 88), (88, 88)),
  vache('Vache', 'assets/outils/raw_vache.png', (120, 184), (32, 224));

  final String nom;
  final String asset;

  /// Centre (en pixels de l'extrait) de la zone où le dématriçage se
  /// trompe le plus, mesurée sur l'extrait.
  final (double, double) zoneDetails;

  /// Centre de la zone d'ombre la plus sombre, mesurée sur l'extrait.
  final (double, double) zoneOmbres;

  const ExtraitRaw(this.nom, this.asset, this.zoneDetails, this.zoneOmbres);
}

/// Pixels RVBA → image affichable.
Future<ui.Image> imageDepuis(ImageLineaire im, {double courbe = 1}) {
  final Completer<ui.Image> fini = Completer<ui.Image>();
  ui.decodeImageFromPixels(versRgba(im, force: courbe), im.largeur, im.hauteur,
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

  /// Page 3 : méthode de dématriçage ; appui long = scène d'origine.
  MethodeDematricage _methode = MethodeDematricage.bilineaire;
  bool _avant = false;

  /// Page 4 : balance appliquée, et son réglage.
  bool _balance = false;
  double _reglageK = lumiereExtraitsK;

  /// Page 5 : force de la courbe tonale, de 0 (linéaire) à 1 (sRGB).
  double _courbe = 0;

  /// Page 6 : cas (trop claire, trop sombre), fichier affiché,
  /// correction au développement en tiers d'IL (par défaut, celle qui
  /// compense la prise).
  CasRawJpeg _cas = CasRawJpeg.hautesLumieres;
  FormatFichier _format = FormatFichier.raw;
  late int _correction = -_tiersPrise(_cas);

  static int _tiersPrise(CasRawJpeg c) => switch (c) {
        CasRawJpeg.hautesLumieres => (surExpositionIl * 3).round(),
        CasRawJpeg.ombres => (sousExpositionIl * 3).round(),
      };

  /// Prises de vue de chaque cas, calculées une fois par extrait.
  final Map<CasRawJpeg, ImageLineaire> _prises = {};
  ImageLineaire get _prise =>
      _prises[_cas] ??= prise(_scene!, _tiersPrise(_cas) / 3);

  void _choisirCas(CasRawJpeg c) => _changer(() {
        _cas = c;
        _correction = -_tiersPrise(c);
        _zoomer();
      });

  /// Données brutes dématriçées de l'extrait (pages 4 et 5), calculées une
  /// fois par extrait.
  ImageLineaire? _brut;
  ImageLineaire get _brutDematrice =>
      _brut ??= dematricerBilineaire(capterBrut(_scene!));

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
      EtapeRaw.dematricage when _avant => scene,
      EtapeRaw.dematricage => switch (_methode) {
          MethodeDematricage.mosaique => mosaiqueVisible(capter(scene)),
          MethodeDematricage.voisin => dematricerVoisin(capter(scene)),
          MethodeDematricage.bilineaire => dematricerBilineaire(capter(scene)),
        },
      EtapeRaw.balance => _balance
          ? appliquerBalance(_brutDematrice, multiplicateursBalance(_reglageK))
          : _brutDematrice,
      EtapeRaw.rawJpeg => _format == FormatFichier.raw
          ? developperRaw(_prise, _correction / 3)
          : developperJpeg(_prise, _correction / 3),
      EtapeRaw.courbe => appliquerBalance(
          _brutDematrice, multiplicateursBalance(lumiereExtraitsK)),
    };
    final ui.Image im =
        await imageDepuis(vue, courbe: _etape == EtapeRaw.courbe ? _courbe : 1);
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
      _brut = null;
      _prises.clear();
    });
    _chargerExtrait(e);
    _zoomer();
  }

  void _allerA(EtapeRaw e) {
    _changer(() => _etape = e);
    _zoomer();
  }

  /// Zoom d'ouverture de chaque page : la mosaïque ne se voit qu'agrandie
  /// (page 2, au centre) ; le dématriçage, sur sa zone la plus parlante.
  void _zoomer() {
    final (double, double)? centre = switch (_etape) {
      EtapeRaw.photosites => null,
      EtapeRaw.bayer => (128, 128),
      EtapeRaw.dematricage => _extrait.zoneDetails,
      EtapeRaw.balance || EtapeRaw.courbe => null,
      EtapeRaw.rawJpeg =>
        _cas == CasRawJpeg.ombres ? _extrait.zoneOmbres : null,
    };
    if (centre == null || _cote <= 0) {
      _zoom.value = Matrix4.identity();
      return;
    }
    const double echelle = 4;
    double decalage(double c) => (_cote / 2 - echelle * c * _cote / 256)
        .clamp(-(echelle - 1) * _cote, 0.0);
    _zoom.value = Matrix4.identity()
      ..translateByDouble(decalage(centre.$1), decalage(centre.$2), 0, 1)
      ..scaleByDouble(echelle, echelle, 1, 1);
  }

  void _reinitialiser() {
    _changer(() {
      _tiers = 0;
      _filtres = false;
      _methode = MethodeDematricage.bilineaire;
      _balance = false;
      _reglageK = lumiereExtraitsK;
      _courbe = 0;
      _cas = CasRawJpeg.hautesLumieres;
      _format = FormatFichier.raw;
      _correction = -_tiersPrise(_cas);
    });
    _zoomer();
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
              return _VuePixels(
                image: _image,
                zoom: _zoom,
                onAvant: _etape == EtapeRaw.dematricage
                    ? (v) => _changer(() => _avant = v)
                    : null,
              );
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              _etape == EtapeRaw.photosites && _scene != null
                  ? '${libelleSaturation(partSatureeGris(_scene!, _il))} '
                      '(en rouge). $aideZoom'
                  : _etape == EtapeRaw.rawJpeg && _scene != null
                      ? '${legendeCas(_cas)} ${libelleEcretes(partEcretee(_prise, jpeg: _format == FormatFichier.jpeg), _format)}.'
                      : _etape == EtapeRaw.dematricage
                          ? '${legendeMethode(_methode)} $aideAvantApres'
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
            EtapeRaw.dematricage => _reglagesDematricage(context),
            EtapeRaw.balance => _reglagesBalance(context),
            EtapeRaw.courbe => _reglagesCourbe(context),
            EtapeRaw.rawJpeg => _reglagesRawJpeg(context),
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

  List<Widget> _reglagesBalance(BuildContext context) => [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Brut')),
              ButtonSegment(value: true, label: Text('Balance appliquée')),
            ],
            selected: {_balance},
            showSelectedIcon: false,
            onSelectionChanged: (v) => _changer(() => _balance = v.first),
          ),
        ),
        const SizedBox(height: 6),
        CarteReglage(
          nom: 'Réglage de l\'appareil',
          valeur: libelleKelvin(_reglageK),
          detail:
              'Lumière de la scène\u00A0: ${libelleKelvin(lumiereExtraitsK)}',
          actif: _balance,
          curseur: curseurDepuisKelvin(_reglageK),
          max: 1,
          etiquetteCurseur: libelleKelvin(_reglageK),
          aideMoins: 'Température plus basse',
          aidePlus: 'Température plus haute',
          onMoins: _reglageK > kelvinMin
              ? () => _changer(
                  () => _reglageK = ((_reglageK - 1) / 100).floor() * 100.0)
              : null,
          onPlus: _reglageK < kelvinMax
              ? () => _changer(
                  () => _reglageK = ((_reglageK + 1) / 100).ceil() * 100.0)
              : null,
          onCurseur: (p) => _changer(() => _reglageK = kelvinDepuisCurseur(p)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const BalanceBlancsScreen(),
            )),
            icon: const Icon(Icons.wb_auto_outlined),
            label: const Text(lienBalance),
          ),
        ),
      ];

  List<Widget> _reglagesRawJpeg(BuildContext context) {
    // Correction possible : de 0 jusqu'à compenser la prise.
    final int bout = -_tiersPrise(_cas);
    final int bas = bout < 0 ? bout : 0;
    final int haut = bout < 0 ? 0 : bout;
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SegmentedButton<CasRawJpeg>(
          segments: [
            for (final CasRawJpeg c in CasRawJpeg.values)
              ButtonSegment(value: c, label: Text(nomCas(c))),
          ],
          selected: {_cas},
          showSelectedIcon: false,
          onSelectionChanged: (v) => _choisirCas(v.first),
        ),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SegmentedButton<FormatFichier>(
          segments: [
            for (final FormatFichier f in FormatFichier.values)
              ButtonSegment(value: f, label: Text(nomFormat(f))),
          ],
          selected: {_format},
          showSelectedIcon: false,
          onSelectionChanged: (v) => _changer(() => _format = v.first),
        ),
      ),
      const SizedBox(height: 6),
      CarteReglage(
        nom: 'Correction au développement',
        valeur: ecartIL(_correction),
        detail: detailPrise(_tiersPrise(_cas)),
        curseur: (_correction - bas).toDouble(),
        max: (haut - bas).toDouble(),
        divisions: haut - bas,
        etiquetteCurseur: ecartIL(_correction),
        aideMoins: 'Assombrir',
        aidePlus: 'Éclaircir',
        onMoins: _correction > bas ? () => _changer(() => _correction--) : null,
        onPlus: _correction < haut ? () => _changer(() => _correction++) : null,
        onCurseur: (v) {
          final int c = v.round() + bas;
          if (c != _correction) _changer(() => _correction = c);
        },
      ),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> _reglagesCourbe(BuildContext context) => [
        CarteReglage(
          nom: 'Courbe',
          valeur: libelleCourbe(_courbe),
          detail: libelleGrisMoyen(_courbe),
          curseur: _courbe,
          max: 1,
          divisions: 20,
          etiquetteCurseur: libelleCourbe(_courbe),
          aideMoins: 'Moins de courbe',
          aidePlus: 'Plus de courbe',
          onMoins: _courbe > 0
              ? () =>
                  _changer(() => _courbe = ((_courbe * 20).round() - 1) / 20)
              : null,
          onPlus: _courbe < 1
              ? () =>
                  _changer(() => _courbe = ((_courbe * 20).round() + 1) / 20)
              : null,
          onCurseur: (v) => _changer(() => _courbe = v),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Center(child: _GraphiqueCourbe(force: _courbe)),
        ),
      ];

  List<Widget> _reglagesDematricage(BuildContext context) => [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<MethodeDematricage>(
            segments: [
              for (final MethodeDematricage m in MethodeDematricage.values)
                ButtonSegment(value: m, label: Text(nomMethode(m))),
            ],
            selected: {_methode},
            showSelectedIcon: false,
            onSelectionChanged: (v) => _changer(() => _methode = v.first),
          ),
        ),
        const SizedBox(height: 12),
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

/// La courbe tonale : valeur linéaire (abscisse) → valeur affichée
/// (ordonnée), avec la diagonale (aucune courbe) et le gris moyen.
class _GraphiqueCourbe extends StatelessWidget {
  final double force;

  const _GraphiqueCourbe({required this.force});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 160,
      child: CustomPaint(
        painter: _PeintreCourbe(
          force: force,
          trait: SpiColors.olive,
          grille: context.spi.encreTertiaire,
          fond: context.spi.surface,
        ),
      ),
    );
  }
}

class _PeintreCourbe extends CustomPainter {
  final double force;
  final Color trait;
  final Color grille;
  final Color fond;

  _PeintreCourbe({
    required this.force,
    required this.trait,
    required this.grille,
    required this.fond,
  });

  @override
  void paint(Canvas canvas, Size taille) {
    Offset point(double x, double y) =>
        Offset(x * taille.width, (1 - y) * taille.height);
    canvas.drawRect(Offset.zero & taille, Paint()..color = fond);
    final Paint fin = Paint()
      ..color = grille
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas.drawRect(Offset.zero & taille, fin);
    canvas.drawLine(point(0, 0), point(1, 1), fin);
    // Gris moyen : 18 % de la lumière.
    final double g = courbeTonale(0.18, force);
    canvas.drawLine(point(0.18, 0), point(0.18, g), fin);
    canvas.drawLine(point(0, g), point(0.18, g), fin);
    final Path chemin = Path()..moveTo(0, taille.height);
    for (int i = 1; i <= 100; i++) {
      final double x = i / 100;
      final Offset p = point(x, courbeTonale(x, force));
      chemin.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      chemin,
      Paint()
        ..color = trait
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(point(0.18, g), 4, Paint()..color = trait);
  }

  @override
  bool shouldRepaint(_PeintreCourbe ancien) =>
      ancien.force != force || ancien.trait != trait || ancien.fond != fond;
}

/// L'extrait agrandi, pixels nets, zoom par pincement.
class _VuePixels extends StatelessWidget {
  final ui.Image? image;
  final TransformationController zoom;

  /// Appui long (vrai) puis relâché (faux), si non null.
  final ValueChanged<bool>? onAvant;

  const _VuePixels({required this.image, required this.zoom, this.onAvant});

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
              : GestureDetector(
                  onLongPressStart:
                      onAvant == null ? null : (_) => onAvant!(true),
                  onLongPressEnd:
                      onAvant == null ? null : (_) => onAvant!(false),
                  onLongPressCancel:
                      onAvant == null ? null : () => onAvant!(false),
                  child: InteractiveViewer(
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
