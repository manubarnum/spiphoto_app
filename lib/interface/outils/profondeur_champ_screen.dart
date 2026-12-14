import 'dart:math';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/prise_de_vue_screen.dart';
import 'package:spiphoto_app/interface/outils/schema_profondeur.dart';
import 'package:spiphoto_app/interface/outils/textes_exposition.dart';
import 'package:spiphoto_app/interface/outils/textes_prise_de_vue.dart'
    show OrigineReglages;
import 'package:spiphoto_app/interface/outils/textes_profondeur.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';
import 'package:spiphoto_app/service/outils/preferences_profondeur.dart';
import 'package:spiphoto_app/service/outils/profondeur_champ.dart';

/// Outil profondeur de champ : format du capteur, focale, ouverture et
/// distance de mise au point → zone nette, schéma de profil, hyperfocale.
class ProfondeurChampScreen extends StatefulWidget {
  /// Réglages de départ venus d'un autre outil (capteurs et focales) ;
  /// un format fourni ne remplace pas le format mémorisé.
  final FormatCapteur? format;

  /// Index dans les focales de [format].
  final int? focale;

  /// Index dans la table [ouvertures].
  final int? ouverture;

  const ProfondeurChampScreen({
    super.key,
    this.format,
    this.focale,
    this.ouverture,
  });

  @override
  State<ProfondeurChampScreen> createState() => _ProfondeurChampScreenState();
}

class _ProfondeurChampScreenState extends State<ProfondeurChampScreen> {
  static final int _ouvertureDeDepart = ouvertures.indexOf(8);
  static const double _distanceDeDepart = 3;

  final PreferencesProfondeur _prefs = PreferencesProfondeur.instance;

  late FormatCapteur _format = widget.format ?? _prefs.format.value;
  late int _focale = widget.focale ?? _format.focaleDeDepart;
  late int _ouverture = widget.ouverture ?? _ouvertureDeDepart;
  late double _distance = max(_distanceDeDepart, _distanceMin);

  Focale get _f => _format.focales[_focale];
  double get _distanceMin => distanceMinimale(_f);

  @override
  void initState() {
    super.initState();
    if (widget.format != null) return;
    _prefs.charger().then((_) {
      if (!mounted || _prefs.format.value == _format) return;
      setState(() {
        _format = _prefs.format.value;
        _focale = _format.focaleDeDepart;
        _bornerDistance();
      });
    });
  }

  /// La mise au point ne descend pas sous la distance minimale de la
  /// focale (téléobjectif).
  void _bornerDistance() => _distance = max(_distance, _distanceMin);

  void _changerFormat(FormatCapteur format) {
    if (format == _format) return;
    _prefs.choisirFormat(format);
    setState(() {
      // À cadrage égal : on garde la focale équivalente la plus proche.
      _focale = format.focaleEquivalenteA(_f);
      _format = format;
      _bornerDistance();
    });
  }

  void _changerFocale(int index) {
    setState(() {
      _focale = index.clamp(0, _format.focales.length - 1);
      _bornerDistance();
    });
  }

  void _changerOuverture(int index) =>
      setState(() => _ouverture = index.clamp(0, ouvertures.length - 1));

  void _changerDistance(double d) => setState(
      () => _distance = d.clamp(_distanceMin, max(distanceMaximale, d)));

  void _reinitialiser() {
    setState(() {
      _focale = _format.focaleDeDepart;
      _ouverture = _ouvertureDeDepart;
      _distance = _distanceDeDepart;
      _bornerDistance();
    });
  }

  // Curseur de distance : échelle logarithmique de la distance minimale à
  // 100 m, calé sur les crans (et la distance minimale).
  double _versCurseur(double d) =>
      log(d.clamp(_distanceMin, distanceMaximale) / _distanceMin) /
      log(distanceMaximale / _distanceMin);

  double _depuisCurseur(double v) {
    final double brute = _distanceMin * pow(distanceMaximale / _distanceMin, v);
    final List<double> candidates = [
      _distanceMin,
      ...distancesCrans.where((c) => c > _distanceMin),
    ];
    return candidates.reduce(
        (a, b) => (log(a / brute)).abs() <= (log(b / brute)).abs() ? a : b);
  }

