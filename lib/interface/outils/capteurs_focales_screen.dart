import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_capteurs.dart';
import 'package:spiphoto_app/interface/outils/visuels_capteurs.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/outils/capteurs.dart';

/// Outil capteurs et focales : focale équivalente et angle de champ selon
/// la taille du capteur, capteurs à l'échelle, cadrage sur une photo.
class CapteursFocalesScreen extends StatefulWidget {
  const CapteursFocalesScreen({super.key});

  @override
  State<CapteursFocalesScreen> createState() => _CapteursFocalesScreenState();
}

class _CapteursFocalesScreenState extends State<CapteursFocalesScreen> {
  Capteur _capteur = Capteur.parDefaut;
  late double _focale = _capteur.focaleDeDepart;

  int get _index => _capteur.crans.indexOf(cranLePlusProche(_focale, _capteur));

  void _changerCapteur(Capteur capteur) {
    if (capteur == _capteur) return;
    setState(() {
      // À cadrage égal : la focale du nouveau capteur la plus proche de la
      // même focale équivalente.
      _focale = cranLePlusProche(
        focalePourEquivalente(focaleEquivalente(_focale, _capteur), capteur),
        capteur,
      );
      _capteur = capteur;
    });
  }

  void _changerFocale(double focale) => setState(() => _focale = focale);

  void _reinitialiser() => setState(() => _focale = _capteur.focaleDeDepart);

  @override
  Widget build(BuildContext context) {
    final List<double> crans = _capteur.crans;
    final double? plusLongue = focaleSuivante(_focale, _capteur);
    final double? plusCourte = focalePrecedente(_focale, _capteur);

    return Scaffold(
      backgroundColor: context.spi.fond,
      appBar: barreOutil(
        context,
        titre: 'Capteurs et focales',
        aideReinitialiser:
            'Revenir à ${libelleFocaleMm(_capteur.focaleDeDepart)}',
        onReinitialiser: _reinitialiser,
      ),
      body: DispositionOutil(
        apercu: [
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final Capteur c in Capteur.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(libelleCapteur(c)),
                      selected: c == _capteur,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        color:
                            c == _capteur ? SpiColors.texte : context.spi.encre,
                        fontSize: 13,
                      ),
                      onSelected: (_) => _changerCapteur(c),
                    ),
                  ),
              ],
            ),
          ),
          _Resultats(focale: _focale, capteur: _capteur),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: CapteursAEchelle(choisi: _capteur),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: CadragePhoto(choisi: _capteur),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Text(
              'Même objectif, capteurs différents\u00A0: la photo entière '
              'est le champ du plein format\u00A0; plus le capteur est '
              'petit, plus il recadre, comme une focale plus longue.',
              style: TextStyle(
                color: context.spi.encreSecondaire,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
        reglages: [
          CarteReglage(
            nom: 'Focale',
            valeur: libelleFocaleMm(_focale),
            detail: libelleEquivalente(_focale, _capteur),
            curseur: _index.toDouble(),
            max: (crans.length - 1).toDouble(),
            divisions: crans.length - 1,
            etiquetteCurseur: libelleFocaleMm(_focale),
            aideMoins: 'Focale plus courte',
            aidePlus: 'Focale plus longue',
            onMoins:
                plusCourte != null ? () => _changerFocale(plusCourte) : null,
            onPlus:
                plusLongue != null ? () => _changerFocale(plusLongue) : null,
            onCurseur: (v) => _changerFocale(crans[v.round()]),
          ),
        ],
      ),
    );
  }
}

/// Résultats : phrase d'équivalence et angles de champ.
class _Resultats extends StatelessWidget {
  final double focale;
  final Capteur capteur;

  const _Resultats({required this.focale, required this.capteur});

  @override
  Widget build(BuildContext context) {
    final AngleDeChamp angle = angleDeChamp(focale, capteur);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          children: [
            Text(
              phraseEquivalence(focale, capteur),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Angle de champ\u00A0: ${libelleAngle(angle.diagonal)} '
              'en diagonale',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.spi.accent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'horizontal ${libelleAngle(angle.horizontal)} · '
              'vertical ${libelleAngle(angle.vertical)}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.spi.encreSecondaire,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
