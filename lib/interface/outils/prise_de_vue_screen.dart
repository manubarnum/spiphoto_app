import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:spiphoto_app/interface/outils/examen_photo.dart';
import 'package:spiphoto_app/interface/outils/textes_prise_de_vue.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/outils/prise_de_vue.dart';
import 'package:spiphoto_app/service/outils/simulation.dart';
import 'package:spiphoto_app/spi_colors.dart';

/// Outil Prise de vue : viseur, prise de la photo, puis (étapes suivantes)
/// simulation des réglages choisis sur la photo. L'appareil photo n'est
/// ouvert que si l'écran est affiché (pas d'autre onglet ni de page
/// par-dessus : TickerMode), l'appli au premier plan et aucune photo en
/// cours d'examen.
class PriseDeVueScreen extends StatefulWidget {
  /// Outil qui a ouvert la prise de vue avec ses réglages ; null depuis la
  /// liste des outils (départ aux réglages de la photo).
  final OrigineReglages? origine;

  /// Index des tables d'exposition.dart repris de l'outil d'origine.
  final int? ouverture;
  final int? vitesse;

  /// Écart voulu avec l'exposition de la photo (mode Libre du calculateur).
  final int ecartEnTiers;

  const PriseDeVueScreen({
    super.key,
    this.origine,
    this.ouverture,
    this.vitesse,
    this.ecartEnTiers = 0,
  });

  @override
  State<PriseDeVueScreen> createState() => _PriseDeVueScreenState();
}

class _PriseDeVueScreenState extends State<PriseDeVueScreen> {
  final PriseDeVueCamera _service = PriseDeVueCamera();
  late final AppLifecycleListener _cycle;
  bool _visible = false;
  bool _premierPlan = true;
  bool _priseEnCours = false;
  PhotoPrise? _photo;

  @override
  void initState() {
    super.initState();
    _cycle = AppLifecycleListener(
      onShow: () => _changer(premierPlan: true),
      onHide: () => _changer(premierPlan: false),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _changer(visible: TickerMode.valuesOf(context).enabled);
  }

  void _changer({bool? visible, bool? premierPlan}) {
    _visible = visible ?? _visible;
    _premierPlan = premierPlan ?? _premierPlan;
    if (_visible && _premierPlan && _photo == null) {
      _service.ouvrir();
    } else {
      _service.fermer();
    }
  }

  Future<void> _prendre() async {
    if (_priseEnCours) return;
    setState(() => _priseEnCours = true);
    try {
      final PhotoPrise photo = await _service.prendre();
      if (!mounted) return;
      setState(() => _photo = photo);
      _changer();
    } catch (e) {
      debugPrint('Prise de vue : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('La photo n\'a pas pu être prise. Réessayez.')));
      }
    } finally {
      if (mounted) setState(() => _priseEnCours = false);
    }
  }

  void _reprendre() {
    setState(() => _photo = null);
    _changer();
  }

  @override
  void dispose() {
    _cycle.dispose();
    _service.fermer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: barreOutil(
        context,
        titre: 'Prise de vue',
        aideReinitialiser: 'Reprendre une photo',
        onReinitialiser: _reprendre,
      ),
      body: SafeArea(
        child: _photo == null ? _viseur() : _examen(_photo!),
      ),
    );
  }

  // ── Viseur ────────────────────────────────────────────────────────────

  Widget _viseur() {
    return ValueListenableBuilder<EtatPriseDeVue>(
      valueListenable: _service.etat,
      builder: (context, etat, _) {
        final String? message = messageEtatPriseDeVue(etat);
        if (message != null) return _messageEtat(message, etat);
        final CameraController? controleur = _service.controleur;
        return _avecCommandes(
          image: controleur == null
              ? const Center(child: CircularProgressIndicator())
              : Center(child: CameraPreview(controleur)),
          commandes: [_declencheur(actif: controleur != null)],
        );
      },
    );
  }

  Widget _declencheur({required bool actif}) {
    final bool possible = actif && !_priseEnCours;
    return Semantics(
      button: true,
      label: 'Prendre la photo',
      child: GestureDetector(
        onTap: possible ? _prendre : null,
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: context.spi.encre, width: 4),
          ),
          padding: const EdgeInsets.all(5),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: possible
                  ? context.spi.encre
                  : context.spi.encre.withValues(alpha: 0.3),
            ),
          ),
        ),
      ),
    );
  }

  Widget _messageEtat(String message, EtatPriseDeVue etat) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.no_photography_outlined,
                size: 48, color: context.spi.encreSecondaire),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.spi.encre, fontSize: 14),
            ),
            if (etat != EtatPriseDeVue.aucuneCamera) ...[
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () {
                  _service.fermer();
                  _changer();
                },
                child: const Text('Réessayer'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Photo prise ───────────────────────────────────────────────────────

  Widget _examen(PhotoPrise photo) {
    if (photo.reglages != null) {
      return ExamenPhoto(
        photo: photo,
        reel: photo.reglages!,
        depart: departSouhaite(
          photo.reglages!,
          ouverture: widget.ouverture,
          vitesse: widget.vitesse,
          ecartEnTiers: widget.ecartEnTiers,
        ),
        origine: widget.origine,
        onReprendre: _reprendre,
      );
    }
    // Sans réglages réels, pas de simulation : la photo seule.
    return _avecCommandes(
      image: Center(child: Image.memory(photo.jpeg, fit: BoxFit.contain)),
      commandes: [
        Text(
          reglagesInconnus,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.spi.encreSecondaire, fontSize: 13),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _reprendre,
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Reprendre une photo'),
        ),
      ],
    );
  }

  // Image en haut et commandes en bas ; en paysage, commandes à droite.
  Widget _avecCommandes(
      {required Widget image, required List<Widget> commandes}) {
    final bool paysage =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final Widget panneau = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: commandes,
      ),
    );
    return Flex(
      direction: paysage ? Axis.horizontal : Axis.vertical,
      children: [
        Expanded(child: ColoredBox(color: Colors.black, child: image)),
        paysage ? SizedBox(width: 220, child: panneau) : panneau,
      ],
    );
  }
}
