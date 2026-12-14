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
/// photo entière est le champ du plein format, chaque cadre celui d'un
/// capteur plus petit (dimensions réelles). Hors du cadre choisi, l'image
/// est assombrie.
class CadragePhoto extends StatelessWidget {
  static const String image = 'assets/outils/cadrage.jpg';

  final Capteur choisi;

  const CadragePhoto({super.key, required this.choisi});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Cadrage ${surCapteur(choisi)} sur une photo de paysage',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: 3 / 2,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(image, fit: BoxFit.cover),
              CustomPaint(painter: _CadresPainter(choisi: choisi)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CadresPainter extends CustomPainter {
  final Capteur choisi;

  _CadresPainter({required this.choisi});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = size.center(Offset.zero);
    Rect rect(Capteur c) => Rect.fromCenter(
          center: centre,
          width: size.width * c.largeur / Capteur.pleinFormat.largeur,
          height: size.height * c.hauteur / Capteur.pleinFormat.hauteur,
        );

    final Rect r = rect(choisi);
    if (choisi != Capteur.pleinFormat) {
      final Path dehors = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(r);
      canvas.drawPath(dehors, Paint()..color = const Color(0x8C000000));
    }

    final Paint contour = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x99FFFFFF);
    for (final Capteur c in Capteur.values) {
      if (c == choisi || c == Capteur.pleinFormat) continue;
      canvas.drawRect(rect(c), contour);
    }
    canvas.drawRect(
      r.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = SpiColors.texte,
    );

    // Nom du capteur au-dessus du cadre choisi (dedans s'il n'y a pas la
    // place, pour le plein format), sur un fond sombre.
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
    final double haut =
        r.top - hauteur - 2 >= 0 ? r.top - hauteur - 2 : r.top + 2;
    final Rect fond = Rect.fromLTWH(r.left, haut, nom.width + 8, hauteur);
    canvas.drawRect(fond, Paint()..color = const Color(0x99000000));
    nom.paint(canvas, fond.topLeft + const Offset(4, 2));
  }

  @override
  bool shouldRepaint(_CadresPainter old) => old.choisi != choisi;
}
