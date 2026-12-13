import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/interface/outils/textes_exposition.dart';
import 'package:spiphoto_app/interface/outils/textes_prise_de_vue.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/galerie_service.dart';
import 'package:spiphoto_app/service/outils/atelier_simulation.dart';
import 'package:spiphoto_app/service/outils/detourage.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';
import 'package:spiphoto_app/service/outils/prise_de_vue.dart';
import 'package:spiphoto_app/service/outils/simulation.dart';
import 'package:spiphoto_app/service/share_service.dart';
import 'package:spiphoto_app/spi_colors.dart';

/// Photo prise et simulation des réglages choisis : avant / après, les
/// trois réglages (au départ ceux de la photo), puis enregistrement ou
/// partage de la simulation.
class ExamenPhoto extends StatefulWidget {
  final PhotoPrise photo;
  final ReglagesPhoto reel;

  /// Réglages de départ (ceux de la photo, ou repris d'un autre outil).
  final Exposition depart;
  final OrigineReglages? origine;
  final VoidCallback onReprendre;

  const ExamenPhoto({
    super.key,
    required this.photo,
    required this.reel,
    required this.depart,
    this.origine,
    required this.onReprendre,
  });

  @override
  State<ExamenPhoto> createState() => _ExamenPhotoState();
}

class _ExamenPhotoState extends State<ExamenPhoto> {
  late final AtelierSimulation _atelier =
      AtelierSimulation(jpeg: widget.photo.jpeg, rafale: widget.photo.rafale);
  late Exposition _choisie = widget.depart;
  Uint8List? _apercu;
  bool _avant = false;
  bool _calcul = false;
  bool _aRefaire = false;
  bool _export = false;
  EtatDetourage? _detourage;

  ParametresSimulation get _parametres =>
      parametresSimulation(widget.reel, _choisie);

  @override
  void initState() {
    super.initState();
    _atelier.detourage().then((d) {
      if (mounted) setState(() => _detourage = d.etat);
    });
    _rendre();
  }

  // Un seul calcul à la fois ; un réglage changé pendant le calcul en
  // relance un, avec les derniers réglages.
  Future<void> _rendre() async {
    if (_calcul) {
      _aRefaire = true;
      return;
    }
    setState(() => _calcul = true);
    do {
      _aRefaire = false;
      try {
        final Uint8List image = await _atelier.apercu(_parametres);
        if (!mounted) return;
        setState(() => _apercu = image);
      } catch (e) {
        debugPrint('Simulation : $e');
      }
    } while (_aRefaire && mounted);
    if (mounted) setState(() => _calcul = false);
  }

  void _changer(Exposition e) {
    if (e == _choisie) return;
    setState(() => _choisie = e);
    _rendre();
  }

  Future<Uint8List?> _pleineDefinition() async {
    setState(() => _export = true);
    try {
      return await _atelier.pleineDefinition(_parametres);
    } catch (e) {
      debugPrint('Simulation, pleine définition : $e');
      return null;
    } finally {
      if (mounted) setState(() => _export = false);
    }
  }

  Future<void> _enregistrer() async {
    final ScaffoldMessengerState messager = ScaffoldMessenger.of(context);
    final Uint8List? jpeg = await _pleineDefinition();
    final ResultatEnregistrement resultat = jpeg == null
        ? ResultatEnregistrement.echec
        : await GalerieService.enregistrer(
            jpeg, GalerieService.nomFichier(DateTime.now()));
    messager
        .showSnackBar(SnackBar(content: Text(messageEnregistrement(resultat))));
  }

  Future<void> _partager() async {
    final ScaffoldMessengerState messager = ScaffoldMessenger.of(context);
    final Uint8List? jpeg = await _pleineDefinition();
    try {
      if (jpeg == null) throw StateError('Simulation impossible');
      await ShareService().partagerOctets(
        jpeg,
        GalerieService.nomFichier(DateTime.now()),
        legende: legendePartage(_choisie),
      );
    } catch (e) {
      debugPrint('Partage de la simulation : $e');
      messager.showSnackBar(const SnackBar(
          content: Text('Le partage n\'a pas pu se faire. Réessayez.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ParametresSimulation p = _parametres;
    final List<String> remarques = remarquesSimulation(p,
        reel: widget.reel,
        choisie: _choisie,
        images: _atelier.imagesUtilisables(p),
        detourage: _detourage);
    return DispositionOutil(
      apercu: [_image(), _choixAvantApres()],
      reglages: [
        for (final r in Reglage.values) _carte(r),
        if (widget.origine != null) _ligneTexte(texteOrigine(widget.origine!)),
        _ligneTexte(libelleEcartPhoto(p.ecartEnTiers),
            couleur: context.spi.encre, gras: true),
        for (final remarque in remarques) _ligneTexte(remarque),
        const SizedBox(height: 8),
        _boutons(),
      ],
    );
  }

  Widget _image() {
    final Uint8List image =
        _avant || _apercu == null ? widget.photo.jpeg : _apercu!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image.memory(image, fit: BoxFit.contain, gaplessPlayback: true),
            Positioned(
              left: 8,
              top: 8,
              child: _badge(_avant ? 'PHOTO' : 'SIMULATION'),
            ),
            if (_calcul && !_avant)
              const Positioned(
                right: 10,
                top: 10,
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String texte) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          texte,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
          ),
        ),
      ),
    );
  }

  Widget _choixAvantApres() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Column(
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Photo')),
              ButtonSegment(value: false, label: Text('Simulation')),
            ],
            selected: {_avant},
            onSelectionChanged: (choix) => setState(() => _avant = choix.first),
          ),
          const SizedBox(height: 6),
          Text(
            'Photo prise à ${libelleReglagesPhoto(widget.reel)}',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.spi.encreSecondaire, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // Curseur orienté selon la lumière, comme le calculateur : vers la
  // droite = plus de lumière (ouverture inversée). Pas d'un tiers d'IL.
  Widget _carte(Reglage r) {
    final int index = _choisie.index(r);
    final int dernier = r.nombreDeCrans - 1;
    int versIndex(int position) => r.sens > 0 ? position : dernier - position;
    final int position = versIndex(index);
    final String nom = nomReglage(r);
    return CarteReglage(
      nom: nom,
      valeur: libelleReglage(r, index),
      curseur: position.toDouble(),
      max: dernier.toDouble(),
      divisions: dernier,
      etiquetteCurseur: libelleReglage(r, index),
      aideMoins: 'Moins de lumière : $nom',
      aidePlus: 'Plus de lumière : $nom',
      onMoins: position > 0
          ? () => _changer(_choisie.avec(r, versIndex(position - 1)))
          : null,
      onPlus: position < dernier
          ? () => _changer(_choisie.avec(r, versIndex(position + 1)))
          : null,
      onCurseur: (v) => _changer(_choisie.avec(r, versIndex(v.round()))),
    );
  }

  Widget _ligneTexte(String texte, {Color? couleur, bool gras = false}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Text(
        texte,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: couleur ?? context.spi.encreSecondaire,
          fontSize: gras ? 14 : 12,
          fontWeight: gras ? FontWeight.w700 : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _boutons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: _export ? null : _enregistrer,
            icon: _export
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_alt),
            label: const Text('Enregistrer'),
          ),
          OutlinedButton.icon(
            onPressed: _export ? null : _partager,
            icon: const Icon(Icons.share_outlined),
            label: const Text('Partager'),
          ),
          OutlinedButton.icon(
            onPressed: widget.onReprendre,
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Reprendre'),
          ),
        ],
      ),
    );
  }
}
