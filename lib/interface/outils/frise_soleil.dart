import 'dart:math';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/service/outils/soleil.dart';

/// Couleurs des lumières, identiques en clair et en sombre.
class CouleursLumiere {
  static const Color nuit = Color(0xFF1B2238);
  static const Color bleue = Color(0xFF3F64A8);
  static const Color doree = Color(0xFFE2A33B);
  static const Color jour = Color(0xFFBFD8EA);
}

/// Lumière selon la hauteur du soleil (degrés).
Color couleurLumiere(double hauteur) {
  if (hauteur >= hauteurDoreeHaut) return CouleursLumiere.jour;
  if (hauteur >= hauteurDoreeBas) return CouleursLumiere.doree;
  if (hauteur >= hauteurBleueBas) return CouleursLumiere.bleue;
  return CouleursLumiere.nuit;
}

/// Frise de la journée de 0 h à 24 h (heure du téléphone) : nuit, heure
/// bleue, heure dorée et jour, courbe de la hauteur du soleil, lever,
/// coucher et heure actuelle si c'est aujourd'hui.
class FriseSoleil extends StatelessWidget {
  final DateTime jour;
  final double latitude;
  final double longitude;
  final CreneauxLumiere creneaux;
  final DateTime? maintenant;

  const FriseSoleil({
    super.key,
    required this.jour,
    required this.latitude,
    required this.longitude,
    required this.creneaux,
    this.maintenant,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Frise de la journée\u00A0: nuit, heure bleue, heure dorée et '
          'jour',
      child: SizedBox(
        height: 104,
        width: double.infinity,
        child: CustomPaint(
          painter: _PeintreFrise(
            jour: DateTime(jour.year, jour.month, jour.day),
            latitude: latitude,
            longitude: longitude,
            creneaux: creneaux,
            maintenant: maintenant,
            encre: context.spi.encreSecondaire,
            accent: context.spi.accent,
          ),
        ),
      ),
    );
  }
}

class _PeintreFrise extends CustomPainter {
  final DateTime jour;
  final double latitude;
  final double longitude;
  final CreneauxLumiere creneaux;
  final DateTime? maintenant;
  final Color encre;
  final Color accent;

  _PeintreFrise({
    required this.jour,
    required this.latitude,
    required this.longitude,
    required this.creneaux,
    required this.maintenant,
    required this.encre,
    required this.accent,
  });

  static const int _pasMinutes = 5;

