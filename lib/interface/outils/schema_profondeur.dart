import 'dart:math';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_profondeur.dart';
import 'package:spiphoto_app/service/outils/profondeur_champ.dart';

/// Schéma de profil : l'appareil à gauche, une échelle des distances
/// (logarithmique, ∞ au bout), la zone nette en surbrillance, le sujet sur
/// le plan de mise au point et l'hyperfocale (H).
class SchemaProfondeur extends StatelessWidget {
  final ZoneNette zone;

  const SchemaProfondeur({super.key, required this.zone});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Schéma : ${libelleZone(zone)}, mise au point à '
          '${libelleDistance(zone.miseAuPoint)}',
      child: Container(
        height: 112,
        decoration: BoxDecoration(
          color: context.spi.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: CustomPaint(
          painter: _SchemaPainter(
            zone: zone,
            trait: context.spi.encreTertiaire,
            texte: context.spi.encreSecondaire,
            sujet: context.spi.encre,
            miseAuPoint: context.spi.mauve,
            hyperfocale: context.spi.accent,
          ),
        ),
      ),
    );
  }
}

class _SchemaPainter extends CustomPainter {
  // Échelle : de 20 cm à 150 m, puis une marge pour l'infini.
  static const double _min = 0.2;
  static const double _max = 150;
  static const List<double> _graduations = [0.5, 1, 2, 5, 10, 20, 50];

  final ZoneNette zone;
  final Color trait;
  final Color texte;
  final Color sujet;
  final Color miseAuPoint;
  final Color hyperfocale;

  _SchemaPainter({
    required this.zone,
    required this.trait,
    required this.texte,
    required this.sujet,
    required this.miseAuPoint,
    required this.hyperfocale,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double gauche = 48;
    final double droite = size.width - 16;
    final double finEchelle = droite - 22; // au-delà : l'infini
    final double axe = size.height * 0.66;

    double x(double d) {
      if (d.isInfinite || d > _max) return droite;
      final double t = log(max(d, _min) / _min) / log(_max / _min);
      return gauche + t * (finEchelle - gauche);
    }

    // Zone nette
    final Rect zoneRect =
        Rect.fromLTRB(x(zone.proche), axe - 34, x(zone.lointain), axe);
    canvas.drawRRect(
      RRect.fromRectAndRadius(zoneRect, const Radius.circular(4)),
      Paint()..color = SpiColors.olive.withValues(alpha: 0.35),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(zoneRect, const Radius.circular(4)),
      Paint()
        ..color = SpiColors.olive
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Axe et graduations
    final Paint p = Paint()
      ..color = trait
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(gauche, axe), Offset(droite, axe), p);
    for (final d in _graduations) {
      canvas.drawLine(Offset(x(d), axe), Offset(x(d), axe + 4), p);
      _texte(canvas, libelleDistance(d), Offset(x(d), axe + 6), texte, 9);
    }
    _texte(canvas, '∞', Offset(droite, axe + 4), texte, 13);

    // Appareil photo
    final Paint boitier = Paint()..color = sujet;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(10, axe - 26, 26, 18), const Radius.circular(3)),
      boitier,
    );
    canvas.drawRect(Rect.fromLTWH(36, axe - 23, 8, 12), boitier);
    canvas.drawRect(Rect.fromLTWH(15, axe - 30, 8, 4), boitier);

    // Hyperfocale (repère sous l'axe), si elle est dans l'échelle
    if (zone.hyperfocale <= _max) {
      final double xh = x(zone.hyperfocale);
      final Path triangle = Path()
        ..moveTo(xh, axe + 18)
        ..lineTo(xh - 4, axe + 25)
        ..lineTo(xh + 4, axe + 25)
        ..close();
      canvas.drawPath(triangle, Paint()..color = hyperfocale);
      _texte(canvas, 'H', Offset(xh, axe + 25), hyperfocale, 10, gras: true);
    }

    // Plan de mise au point et sujet
    final double xs = x(zone.miseAuPoint);
    canvas.drawLine(
      Offset(xs, 8),
      Offset(xs, axe),
      Paint()
        ..color = miseAuPoint
        ..strokeWidth = 1.5,
    );
    final Paint silhouette = Paint()..color = miseAuPoint;
    canvas.drawCircle(Offset(xs, axe - 27), 4, silhouette);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(xs, axe - 13), width: 8, height: 18),
          const Radius.circular(3)),
      silhouette,
    );
  }

  /// Texte centré horizontalement sur [haut].
  void _texte(
      Canvas canvas, String s, Offset haut, Color couleur, double taille,
      {bool gras = false}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: couleur,
          fontSize: taille,
          fontWeight: gras ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(haut.dx - tp.width / 2, haut.dy));
  }

  @override
  bool shouldRepaint(_SchemaPainter old) =>
      old.zone.proche != zone.proche ||
      old.zone.lointain != zone.lointain ||
      old.zone.miseAuPoint != zone.miseAuPoint ||
      old.zone.hyperfocale != zone.hyperfocale ||
      old.trait != trait ||
      old.texte != texte;
}
