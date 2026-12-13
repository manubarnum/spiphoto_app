import 'dart:async';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_soleil.dart';
import 'package:spiphoto_app/service/outils/lieux.dart';
import 'package:spiphoto_app/service/outils/lieux_service.dart';

/// Ouvre la feuille de choix du lieu ; le lieu choisi devient le lieu
/// courant de [LieuxService].
Future<void> choisirLieu(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.spi.surface,
    builder: (_) => const _ChoixLieu(),
  );
}

class _ChoixLieu extends StatefulWidget {
  const _ChoixLieu();

  @override
  State<_ChoixLieu> createState() => _ChoixLieuState();
}

class _ChoixLieuState extends State<_ChoixLieu> {
  final LieuxService _service = LieuxService.instance;
  final TextEditingController _saisie = TextEditingController();
  Timer? _attente;

  bool _rechercheEnCours = false;
  List<Lieu> _resultats = const [];
  String? _messageRecherche;
  int _numeroRecherche = 0;

  bool _positionEnCours = false;
  EtatPosition? _etatPosition;

  @override
  void dispose() {
    _attente?.cancel();
    _saisie.dispose();
    super.dispose();
  }

  void _surSaisie(String texte) {
    _attente?.cancel();
    if (texte.trim().length < LieuxService.longueurMinimale) {
      setState(() {
        _resultats = const [];
        _messageRecherche = null;
        _rechercheEnCours = false;
      });
      return;
    }
    _attente = Timer(const Duration(milliseconds: 450), () => _chercher(texte));
  }

  Future<void> _chercher(String texte) async {
    final int numero = ++_numeroRecherche;
    setState(() => _rechercheEnCours = true);
    final ResultatRecherche r = await _service.rechercher(texte);
    // Une saisie plus récente a pris le relais.
    if (!mounted || numero != _numeroRecherche) return;
    setState(() {
      _rechercheEnCours = false;
      _resultats = r.lieux;
      _messageRecherche = messageRecherche(r.etat) ??
          (r.lieux.isEmpty ? 'Aucune commune trouvée.' : null);
    });
  }

  Future<void> _position() async {
    setState(() {
      _positionEnCours = true;
      _etatPosition = null;
    });
    final ResultatPosition r = await _service.positionTelephone();
    if (!mounted) return;
    final Lieu? lieu = r.lieu;
    if (lieu != null) {
      await _choisir(lieu);
      return;
    }
    setState(() {
      _positionEnCours = false;
      _etatPosition = r.etat;
    });
  }

  Future<void> _choisir(Lieu lieu) async {
    await _service.choisir(lieu);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final double clavier = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: clavier),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text('Choisir le lieu',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            _boutonPosition(context),
            if (_etatPosition != null) _messagePosition(context),
            const SizedBox(height: 16),
            TextField(
              controller: _saisie,
              onChanged: _surSaisie,
              onSubmitted: (t) {
                _attente?.cancel();
                if (t.trim().length >= LieuxService.longueurMinimale) {
                  _chercher(t);
                }
              },
              textInputAction: TextInputAction.search,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: 'Rechercher une commune',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _rechercheEnCours
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : null,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            if (_messageRecherche != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_messageRecherche!,
                    style: TextStyle(
                        color: context.spi.encreSecondaire, fontSize: 13)),
              ),
            for (final Lieu lieu in _resultats) _ligneLieu(context, lieu),
            ValueListenableBuilder<List<Lieu>>(
              valueListenable: _service.enregistres,
              builder: (context, lieux, _) {
                if (lieux.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    Text(
                      'LIEUX ENREGISTRÉS',
                      style: TextStyle(
                        color: context.spi.mauve,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                      ),
                    ),
                    for (final Lieu lieu in lieux)
                      _ligneLieu(context, lieu, enregistre: true),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _boutonPosition(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _positionEnCours ? null : _position,
      icon: _positionEnCours
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.my_location),
      label: Text(_positionEnCours
          ? 'Recherche de la position…'
          : 'Utiliser la position du téléphone'),
      style: OutlinedButton.styleFrom(
        foregroundColor: context.spi.mauve,
        minimumSize: const Size.fromHeight(44),
      ),
    );
  }

  Widget _messagePosition(BuildContext context) {
    final EtatPosition etat = _etatPosition!;
    final String? message = messagePosition(etat);
    if (message == null) return const SizedBox.shrink();
    final VoidCallback? reglages = switch (etat) {
      EtatPosition.refuseeDefinitivement => _service.ouvrirReglagesAppli,
      EtatPosition.desactivee => _service.ouvrirReglagesLocalisation,
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: context.spi.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message,
                    style: TextStyle(
                        color: context.spi.encreSecondaire, fontSize: 13)),
                if (reglages != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: reglages,
                    child: Text('Ouvrir les réglages',
                        style: TextStyle(color: context.spi.mauve)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ligneLieu(BuildContext context, Lieu lieu,
      {bool enregistre = false}) {
    final String detail = detailLieu(lieu);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(lieu.estPosition ? Icons.my_location : Icons.place_outlined,
          color: context.spi.encreSecondaire),
      title: Text(libelleLieu(lieu)),
      subtitle: detail.isEmpty ? null : Text(detail),
      trailing: enregistre
          ? IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Retirer ce lieu',
              color: context.spi.encreTertiaire,
              onPressed: () => _service.retirer(lieu),
            )
          : null,
      onTap: () => _choisir(lieu),
    );
  }
}
