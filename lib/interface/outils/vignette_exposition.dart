import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_exposition.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';

/// Vignette illustrant l'effet des réglages, dessinée (aucune image) :
/// arrière-plan plus ou moins flou (ouverture), ballon en mouvement figé ou
/// filé (vitesse), grain (ISO), et luminosité selon l'écart d'exposition
/// (mode Libre). Simple et lisible : pas d'exactitude optique.
class VignetteExposition extends StatelessWidget {
  final Exposition expo;

  /// Écart avec la référence, en tiers d'IL (0 en mode Équivalence).
  final int ecart;

  const VignetteExposition({super.key, required this.expo, this.ecart = 0});

  static const double _flouMax = 7; // sigma du flou à f/1.4

  /// Matrice de couleur pour un écart de [ecart] tiers d'IL. Multiplier
  /// par 2^écart rendrait l'image toute blanche dès +2 IL : on mélange vers
  /// le blanc (surexposition) ou on assombrit (sous-exposition) avec une
  /// courbe douce, pour que la scène reste lisible de −3 à +3 IL et au-delà.
  static List<double> _luminosite(int ecart) {
    final double k = 1 - pow(2, -0.6 * ecart.abs() / 3).toDouble();
    if (ecart >= 0) {
      final double garde = 1 - k, ajout = 255 * k;
      return [
        garde, 0, 0, 0, ajout, //
        0, garde, 0, 0, ajout,
        0, 0, garde, 0, ajout,
        0, 0, 0, 1, 0,
      ];
    }
    final double m = 1 - k;
    return [
      m, 0, 0, 0, 0, //
      0, m, 0, 0, 0,
      0, 0, m, 0, 0,
      0, 0, 0, 1, 0,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final double flou = _flouMax * pow(intensiteFlou(expo.ouverture), 1.5);
    final String profondeur = legendeProfondeur(expo.ouverture);
    final String mouvement = legendeMouvement(expo.vitesse);
    final String grain = legendeGrain(expo.iso);

    return Column(
      children: [
        Semantics(
          label: 'Illustration\u00A0: profondeur de champ $profondeur, '
              'mouvement $mouvement, grain $grain',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 96,
              width: double.infinity,
              child: ColorFiltered(
                colorFilter: ColorFilter.matrix(_luminosite(ecart)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(
                        sigmaX: flou,
                        sigmaY: flou,
                        tileMode: TileMode.clamp,
                      ),
                      child: const CustomPaint(painter: _ArrierePlan()),
                    ),
                    CustomPaint(
                      painter: _Ballon(intensiteFile(expo.vitesse)),
                    ),
                    CustomPaint(
                      painter: _Grain(intensiteGrain(expo.iso)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Row(
            children: [
              _Legende('Profondeur de champ', profondeur),
              _Legende('Mouvement', mouvement),
              _Legende('Grain', grain),
            ],
          ),
        ),
      ],
    );
  }
}

class _Legende extends StatelessWidget {
  final String nom;
  final String valeur;

  const _Legende(this.nom, this.valeur);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text.rich(
        TextSpan(
          text: '$nom\n',
          style: TextStyle(color: context.spi.encreTertiaire, fontSize: 10),
          children: [
            TextSpan(
              text: valeur,
              style: TextStyle(
                color: context.spi.encre,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Paysage d'arrière-plan : ciel, collines, arbres, guirlande lumineuse
/// (des points qui deviennent des disques flous à grande ouverture).
class _ArrierePlan extends CustomPainter {
  const _ArrierePlan();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width, h = size.height;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8EC5E8), Color(0xFFDCEFF7)],
        ).createShader(Offset.zero & size),
    );

    final Path collines = Path()
      ..moveTo(0, h * 0.55)
      ..quadraticBezierTo(w * 0.2, h * 0.35, w * 0.45, h * 0.5)
      ..quadraticBezierTo(w * 0.7, h * 0.62, w, h * 0.42)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(collines, Paint()..color = const Color(0xFF8FB07F));

    // Arbres
    for (int i = 0; i < 7; i++) {
      final double x = w * (0.06 + i * 0.15);
      final double y = h * (0.5 + (i.isEven ? 0.02 : -0.03));
      canvas.drawRect(
        Rect.fromLTWH(x - 2, y, 4, h * 0.14),
        Paint()..color = const Color(0xFF5B4632),
      );
      canvas.drawCircle(
        Offset(x, y),
        h * (i.isEven ? 0.13 : 0.1),
        Paint()
          ..color =
              i.isEven ? const Color(0xFF4E7A45) : const Color(0xFF5E8B4F),
      );
    }

    // Guirlande lumineuse
    final Paint lumiere = Paint()..color = const Color(0xFFFFF0B8);
    for (int i = 0; i < 12; i++) {
      final double x = w * (0.04 + i * 0.085);
      final double y = h * (0.24 + 0.05 * sin(i * 1.3));
      canvas.drawCircle(Offset(x, y), 2.6, lumiere);
    }

    // Sol
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.72, w, h * 0.28),
      Paint()..color = const Color(0xFFB5C98F),
    );
  }

  @override
  bool shouldRepaint(_ArrierePlan oldDelegate) => false;
}

/// Ballon roulant vers la droite, avec une traînée proportionnelle à
/// [trainee] (0 : figé, 1 : entièrement filé).
class _Ballon extends CustomPainter {
  final double trainee;

  const _Ballon(this.trainee);

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width, h = size.height;
    final double r = h * 0.15;
    final double sol = h * 0.9;
    final Offset centre = Offset(w * 0.6, sol - r);
    final double longueur = trainee * w * 0.4;

    // Ombre (nette : même plan que le ballon)
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centre.dx - longueur / 2, sol),
        width: 2 * r + longueur,
        height: r * 0.35,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );

    // Traînée : copies de plus en plus transparentes vers la gauche.
    if (longueur > 0) {
      const int copies = 14;
      for (int i = copies; i >= 1; i--) {
        final double dx = -longueur * i / copies;
        _dessiner(
            canvas, centre.translate(dx, 0), r, 0.35 * (1 - i / (copies + 1)));
      }
    }
    // Ballon : de moins en moins net quand la pose s'allonge.
    _dessiner(canvas, centre, r, 1 - 0.6 * trainee);
  }

