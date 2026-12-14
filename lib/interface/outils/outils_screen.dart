import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/balance_blancs_screen.dart';
import 'package:spiphoto_app/interface/outils/capteur_image_screen.dart';
import 'package:spiphoto_app/interface/outils/capteurs_focales_screen.dart';
import 'package:spiphoto_app/interface/outils/calculateur_exposition_screen.dart';
import 'package:spiphoto_app/interface/outils/heure_doree_screen.dart';
import 'package:spiphoto_app/interface/outils/prise_de_vue_screen.dart';
import 'package:spiphoto_app/interface/outils/profondeur_champ_screen.dart';

/// Onglet « Outils » : outils pédagogiques de prise de vue, calculés dans
/// l'appli (ni réseau, ni compte).
class OutilsScreen extends StatelessWidget {
  const OutilsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 18, bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'OUTILS DU PHOTOGRAPHE',
                style: TextStyle(
                  color: context.spi.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Pour comprendre et préparer vos réglages',
                style: TextStyle(
                  color: context.spi.encreSecondaire,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        _CarteOutil(
          icone: Icons.exposure_outlined,
          titre: 'Calculateur d\'exposition',
          description:
              'Ouverture, vitesse, ISO\u00A0: ce que l\'on perd sur un '
              'réglage se regagne sur un autre.',
          // Ouvert dans le navigateur de l'onglet : la nav basse reste.
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const CalculateurExpositionScreen(),
          )),
        ),
        _CarteOutil(
          icone: Icons.center_focus_strong_outlined,
          titre: 'Profondeur de champ',
          description: 'La zone de netteté selon l\'ouverture, la focale et '
              'la distance, et l\'hyperfocale.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const ProfondeurChampScreen(),
          )),
        ),
        _CarteOutil(
          icone: Icons.crop_free,
          titre: 'Capteurs et focales',
          description: 'Pourquoi un 50\u00A0mm ne cadre pas pareil sur tous '
              'les boîtiers\u00A0: focale équivalente et angle de champ.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const CapteursFocalesScreen(),
          )),
        ),
        _CarteOutil(
          icone: Icons.wb_auto_outlined,
          titre: 'Balance des blancs',
          description: 'Pourquoi une photo bleuit ou vire à l\'orange\u00A0: '
              'le réglage compense la couleur de la lumière.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const BalanceBlancsScreen(),
          )),
        ),
        _CarteOutil(
          icone: Icons.grid_on,
          titre: 'Du capteur à l\'image',
          description: 'Ce que fait l\'appareil entre les photosites et la '
              'photo\u00A0: matrice de Bayer, dématriçage, RAW et JPEG.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const CapteurImageScreen(),
          )),
        ),
        _CarteOutil(
          icone: Icons.wb_twilight,
          titre: 'Heure dorée et heure bleue',
          description: 'Les plus belles lumières du jour\u00A0: quand et dans '
              'quelle direction, selon le lieu et la date.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const HeureDoreeScreen(),
          )),
        ),
        _CarteOutil(
          icone: Icons.photo_camera_outlined,
          titre: 'Prise de vue',
          description: 'Prenez une photo et voyez l\'effet de vos réglages '
              'sur l\'image\u00A0: flou, filé, grain, exposition.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const PriseDeVueScreen(),
          )),
        ),
      ],
    );
  }
}

/// Carte d'un outil ; sans [onTap], l'outil est grisé et marqué « Bientôt ».
class _CarteOutil extends StatelessWidget {
  final IconData icone;
  final String titre;
  final String description;
  final VoidCallback? onTap;

  const _CarteOutil({
    required this.icone,
    required this.titre,
    required this.description,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool actif = onTap != null;
    final Color couleurIcone =
        actif ? context.spi.mauve : context.spi.encreTertiaire;

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Opacity(
          opacity: actif ? 1 : 0.6,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: context.spi.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icone, color: couleurIcone),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titre,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: TextStyle(
                          color: context.spi.encreSecondaire,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (actif)
                  Icon(Icons.chevron_right, color: context.spi.encreTertiaire)
                else
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: context.spi.surfaceElevee,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Bientôt',
                      style: TextStyle(
                        color: context.spi.encreSecondaire,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
