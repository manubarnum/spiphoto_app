// Lieux de l'outil heure dorée : modèle et lecture des réponses de l'API de
// géocodage de la Géoplateforme (ex-API Adresse), sans code d'interface.

import 'dart:convert';

/// Un lieu : une commune trouvée par la recherche, ou la position du
/// téléphone ([estPosition], sans nom : l'interface l'intitule).
class Lieu {
  final String nom;
  final String? codePostal;
  final String? departement;
  final double latitude;
  final double longitude;
  final bool estPosition;

  const Lieu({
    required this.nom,
    this.codePostal,
    this.departement,
    required this.latitude,
    required this.longitude,
    this.estPosition = false,
  });

  /// Position du téléphone, arrondie au centième de degré (environ 1 km) :
  /// assez pour le soleil (quelques secondes d'écart), sans garder la
  /// position exacte.
  factory Lieu.position(double latitude, double longitude) => Lieu(
        nom: '',
        latitude: (latitude * 100).round() / 100,
        longitude: (longitude * 100).round() / 100,
        estPosition: true,
      );

  Map<String, dynamic> toJson() => {
        'nom': nom,
        if (codePostal != null) 'cp': codePostal,
        if (departement != null) 'dep': departement,
        'lat': latitude,
        'lon': longitude,
        if (estPosition) 'position': true,
      };

  /// Lieu enregistré ; null si le JSON est incomplet.
  static Lieu? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? lat = json['lat'];
    final Object? lon = json['lon'];
    final Object? nom = json['nom'];
    if (lat is! num || lon is! num || nom is! String) return null;
    return Lieu(
      nom: nom,
      codePostal: json['cp'] as String?,
      departement: json['dep'] as String?,
      latitude: lat.toDouble(),
      longitude: lon.toDouble(),
      estPosition: json['position'] == true,
    );
  }

  /// Liste enregistrée dans les préférences ; vide si absente ou illisible.
  static List<Lieu> listeDepuisJson(String? texte) {
    if (texte == null) return const [];
    try {
      final Object? json = jsonDecode(texte);
      if (json is! List) return const [];
      return json.map(depuisJson).whereType<Lieu>().toList();
    } on FormatException {
      return const [];
    }
  }

  /// Communes d'une réponse de `geocodage/search` (`type=municipality`).
  /// Le département vient du contexte « 76, Seine-Maritime, Normandie ».
  static List<Lieu> depuisGeoplateforme(String corps) {
    final Object? json = jsonDecode(corps);
    if (json is! Map || json['features'] is! List) return const [];
    final List<Lieu> lieux = [];
    for (final Object? f in json['features'] as List) {
      if (f is! Map) continue;
      final Object? proprietes = f['properties'];
      final Object? geometrie = f['geometry'];
      if (proprietes is! Map || geometrie is! Map) continue;
      final Object? coordonnees = geometrie['coordinates'];
      final Object? nom = proprietes['name'] ?? proprietes['label'];
      if (coordonnees is! List ||
          coordonnees.length < 2 ||
          coordonnees[0] is! num ||
          coordonnees[1] is! num ||
          nom is! String) {
        continue;
      }
      final Object? contexte = proprietes['context'];
      final List<String> parties = contexte is String
          ? contexte.split(',').map((p) => p.trim()).toList()
          : const [];
      lieux.add(Lieu(
        nom: nom,
        codePostal: proprietes['postcode'] as String?,
        departement: parties.length >= 2 ? parties[1] : null,
        // GeoJSON : longitude puis latitude.
        longitude: (coordonnees[0] as num).toDouble(),
        latitude: (coordonnees[1] as num).toDouble(),
      ));
    }
    return lieux;
  }

  /// Décalage horaire légal du lieu le [jour], pour une commune de la
  /// recherche (France) : heure de Paris en métropole et en Corse, fuseau
  /// fixe outre-mer d'après le code postal. Null pour la position du
  /// téléphone (supposée à l'heure du téléphone) ou un code inconnu.
  Duration? decalageHoraire(DateTime jour) {
    if (estPosition) return null;
    final String? cp = codePostal;
    if (cp == null || cp.length < 3) return null;
    final Duration? outreMer = _fuseauxOutreMer[cp.substring(0, 3)];
    if (outreMer != null) return outreMer;
    if (cp.startsWith('97') || cp.startsWith('98')) {
      // Monaco (980) suit l'heure de Paris ; autres codes inconnus.
      if (!cp.startsWith('980')) return null;
    }
    return decalageParis(jour);
  }

  /// Fuseaux d'outre-mer sans heure d'été (Saint-Pierre-et-Miquelon, qui
  /// en a une, est laissé de côté : pas d'avertissement).
  static const Map<String, Duration> _fuseauxOutreMer = {
    '971': Duration(hours: -4), // Guadeloupe
    '972': Duration(hours: -4), // Martinique
    '973': Duration(hours: -3), // Guyane
    '974': Duration(hours: 4), // La Réunion
    '976': Duration(hours: 3), // Mayotte
    '977': Duration(hours: -4), // Saint-Barthélemy
    '978': Duration(hours: -4), // Saint-Martin
    '986': Duration(hours: 12), // Wallis-et-Futuna
    '987': Duration(hours: -10), // Polynésie (Tahiti)
    '988': Duration(hours: 11), // Nouvelle-Calédonie
  };

  /// Heure de Paris le [jour] (à midi UTC) : +2 h du dernier dimanche de
  /// mars au dernier dimanche d'octobre (changement à 1 h UTC), +1 h sinon.
  static Duration decalageParis(DateTime jour) {
    final DateTime midi = DateTime.utc(jour.year, jour.month, jour.day, 12);
    DateTime dernierDimanche(int mois) {
      final DateTime fin = DateTime.utc(jour.year, mois + 1, 0, 1);
      return fin.subtract(Duration(days: fin.weekday % 7));
    }

    final bool ete = !midi.isBefore(dernierDimanche(3)) &&
        midi.isBefore(dernierDimanche(10));
    return Duration(hours: ete ? 2 : 1);
  }

  /// Même lieu : même nom et code postal, coordonnées à 0,001° près.
  @override
  bool operator ==(Object other) =>
      other is Lieu &&
      other.nom == nom &&
      other.codePostal == codePostal &&
      other.estPosition == estPosition &&
      (other.latitude - latitude).abs() < 0.001 &&
      (other.longitude - longitude).abs() < 0.001;

  @override
  int get hashCode => Object.hash(nom, codePostal, estPosition);
}
