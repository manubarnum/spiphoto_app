import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';

/// Barre d'app des outils : retour, titre, bouton de réinitialisation.
PreferredSizeWidget barreOutil(
  BuildContext context, {
  required String titre,
  required String aideReinitialiser,
  required VoidCallback onReinitialiser,
}) {
  return AppBar(
    backgroundColor: context.spi.surface,
    leading: IconButton(
      icon: const Icon(Icons.arrow_back_ios_new, size: 20),
      color: context.spi.encre,
      tooltip: 'Retour',
      onPressed: () => Navigator.of(context).pop(),
    ),
    title: Text(
      titre,
      style: TextStyle(
        color: context.spi.encre,
        fontSize: 15.0,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
      ),
    ),
    centerTitle: true,
    actions: [
      IconButton(
        icon: const Icon(Icons.restart_alt),
        color: context.spi.encre,
        tooltip: aideReinitialiser,
        onPressed: onReinitialiser,
      ),
    ],
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(1),
      child: Container(
        height: 1,
        color: SpiColors.olive.withValues(alpha: 0.4),
      ),
    ),
  );
}

/// Aperçu (illustration, résultats) au-dessus des réglages ; en paysage
/// sur un écran assez large, côte à côte, pour voir l'effet d'un réglage
/// pendant qu'on le manipule.
class DispositionOutil extends StatelessWidget {
  final List<Widget> apercu;
  final List<Widget> reglages;

  const DispositionOutil({
    super.key,
    required this.apercu,
    required this.reglages,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, contraintes) {
      final bool colonnes = contraintes.maxWidth >= 600 &&
          contraintes.maxWidth > contraintes.maxHeight;
      if (!colonnes) {
        return ListView(
          padding: const EdgeInsets.only(top: 16, bottom: 24),
          children: [...apercu, ...reglages],
        );
      }
      return SafeArea(
        top: false,
        bottom: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 12, bottom: 16),
                children: apercu,
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 16),
                children: reglages,
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Carte d'un réglage : − / nom, valeur (et détail) / + / [action], puis
/// un curseur de 0 à [max]. Sans [onMoins] ou [onPlus], le bouton est
/// désactivé ; [actif] à faux grise la valeur et fige le curseur.
class CarteReglage extends StatelessWidget {
  final String nom;
  final String valeur;

  /// Petite ligne sous la valeur (ex. focale équivalente).
  final String? detail;
  final bool actif;

  final double curseur;
  final double max;

  /// Null : curseur continu.
  final int? divisions;
  final String? etiquetteCurseur;

  final String aideMoins;
  final String aidePlus;
  final VoidCallback? onMoins;
  final VoidCallback? onPlus;
  final VoidCallback? onDebut;
  final ValueChanged<double> onCurseur;

  /// Bouton supplémentaire à droite (ex. cadenas).
  final Widget? action;

  const CarteReglage({
    super.key,
    required this.nom,
    required this.valeur,
    this.detail,
    this.actif = true,
    required this.curseur,
    required this.max,
    this.divisions,
    this.etiquetteCurseur,
    required this.aideMoins,
    required this.aidePlus,
    required this.onMoins,
    required this.onPlus,
    this.onDebut,
    required this.onCurseur,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.remove),
                  tooltip: aideMoins,
                  onPressed: actif ? onMoins : null,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        nom.toUpperCase(),
                        style: TextStyle(
                          color: context.spi.encreSecondaire,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.0,
                        ),
                      ),
                      Text(
                        valeur,
                        style: TextStyle(
                          color: actif
                              ? context.spi.encre
                              : context.spi.encreTertiaire,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      if (detail != null)
                        Text(
                          detail!,
                          style: TextStyle(
                            color: context.spi.encreTertiaire,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: aidePlus,
                  onPressed: actif ? onPlus : null,
                ),
                if (action != null) action!,
              ],
            ),
            Slider(
              value: curseur.clamp(0, max),
              max: max,
              divisions: divisions,
              activeColor: SpiColors.olive,
              inactiveColor: context.spi.surfaceElevee,
              label: etiquetteCurseur,
              onChangeStart:
                  actif && onDebut != null ? (_) => onDebut!() : null,
              onChanged: actif ? onCurseur : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton « Essayer avec l'appareil photo », en bas des réglages d'un
/// outil : ouvre la prise de vue avec ses réglages.
class BoutonEssayerPhoto extends StatelessWidget {
  final VoidCallback onPressed;

  const BoutonEssayerPhoto({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.photo_camera_outlined),
        label: const Text('Essayer avec l\'appareil photo'),
      ),
    );
  }
}