  @override
  void paint(Canvas canvas, Size size) {
    const double haut = 4;
    const double hauteurBande = 64;
    final double largeur = size.width;
    final DateTime fin = DateTime(jour.year, jour.month, jour.day + 1);
    // Une journée peut durer 23 ou 25 h (changement d'heure).
    final int minutesJour = fin.difference(jour).inMinutes;

    double x(DateTime t) =>
        (t.difference(jour).inSeconds / 60 / minutesJour * largeur)
            .clamp(0, largeur);

    final RRect cadre = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, haut, largeur, hauteurBande),
        const Radius.circular(8));
    canvas.save();
    canvas.clipRRect(cadre);

    // Bandes de lumière, tranche par tranche, et courbe de hauteur.
    final List<Offset> courbe = [];
    for (int m = 0; m < minutesJour; m += _pasMinutes) {
      final DateTime t = jour.add(Duration(minutes: m));
      final double h = positionSoleil(
              t.add(const Duration(minutes: _pasMinutes ~/ 2)),
              latitude,
              longitude)
          .hauteur;
      final double x0 = m / minutesJour * largeur;
      final double x1 = (m + _pasMinutes) / minutesJour * largeur;
      canvas.drawRect(Rect.fromLTRB(x0, haut, x1 + 0.5, haut + hauteurBande),
          Paint()..color = couleurLumiere(h));
      courbe.add(Offset(
          (x0 + x1) / 2, haut + hauteurBande / 2 - h / 90 * hauteurBande / 2));
    }

    // Ligne d'horizon et courbe du soleil.
    canvas.drawLine(
        Offset(0, haut + hauteurBande / 2),
        Offset(largeur, haut + hauteurBande / 2),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35)
          ..strokeWidth = 1);
    canvas.drawPoints(
        PointMode.polygon,
        courbe,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.8)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round);
    canvas.restore();

    // Lever et coucher : soleil posé sur l'horizon.
    for (final DateTime? t in [creneaux.lever, creneaux.coucher]) {
      if (t == null || t.isBefore(jour) || !t.isBefore(fin)) continue;
      final Offset c = Offset(x(t), haut + hauteurBande / 2);
      canvas.drawCircle(c, 6, Paint()..color = const Color(0xFFFFD36B));
      canvas.drawCircle(
          c,
          6,
          Paint()
            ..color = Colors.black.withValues(alpha: 0.4)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1);
    }

    // Heure actuelle.
    final DateTime? n = maintenant;
    if (n != null && !n.isBefore(jour) && n.isBefore(fin)) {
      final double xn = x(n);
      canvas.drawLine(
          Offset(xn, haut - 2),
          Offset(xn, haut + hauteurBande + 2),
          Paint()
            ..color = accent
            ..strokeWidth = 2);
    }

    // Graduations : 0 h, 3 h, …, 24 h.
    final TextStyle style = TextStyle(color: encre, fontSize: 10);
    for (int h = 0; h <= 24; h += 3) {
      final double xh = x(DateTime(jour.year, jour.month, jour.day, h));
      canvas.drawLine(
          Offset(xh, haut + hauteurBande),
          Offset(xh, haut + hauteurBande + 4),
          Paint()
            ..color = encre
            ..strokeWidth = 1);
      final TextPainter tp = TextPainter(
        text: TextSpan(text: '$h\u00A0h', style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final double gauche =
          (xh - tp.width / 2).clamp(0, largeur - tp.width).toDouble();
      tp.paint(canvas, Offset(gauche, haut + hauteurBande + 6));
    }
  }

  @override
  bool shouldRepaint(_PeintreFrise ancien) =>
      ancien.jour != jour ||
      ancien.latitude != latitude ||
      ancien.longitude != longitude ||
      ancien.maintenant != maintenant ||
      ancien.encre != encre ||
      ancien.accent != accent;
}

/// Petite boussole fixe : nord en haut, flèche vers l'[azimut] (degrés).
class FlecheDirection extends StatelessWidget {
  final double azimut;
  final double taille;

  const FlecheDirection({super.key, required this.azimut, this.taille = 44});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: taille,
      height: taille,
      child: CustomPaint(
        painter: _PeintreFleche(
          azimut: azimut,
          cadran: context.spi.encreTertiaire,
          nord: context.spi.encreSecondaire,
        ),
      ),
    );
  }
}

class _PeintreFleche extends CustomPainter {
  final double azimut;
  final Color cadran;
  final Color nord;

  _PeintreFleche(
      {required this.azimut, required this.cadran, required this.nord});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2 - 1;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = cadran
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);

    final TextPainter n = TextPainter(
      text: TextSpan(
          text: 'N',
          style:
              TextStyle(color: nord, fontSize: 9, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    n.paint(canvas, Offset(c.dx - n.width / 2, c.dy - r + 1));

    // Flèche du centre vers l'azimut (0 = haut, sens horaire).
    final double a = azimut * pi / 180;
    final Offset dir = Offset(sin(a), -cos(a));
    final Offset pointe = c + dir * (r - 3);
    final Offset queue = c - dir * (r * 0.45);
    final Paint p = Paint()
      ..color = CouleursLumiere.doree
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(queue, pointe, p);
    final Offset normale = Offset(-dir.dy, dir.dx);
    final Path tete = Path()
      ..moveTo(pointe.dx, pointe.dy)
      ..lineTo((pointe - dir * 7 + normale * 4.5).dx,
          (pointe - dir * 7 + normale * 4.5).dy)
      ..lineTo((pointe - dir * 7 - normale * 4.5).dx,
          (pointe - dir * 7 - normale * 4.5).dy)
      ..close();
    canvas.drawPath(tete, Paint()..color = CouleursLumiere.doree);
  }

  @override
  bool shouldRepaint(_PeintreFleche ancien) =>
      ancien.azimut != azimut || ancien.cadran != cadran || ancien.nord != nord;
}