  @override
  Widget build(BuildContext context) {
    final ZoneNette zone = zoneNette(_f, _ouverture, _distance);
    final int derniereOuverture = ouvertures.length - 1;
    // Ouverture orientée comme dans le calculateur : f/22 à gauche, f/1.4
    // à droite (vers la droite = plus ouvert = moins de profondeur).
    final int positionOuverture = derniereOuverture - _ouverture;
    final double? plusLoin = cranSuivant(_distance);
    final double? plusPres = cranPrecedent(_distance, minimum: _distanceMin) ??
        (_distance > _distanceMin * 1.0001 ? _distanceMin : null);

    return Scaffold(
      backgroundColor: context.spi.fond,
      appBar: barreOutil(
        context,
        titre: 'Profondeur de champ',
        aideReinitialiser:
            'Revenir à ${libelleFocale(_format.focales[_format.focaleDeDepart])}, f/8, 3\u00A0m',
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
                for (final FormatCapteur f in FormatCapteur.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(libelleFormat(f)),
                      selected: f == _format,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        color:
                            f == _format ? SpiColors.texte : context.spi.encre,
                        fontSize: 13,
                      ),
                      onSelected: (_) => _changerFormat(f),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: SchemaProfondeur(zone: zone),
          ),
          _Resultats(
            zone: zone,
            onHyperfocale: () => _changerDistance(zone.hyperfocale),
          ),
        ],
        reglages: [
          CarteReglage(
            nom: 'Focale',
            valeur: libelleFocale(_f),
            detail: libelleEquivalent(_f, _format),
            curseur: _focale.toDouble(),
            max: (_format.focales.length - 1).toDouble(),
            divisions: _format.focales.length - 1,
            etiquetteCurseur: libelleFocale(_f),
            aideMoins: 'Focale plus courte',
            aidePlus: 'Focale plus longue',
            onMoins: _focale > 0 ? () => _changerFocale(_focale - 1) : null,
            onPlus: _focale < _format.focales.length - 1
                ? () => _changerFocale(_focale + 1)
                : null,
            onCurseur: (v) => _changerFocale(v.round()),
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
          CarteReglage(
            nom: 'Mise au point',
            valeur: libelleDistance(_distance),
            curseur: _versCurseur(_distance),
            max: 1,
            etiquetteCurseur: libelleDistance(_distance),
            aideMoins: 'Plus près',
            aidePlus: 'Plus loin',
            onMoins: plusPres != null ? () => _changerDistance(plusPres) : null,
            onPlus: plusLoin != null ? () => _changerDistance(plusLoin) : null,
            onCurseur: (v) => _changerDistance(_depuisCurseur(v)),
          ),
          BoutonEssayerPhoto(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => PriseDeVueScreen(
                origine: OrigineReglages.profondeur,
                ouverture: _ouverture,
              ),
            )),
          ),
        ],
      ),
    );
  }
}

/// Résultats : zone nette, profondeur totale, répartition, hyperfocale.
class _Resultats extends StatelessWidget {
  final ZoneNette zone;
  final VoidCallback onHyperfocale;

  const _Resultats({required this.zone, required this.onHyperfocale});

  @override
  Widget build(BuildContext context) {
    final TextStyle petit =
        TextStyle(color: context.spi.encreSecondaire, fontSize: 12);
    final bool aLHyperfocale =
        (zone.miseAuPoint - zone.hyperfocale).abs() < 0.005;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
        child: Column(
          children: [
            Text(
              libelleZone(zone),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 2),
            Text(
              'Profondeur de champ\u00A0: ${libelleTotal(zone)} · '
              '${libelleRepartition(zone)}',
              textAlign: TextAlign.center,
              style: petit,
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Tooltip(
                  message: aideHyperfocale,
                  triggerMode: TooltipTriggerMode.tap,
                  showDuration: const Duration(seconds: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Hyperfocale\u00A0: '
                        '${libelleDistance(zone.hyperfocale)}',
                        style: TextStyle(
                          color: context.spi.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.info_outline,
                          size: 14, color: context.spi.accent),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: aLHyperfocale ? null : onHyperfocale,
                  child: Text(
                    aLHyperfocale ? '✓ Point fait' : 'Y faire le point',
                    style: TextStyle(
                      color: aLHyperfocale
                          ? context.spi.encreTertiaire
                          : context.spi.mauve,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
