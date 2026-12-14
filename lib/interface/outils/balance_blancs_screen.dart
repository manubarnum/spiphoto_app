import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_balance.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/outils/balance_blancs.dart';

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

class _BalanceBlancsScreenState extends State<BalanceBlancsScreen> {
  PhotoBalance _photo = PhotoBalance.bles;

  Lumiere _scene = Lumiere.soleil;

  /// Préréglage choisi sur l'appareil, null en réglage libre.
  Lumiere? _prereglage = Lumiere.soleil;
  double _reglageK = Lumiere.soleil.kelvin;
  double _teinte = 0;

  /// Appui long sur la photo : la photo sans dominante.
  bool _avant = false;

  /// Teinte dépliée à la main ; elle l'est d'office quand elle sert
  /// (scène au néon) ou qu'elle n'est pas neutre.
  bool _teinteOuverte = false;

  bool get _teinteUtile => _scene.teinte != 0 || _teinte != 0;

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

  void _reinitialiser() => setState(() {
        _scene = Lumiere.soleil;
        _prereglage = Lumiere.soleil;
        _reglageK = Lumiere.soleil.kelvin;
        _teinte = 0;
        _teinteOuverte = false;
      });

  @override
  Widget build(BuildContext context) {
    final Rvb m = coefficients(
      _scene.kelvin,
      _reglageK,
      teinteScene: _scene.teinte,
      teinteReglage: _teinte,
    );

    return Scaffold(
      backgroundColor: context.spi.fond,
      appBar: barreOutil(
        context,
        titre: 'Balance des blancs',
        aideReinitialiser: 'Revenir au plein soleil',
        onReinitialiser: _reinitialiser,
      ),
      body: DispositionOutil(
        apercu: [
          _Puces<PhotoBalance>(
            valeurs: PhotoBalance.values,
            choisie: _photo,
            libelle: (p) => p.nom,
            onChoix: (p) => setState(() => _photo = p),
          ),
          Padding(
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
                          _photo.asset,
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
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              'Appui long sur la photo : la photo sans dominante.',
              style: TextStyle(
                color: context.spi.encreTertiaire,
                fontSize: 11,
              ),
            ),
          ),
          _Message(
            sceneK: _scene.kelvin,
            reglageK: _reglageK,
            teinteScene: _scene.teinte,
            teinteReglage: _teinte,
          ),
        ],
        reglages: [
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
          CarteReglage(
            nom: 'Température',
            valeur: libelleKelvin(_reglageK),
            detail: _prereglage == null
                ? 'Réglage libre'
                : 'Préréglage ${nomLumiere(_prereglage!).toLowerCase()}',
            curseur: curseurDepuisKelvin(_reglageK),
            max: 1,
            etiquetteCurseur: libelleKelvin(_reglageK),
            aideMoins: 'Température plus basse',
            aidePlus: 'Température plus haute',
            onMoins: _reglageK > kelvinMin
                ? () => _changerKelvin(((_reglageK - 1) / 100).floor() * 100.0)
                : null,
            onPlus: _reglageK < kelvinMax
                ? () => _changerKelvin(((_reglageK + 1) / 100).ceil() * 100.0)
                : null,
            onCurseur: (p) => _changerKelvin(kelvinDepuisCurseur(p)),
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
              onMoins:
                  _teinte > -1 ? () => _changerTeinte(_teinte - 0.1) : null,
              onPlus: _teinte < 1 ? () => _changerTeinte(_teinte + 0.1) : null,
              onCurseur: (v) => _changerTeinte(v - 1),
            ),
        ],
      ),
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
