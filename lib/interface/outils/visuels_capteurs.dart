import 'dart:math';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_capteurs.dart';
import 'package:spiphoto_app/service/outils/capteurs.dart';

/// Les capteurs à l'échelle, centrés sur l'axe de l'objectif : le capteur
/// choisi est rempli, les autres en contour.
class CapteursAEchelle extends StatelessWidget {
  final Capteur choisi;

  const CapteursAEchelle({super.key, required this.choisi});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Capteurs à l\'échelle : ${libelleCapteur(choisi)}, '
          '${detailCapteur(choisi)}',
      child: Container(
        height: 150,
        decoration: BoxDecoration(
          color: context.spi.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: CustomPaint(
          painter: _EchellePainter(
            choisi: choisi,
            trait: context.spi.encreTertiaire,
            texte: context.spi.encreSecondaire,
            accent: context.spi.mauve,
          ),
        ),
      ),
    );
  }
}

class _EchellePainter extends CustomPainter {
  final Capteur choisi;
  final Color trait;
  final Color texte;
  final Color accent;

  _EchellePainter({
    required this.choisi,
    required this.trait,
    required this.texte,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Le plein format occupe la hauteur disponible, légende comprise.
    const double marge = 12;
    final double echelle = (size.height - 2 * marge - 16) / 24;
    final Offset centre = Offset(size.width / 2, marge + 12 * echelle);

    Rect rect(Capteur c) => Rect.fromCenter(
          center: centre,
          width: c.largeur * echelle,
          height: c.hauteur * echelle,
        );

    // Du plus grand au plus petit, le choisi par-dessus.
    for (final Capteur c in Capteur.values) {
      if (c == choisi) continue;
      canvas.drawRect(
        rect(c),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = trait,
      );
    }
    final Rect r = rect(choisi);
    canvas.drawRect(r, Paint()..color = accent.withValues(alpha: 0.28));
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accent,
    );

    final TextPainter legende = TextPainter(
      text: TextSpan(
        text: '${libelleCapteur(choisi)} · ${detailCapteur(choisi)}',
        style: TextStyle(color: texte, fontSize: 11),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 2 * marge);
    legende.paint(
      canvas,
      Offset((size.width - legende.width) / 2,
          size.height - marge - legende.height + 2),
    );
  }

  @override
  bool shouldRepaint(_EchellePainter old) =>
      old.choisi != choisi ||
      old.trait != trait ||
      old.texte != texte ||
      old.accent != accent;
}

/// La même photo vue par chaque capteur derrière le même objectif : la
/// photo entière est le champ du plein format à [focaleReference] ; chaque
/// cadre, celui d'un capteur (dimensions réelles) à la [focale] choisie.
/// Hors du cadre choisi, l'image est assombrie.
class CadragePhoto extends StatelessWidget {
  static const String image = 'assets/outils/cadrage.jpg';

  /// Focale plein format qui donne le champ de la photo entière.
  static const double focaleReference = 24;

  final Capteur choisi;
  final double focale;

  const CadragePhoto({super.key, required this.choisi, required this.focale});

  /// Le champ du capteur choisi dépasse la photo.
  static bool depasse(double focale, Capteur choisi) {
    final (double l, double h) =
        champRelatif(focale, choisi, focaleReference: focaleReference);
    return l > 1.0001 || h > 1.0001;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Cadrage d\'un ${libelleFocaleMm(focale)} ${surCapteur(choisi)} '
          'sur une photo de paysage',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: 3 / 2,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(image, fit: BoxFit.cover),
              CustomPaint(
                painter: _CadresPainter(choisi: choisi, focale: focale),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CadresPainter extends CustomPainter {
  final Capteur choisi;
  final double focale;

  _CadresPainter({required this.choisi, required this.focale});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = size.center(Offset.zero);
    final Rect photo = Offset.zero & size;
    Rect rect(Capteur c) {
      final (double l, double h) = champRelatif(focale, c,
          focaleReference: CadragePhoto.focaleReference);
      return Rect.fromCenter(
        center: centre,
        width: size.width * l,
        height: size.height * h,
      );
    }

    final Rect r = rect(choisi);
    final Path dehors = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(photo)
      ..addRect(r);
    canvas.drawPath(dehors, Paint()..color = const Color(0x8C000000));

    final Paint contour = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x99FFFFFF);
    for (final Capteur c in Capteur.values) {
      if (c != choisi) canvas.drawRect(rect(c), contour);
    }
    // Le cadre choisi reste visible même s'il déborde de la photo.
    final Rect visible = r.intersect(photo).deflate(1);
    canvas.drawRect(
      visible,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = SpiColors.texte,
    );

    // Nom du capteur au-dessus du cadre choisi (dedans s'il n'y a pas la
    // place), sur un fond sombre.
    final TextPainter nom = TextPainter(
      text: TextSpan(
        text: libelleCapteur(choisi),
        style: const TextStyle(
          color: SpiColors.texte,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final double hauteur = nom.height + 4;
    final double haut = visible.top - hauteur - 2 >= 0
        ? visible.top - hauteur - 2
        : visible.top + 2;
    final double gauche =
        visible.left.clamp(0, max(0.0, size.width - nom.width - 8));
    final Rect fond = Rect.fromLTWH(gauche, haut, nom.width + 8, hauteur);
    canvas.drawRect(fond, Paint()..color = const Color(0x99000000));
    nom.paint(canvas, fond.topLeft + const Offset(4, 2));
  }

  @override
  bool shouldRepaint(_CadresPainter old) =>
      old.choisi != choisi || old.focale != focale;
}