  void _dessiner(Canvas canvas, Offset c, double r, double opacite) {
    canvas.drawCircle(c, r,
        Paint()..color = const Color(0xFFD9483B).withValues(alpha: opacite));
    final Paint bande = Paint()
      ..color = Colors.white.withValues(alpha: opacite)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.22;
    canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * 0.7), -0.9, 1.8, false, bande);
  }

  @override
  bool shouldRepaint(_Ballon old) => old.trainee != trainee;
}

/// Grain : points clairs et sombres, de plus en plus nombreux avec
/// [intensite] (discret aux ISO moyens, fort aux ISO extrêmes). Positions tirées une fois (graine fixe) : le grain ne
/// scintille pas d'un réglage à l'autre.
class _Grain extends CustomPainter {
  final double intensite;

  const _Grain(this.intensite);

  static const int _max = 3000;
  static final List<Offset> _points = () {
    final Random alea = Random(7);
    return List.generate(
        _max, (_) => Offset(alea.nextDouble(), alea.nextDouble()));
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final int n = (_max * pow(intensite, 1.6)).round();
    if (n == 0) return;
    final List<Offset> clairs = [], sombres = [];
    for (int i = 0; i < n; i++) {
      final Offset p =
          Offset(_points[i].dx * size.width, _points[i].dy * size.height);
      (i.isEven ? clairs : sombres).add(p);
    }
    final double alpha = 0.25 + 0.35 * intensite;
    canvas.drawPoints(
      ui.PointMode.points,
      clairs,
      Paint()
        ..color = Colors.white.withValues(alpha: alpha)
        ..strokeWidth = 1.6,
    );
    canvas.drawPoints(
      ui.PointMode.points,
      sombres,
      Paint()
        ..color = Colors.black.withValues(alpha: alpha)
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(_Grain old) => old.intensite != intensite;
}
