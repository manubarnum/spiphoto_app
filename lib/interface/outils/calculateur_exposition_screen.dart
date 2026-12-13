import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';

/// Calculateur d'exposition : triangle ouverture · vitesse · ISO.
class CalculateurExpositionScreen extends StatelessWidget {
  const CalculateurExpositionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.spi.fond,
      appBar: AppBar(
        backgroundColor: context.spi.surface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          color: context.spi.encre,
          tooltip: 'Retour',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Calculateur d\'exposition',
          style: TextStyle(
            color: context.spi.encre,
            fontSize: 15.0,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: SpiColors.olive.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}
