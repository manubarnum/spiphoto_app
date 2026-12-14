import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/profondeur_champ_screen.dart';
import 'package:spiphoto_app/interface/outils/textes_capteurs.dart';
import 'package:spiphoto_app/interface/outils/textes_exposition.dart'
    show libelleOuverture;
import 'package:spiphoto_app/interface/outils/visuels_capteurs.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/outils/capteurs.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';
import 'package:spiphoto_app/service/outils/objectifs.dart';
import 'package:spiphoto_app/service/outils/objectifs_service.dart';

/// Outil capteurs et focales : focale équivalente et angle de champ selon
/// la taille du capteur, capteurs à l'échelle, cadrage sur une photo.
class CapteursFocalesScreen extends StatefulWidget {
  const CapteursFocalesScreen({super.key});

  @override
  State<CapteursFocalesScreen> createState() => _CapteursFocalesScreenState();
}

class _CapteursFocalesScreenState extends State<CapteursFocalesScreen> {
  static final int _ouvertureDeDepart = ouvertures.indexOf(2.8);

  Capteur _capteur = Capteur.parDefaut;
  late double _focale = _capteur.focaleDeDepart;
  int _ouverture = _ouvertureDeDepart;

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

  void _changerOuverture(int index) =>
      setState(() => _ouverture = index.clamp(0, ouvertures.length - 1));

  void _reinitialiser() => setState(() {
        _focale = _capteur.focaleDeDepart;
        _ouverture = _ouvertureDeDepart;
      });

  void _ouvrirProfondeur() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ProfondeurChampScreen(
        format: formatProfondeur(_capteur),
        focale: focaleProfondeur(_focale, _capteur),
        ouverture: _ouverture,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final List<double> crans = _capteur.crans;
    final double? plusLongue = focaleSuivante(_focale, _capteur);
    final double? plusCourte = focalePrecedente(_focale, _capteur);
    final int derniereOuverture = ouvertures.length - 1;
    // Ouverture orientée comme dans le calculateur : f/22 à gauche, f/1.4
    // à droite (vers la droite = plus ouvert = plus de flou).
    final int positionOuverture = derniereOuverture - _ouverture;

    return Scaffold(
      backgroundColor: context.spi.fond,
      appBar: barreOutil(
        context,
        titre: 'Capteurs et focales',
        aideReinitialiser:
            'Revenir à ${libelleFocaleMm(_capteur.focaleDeDepart)}, f/2.8',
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
            child: SchemasCapteur(choisi: _capteur, focale: _focale),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: CadragePhoto(choisi: _capteur, focale: _focale),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Text(
              legendeCadrage(depasse: CadragePhoto.depasse(_focale, _capteur)),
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
          CarteReglage(
            nom: 'Ouverture',
            valeur: libelleOuverture(_ouverture),
            curseur: positionOuverture.toDouble(),
            max: derniereOuverture.toDouble(),
            divisions: derniereOuverture,
            etiquetteCurseur: libelleOuverture(_ouverture),
            aideMoins: 'Fermer le diaphragme',
            aidePlus: 'Ouvrir le diaphragme',
            onMoins: _ouverture < derniereOuverture
                ? () => _changerOuverture(_ouverture + 1)
                : null,
            onPlus:
                _ouverture > 0 ? () => _changerOuverture(_ouverture - 1) : null,
            onCurseur: (v) => _changerOuverture(derniereOuverture - v.round()),
          ),
          _FlouEquivalent(
            capteur: _capteur,
            ouverture: ouvertures[_ouverture],
            onProfondeur: _ouvrirProfondeur,
          ),
          const _VotreTelephone(),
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

/// Flou d'arrière-plan équivalent en plein format, et lien vers l'outil
/// profondeur de champ avec les mêmes réglages.
class _FlouEquivalent extends StatelessWidget {
  final Capteur capteur;
  final double ouverture;
  final VoidCallback onProfondeur;

  const _FlouEquivalent({
    required this.capteur,
    required this.ouverture,
    required this.onProfondeur,
  });

  @override
  Widget build(BuildContext context) {
    final String? phrase = phraseOuvertureEquivalente(ouverture, capteur);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          children: [
            Text(
              phrase ??
                  'Le plein format sert de référence\u00A0: à cadrage égal, '
                      'un plus petit capteur floute moins l\'arrière-plan.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.spi.encre,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            TextButton.icon(
              onPressed: onProfondeur,
              icon: const Icon(Icons.center_focus_strong_outlined, size: 18),
              label: Text(
                libelleLienProfondeur(capteur),
                textAlign: TextAlign.center,
              ),
              style: TextButton.styleFrom(foregroundColor: context.spi.mauve),
            ),
          ],
        ),
      ),
    );
  }
}

/// Objectifs du téléphone : focale réelle, capteur, focale équivalente.
/// Masquée si le téléphone ne donne pas l'information.
class _VotreTelephone extends StatefulWidget {
  const _VotreTelephone();

  @override
  State<_VotreTelephone> createState() => _VotreTelephoneState();
}

class _VotreTelephoneState extends State<_VotreTelephone> {
  // Lu une fois par ouverture de l'écran.
  final Future<List<ObjectifTelephone>> _objectifs = ObjectifsService.lire();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ObjectifTelephone>>(
      future: _objectifs,
      builder: (context, instantane) {
        final List<ObjectifTelephone> objectifs = instantane.data ?? const [];
        if (objectifs.isEmpty) return const SizedBox.shrink();
        return Card(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 5),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'VOTRE TÉLÉPHONE',
                  style: TextStyle(
                    color: context.spi.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Chaque objectif a son propre capteur\u00A0: sa focale '
                  'réelle ne dit rien sans lui.',
                  style: TextStyle(
                    color: context.spi.encreSecondaire,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                for (final ObjectifTelephone o in objectifs)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                natureObjectif(o),
                                style: TextStyle(
                                  color: context.spi.encre,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                detailObjectif(o),
                                style: TextStyle(
                                  color: context.spi.encreSecondaire,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          equivalentObjectif(o),
                          style: TextStyle(
                            color: context.spi.mauve,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
