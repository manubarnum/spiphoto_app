import 'dart:async';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/boussole_directe.dart';
import 'package:spiphoto_app/interface/outils/choix_lieu.dart';
import 'package:spiphoto_app/interface/outils/frise_soleil.dart';
import 'package:spiphoto_app/interface/outils/textes_soleil.dart';
import 'package:spiphoto_app/interface/outils/widgets_outils.dart';
import 'package:spiphoto_app/service/outils/lieux.dart';
import 'package:spiphoto_app/service/outils/lieux_service.dart';
import 'package:spiphoto_app/service/outils/soleil.dart';

/// Outil heure dorée et heure bleue : pour un lieu et une date, créneaux
/// de lumière du matin et du soir, lever et coucher, direction du soleil.
class HeureDoreeScreen extends StatefulWidget {
  const HeureDoreeScreen({super.key});

  @override
  State<HeureDoreeScreen> createState() => _HeureDoreeScreenState();
}

class _HeureDoreeScreenState extends State<HeureDoreeScreen> {
  final LieuxService _lieux = LieuxService.instance;

  late DateTime _jour = _aujourdhui();
  DateTime _maintenant = DateTime.now();
  Timer? _horloge;

  static DateTime _aujourdhui() {
    final DateTime n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  bool get _estAujourdhui => _jour == _aujourdhui();

  @override
  void initState() {
    super.initState();
    _lieux.charger().then((_) {
      if (mounted) setState(() {});
    });
    // Repère de l'heure actuelle sur la frise.
    _horloge = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _maintenant = DateTime.now());
    });
  }

  @override
  void dispose() {
    _horloge?.cancel();
    super.dispose();
  }

  void _changerJour(int ecart) => setState(
      () => _jour = DateTime(_jour.year, _jour.month, _jour.day + ecart));

  void _revenirAujourdhui() => setState(() {
        _jour = _aujourdhui();
        _maintenant = DateTime.now();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: barreOutil(
        context,
        titre: 'Heure dorée et heure bleue',
        aideReinitialiser: 'Revenir à aujourd\'hui',
        onReinitialiser: _revenirAujourdhui,
      ),
      body: ValueListenableBuilder<Lieu>(
        valueListenable: _lieux.courant,
        builder: (context, lieu, _) {
          final CreneauxLumiere c =
              creneaux(_jour, lieu.latitude, lieu.longitude);
          return DispositionOutil(
            apercu: [
              _CarteLieuDate(
                lieu: lieu,
                libelleJour: libelleDate(_jour, _maintenant),
                estAujourdhui: _estAujourdhui,
                onLieu: () => choisirLieu(context),
                onVeille: () => _changerJour(-1),
                onLendemain: () => _changerJour(1),
                onAujourdhui: _revenirAujourdhui,
              ),
              _CarteFrise(
                jour: _jour,
                lieu: lieu,
                creneaux: c,
                maintenant: _estAujourdhui ? _maintenant : null,
              ),
            ],
            reglages: [
              _CarteMoment(
                titre: 'Matin',
                lignes: [
                  _LigneCreneau(
                      nom: 'Heure bleue',
                      couleur: CouleursLumiere.bleue,
                      creneau: c.bleueMatin),
                  _LigneCreneau(
                      nom: 'Heure dorée',
                      couleur: CouleursLumiere.doree,
                      creneau: c.doreeMatin),
                  _LigneSoleil(
                      nom: 'Lever',
                      instant: c.lever,
                      azimut: c.azimutLever,
                      absent: soleilSansLeverNiCoucher(c)),
                ],
              ),
              _CarteMoment(
                titre: 'Soir',
                lignes: [
                  _LigneCreneau(
                      nom: 'Heure dorée',
                      couleur: CouleursLumiere.doree,
                      creneau: c.doreeSoir),
                  _LigneSoleil(
                      nom: 'Coucher',
                      instant: c.coucher,
                      azimut: c.azimutCoucher,
                      absent: soleilSansLeverNiCoucher(c)),
                  _LigneCreneau(
                      nom: 'Heure bleue',
                      couleur: CouleursLumiere.bleue,
                      creneau: c.bleueSoir),
                ],
              ),
              // En bas : les horaires d'abord, la boussole ensuite.
              BoussoleDirecte(
                azimutLever: c.azimutLever,
                azimutCoucher: c.azimutCoucher,
                // L'après-midi (ou un autre jour : le lever d'abord).
                coucherAuDepart:
                    _estAujourdhui && _maintenant.isAfter(c.midiSolaire),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Lieu (avec enregistrement) et date (veille, lendemain, aujourd'hui).
class _CarteLieuDate extends StatelessWidget {
  final Lieu lieu;
  final String libelleJour;
  final bool estAujourdhui;
  final VoidCallback onLieu;
  final VoidCallback onVeille;
  final VoidCallback onLendemain;
  final VoidCallback onAujourdhui;

  const _CarteLieuDate({
    required this.lieu,
    required this.libelleJour,
    required this.estAujourdhui,
    required this.onLieu,
    required this.onVeille,
    required this.onLendemain,
    required this.onAujourdhui,
  });

  @override
  Widget build(BuildContext context) {
    final LieuxService service = LieuxService.instance;
    final String detail = detailLieu(lieu);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 5),
      child: Column(
        children: [
          InkWell(
            onTap: onLieu,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 4, 6),
              child: Row(
                children: [
                  Icon(
                      lieu.estPosition
                          ? Icons.my_location
                          : Icons.place_outlined,
                      color: context.spi.mauve),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(libelleLieu(lieu),
                            style: Theme.of(context).textTheme.titleMedium),
                        if (detail.isNotEmpty)
                          Text(detail,
                              style: TextStyle(
                                  color: context.spi.encreSecondaire,
                                  fontSize: 12)),
                      ],
                    ),
                  ),
                  if (!lieu.estPosition)
                    ValueListenableBuilder<List<Lieu>>(
                      valueListenable: service.enregistres,
                      builder: (context, lieux, _) {
                        final bool enregistre = lieux.contains(lieu);
                        return IconButton(
                          icon:
                              Icon(enregistre ? Icons.star : Icons.star_border),
                          color: enregistre
                              ? CouleursLumiere.doree
                              : context.spi.encreTertiaire,
                          tooltip: enregistre
                              ? 'Retirer des lieux enregistrés'
                              : 'Enregistrer ce lieu',
                          onPressed: () => enregistre
                              ? service.retirer(lieu)
                              : service.enregistrer(lieu),
                        );
                      },
                    ),
                  Text('Changer',
                      style: TextStyle(
                          color: context.spi.mauve,
                          fontWeight: FontWeight.w600)),
                  Icon(Icons.chevron_right, color: context.spi.mauve),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: context.spi.surfaceElevee),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Jour précédent',
                color: context.spi.encre,
                onPressed: onVeille,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(libelleJour,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: context.spi.encre,
                            fontWeight: FontWeight.w600)),
                    if (!estAujourdhui)
                      GestureDetector(
                        onTap: onAujourdhui,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('Revenir à aujourd\'hui',
                              style: TextStyle(
                                  color: context.spi.mauve, fontSize: 12)),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Jour suivant',
                color: context.spi.encre,
                onPressed: onLendemain,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Frise de la journée, légende et, au besoin, avertissement de fuseau.
class _CarteFrise extends StatelessWidget {
  final DateTime jour;
  final Lieu lieu;
  final CreneauxLumiere creneaux;
  final DateTime? maintenant;

  const _CarteFrise({
    required this.jour,
    required this.lieu,
    required this.creneaux,
    required this.maintenant,
  });

  @override
  Widget build(BuildContext context) {
    final TextStyle petit =
        TextStyle(color: context.spi.encreSecondaire, fontSize: 12);
    Widget pastille(Color couleur, String texte) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                  color: couleur, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 4),
            Text(texte, style: petit),
          ],
        );

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          children: [
            FriseSoleil(
              jour: jour,
              latitude: lieu.latitude,
              longitude: lieu.longitude,
              creneaux: creneaux,
              maintenant: maintenant,
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                pastille(CouleursLumiere.bleue, 'Heure bleue'),
                pastille(CouleursLumiere.doree, 'Heure dorée'),
                Tooltip(
                  message: aideLumieres,
                  triggerMode: TooltipTriggerMode.tap,
                  showDuration: const Duration(seconds: 8),
                  child: Icon(Icons.info_outline,
                      size: 16, color: context.spi.accent),
                ),
              ],
            ),
            if (fuseauDouteux(lieu, jour,
                DateTime(jour.year, jour.month, jour.day, 12).timeZoneOffset))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(Icons.schedule, size: 16, color: context.spi.accent),
                    const SizedBox(width: 6),
                    Expanded(child: Text(avertissementFuseau, style: petit)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Carte du matin ou du soir.
class _CarteMoment extends StatelessWidget {
  final String titre;
  final List<Widget> lignes;

  const _CarteMoment({required this.titre, required this.lignes});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titre.toUpperCase(),
              style: TextStyle(
                color: context.spi.encreSecondaire,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 4),
            ...lignes,
          ],
        ),
      ),
    );
  }
}

/// « Heure dorée  7 h 23 – 8 h 43  1 h 20 », ou « pas ce jour-là ».
class _LigneCreneau extends StatelessWidget {
  final String nom;
  final Color couleur;
  final Creneau? creneau;

  const _LigneCreneau(
      {required this.nom, required this.couleur, required this.creneau});

  @override
  Widget build(BuildContext context) {
    final Creneau? c = creneau;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 34,
            decoration: BoxDecoration(
                color: couleur, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom,
                    style: TextStyle(
                        color: context.spi.encreSecondaire, fontSize: 12)),
                Text(
                  c == null ? 'Pas ce jour-là' : libelleCreneau(c),
                  style: TextStyle(
                    color: c == null
                        ? context.spi.encreTertiaire
                        : context.spi.encre,
                    fontSize: c == null ? 14 : 17,
                    fontWeight: c == null ? FontWeight.w400 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (c != null)
            Text(libelleDuree(c.duree),
                style: TextStyle(
                    color: context.spi.encreSecondaire, fontSize: 13)),
        ],
      ),
    );
  }
}

/// « Lever  8 h 48  ↗ 127° SE », ou message des régions polaires.
class _LigneSoleil extends StatelessWidget {
  final String nom;
  final DateTime? instant;
  final double? azimut;
  final String absent;

  const _LigneSoleil({
    required this.nom,
    required this.instant,
    required this.azimut,
    required this.absent,
  });

  @override
  Widget build(BuildContext context) {
    final DateTime? t = instant;
    final double? a = azimut;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const SizedBox(
            width: 6,
            child: Icon(Icons.circle, size: 6, color: Color(0xFFFFD36B)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom,
                    style: TextStyle(
                        color: context.spi.encreSecondaire, fontSize: 12)),
                Text(
                  t == null ? absent : libelleHeure(t),
                  style: TextStyle(
                    color: t == null
                        ? context.spi.encreTertiaire
                        : context.spi.encre,
                    fontSize: t == null ? 14 : 17,
                    fontWeight: t == null ? FontWeight.w400 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (t != null && a != null) ...[
            Semantics(
              label: 'Direction du soleil\u00A0: ${libelleCap(a)}',
              child: FlecheDirection(azimut: a, taille: 40),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 64,
              child: Text(libelleCap(a),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      color: context.spi.encre,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      ),
    );
  }
}
