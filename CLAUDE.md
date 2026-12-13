# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Projet

Application Flutter (Android uniquement en pratique) du club photo SPIPHOTO : albums du site WordPress du club, favoris et fil « Club » partagés via Firebase, agenda du club (flux iCal Google), pose de fond d'écran. Le code, les identifiants, les commentaires et les messages de commit sont en **français** (commits au format Conventional Commits : `feat(club): …`, `fix(visionneuse): …`, `perf(…)`, `chore(release): …`).

## Commandes

```bash
flutter pub get
flutter run                                   # appareil USB ou émulateur
flutter analyze                               # lints (flutter_lints, voir analysis_options.yaml)
flutter test                                  # tous les tests
flutter test test/agenda_service_test.dart    # un fichier
flutter test --plain-name 'favoriClubDepuisFiche sans membres'   # un test précis
cd firestore_test && npm install && npm test  # règles Firestore dans l'émulateur (Node + Java)
flutter build appbundle --release             # AAB Play Store (exige android/key.properties, non versionné)
flutter build apk --split-per-abi
```

Avant un envoi Play Store : incrémenter le numéro après `+` dans `pubspec.yaml`, puis poser une étiquette `vX.Y.Z+N` sur le commit construit.

## Architecture

Séparation stricte : `lib/service/` ne contient aucun code d'interface (pas de `BuildContext`, pas de messages utilisateur) ; `lib/interface/` affiche les données et les messages.

**Navigation** (`lib/main.dart`) : un `IndexedStack` de 4 onglets (Albums · Mes favoris · Outils · Club ; index 0 à 3, Club = 3), chacun avec son propre `Navigator` (clé globale) pour garder la nav basse quand un album s'ouvre. Un onglet n'est construit qu'à sa première visite (`_ongletsVisites`) pour ne pas lancer les écoutes Firestore au démarrage. La barre d'accueil (`MyAppBarAccueil`) est portée par la page racine de chaque onglet, pas par le `Scaffold` global. Le retour Android est intercepté (`PopScope`, `_surRetour`) : dépile l'onglet actif, sinon revient à l'onglet Albums, sinon quitte (`SystemNavigator.pop`). Les écrans plein écran (visionneuse, aperçu du fond d'écran, agenda) sont poussés sur le Navigator racine (`rootNavigator: true`) pour masquer la nav basse ; l'album, lui, s'ouvre dans le Navigator de l'onglet (`pushNamed('/album_details_screen')`), comme les outils (`push` simple).

**Services** : singletons `X.instance` pour ceux qui ont un état (`AuthService`, `FavoritesService`, `ThemeService`, `SourcesService`, `PreferencesCalculateur`, `PreferencesProfondeur`, `LieuxService`), classes à méthodes statiques sinon (`AgendaService`, `WallpaperService`, `ShareService`). L'état réactif passe par `ValueNotifier`/`ValueListenable` (pas de package de gestion d'état).

**Thème** (`lib/spi_colors.dart`) : `SpiColors` = couleurs fixes de marque ; `SpiPalette` = `ThemeExtension` jour/nuit lue via `context.spi`. Toute couleur qui dépend du thème doit passer par `context.spi`, pas par `SpiColors` (`alerte` pour les actions destructrices). Choix persisté sous la clé `spiphoto-theme` (même clé que le site) ; `null` = suivre l'appareil. La visionneuse (`build_page_view.dart`) et l'aperçu du fond d'écran (`wallpaper_preview_screen.dart`) utilisent encore des couleurs fixes sombres (point « À faire » du README).

**Photos WordPress** (`service/image_wp_info.dart`, `service/sources/source_spiphoto.dart`) : l'API REST `wp/v2/posts?_embed=author` (pages de 10) expose un champ `spi_images` ajouté par l'extension WordPress « SPIPHOTO Site » (`~/Projects/spiphoto-site`, `includes/app-api.php`, qui gère aussi `_spi_gz` ; elle remplace depuis le 07/11/2026 les mu-plugins `spi-images-rest.php` et `spi-gzip-rest.php`) avec, par photo, `id`, `vignette`, `ecran`, `original` ; sans l'extension, les albums s'affichent vides. La requête limite les champs (`_fields=…`) et ajoute `_spi_gz=1` (réponse compressée en gzip) : tout nouveau champ lu doit être ajouté à `_fields`. `ImageWpInfo.mediaId` = identifiant du média WordPress ; une photo sans `mediaId` ne peut pas être mise en favori.

**Sources de photos** (`service/sources/`) : l'onglet Albums lit ses albums par l'interface `SourcePhotos` (`source_photos.dart` ; modèles `Album`, `PageAlbums`, `SourceConfig`, `Categorie` dans `modeles.dart`).
- Implémentations :
  - `SourceSpiphoto` : seule où `favorisPossibles` est vrai.
  - `SourcePiwigo` : `ws.php` en invité, albums = catégories ayant des photos, pagination de 10 côté appli, original remplacé par la plus grande dérivée s'il est masqué ; couvertures en dérivées `me`/`la` (les tailles `xs`/`xl` peuvent être désactivées : réponse 400).
  - `SourceLychee` : `api/v2` de Lychee 6+ ; session visiteur obligatoire, cookies `lychee_session` + `XSRF-TOKEN` relevés sur la page d'accueil en suivant les redirections, jeton renvoyé dans `X-XSRF-TOKEN`, nouvelle session sur 419 ; sous-albums mis à plat « Parent › Enfant » ; `num_photos` non fiable ; vidéos ignorées.
- Les requêtes vers les galeries envoient `userAgentSources` (sinon 429 chez l'hébergeur des galeries du club). La lecture JSON est dans des méthodes statiques testées sur des réponses réelles (`test/fixtures/`).
- `SourcesService.instance` (`sources_service.dart`) gère les sources de l'utilisateur : spiphoto.fr toujours en tête et non supprimable, puis les galeries d'adhérents activées, puis les autres sites. Liste des galeries lue sur `https://www.spiphoto.fr/wp-json/sps/v1/galeries` (route de l'extension « SPIPHOTO Site », types `piwigo`/`lychee`, `autre` masqué), copie gardée pour le hors-ligne ; une galerie sortie de la liste quitte les sources. Préférences `spiphoto-sources`, `spiphoto-source-active`, `spiphoto-galeries-adherents` ; `sourcePour()` garde une instance par source.
- Interface : `interface/onglet_albums.dart` (bandeau « source ▾ » → panneau de choix, puces de catégories, `MyList` recréée par clé à chaque source/catégorie ; la copie locale de la 1re page ne sert que sans catégorie) et `interface/sources_screen.dart` (interrupteurs des galeries, liste actualisée à l'ouverture et au tirer-pour-rafraîchir).
- Modèle : `Album.id` est une chaîne ; un album peut avoir `images` vide tant qu'il n'est pas ouvert (`photoCouverture`, `nbPhotos`) : il s'ouvre avec `(Album, SourcePhotos)` en argument de route et charge alors ses photos. `Album.nbPhotos` est null quand le nombre est inconnu (rien d'affiché). Toute photo d'une autre source que spiphoto.fr doit avoir `mediaId = null`.

**Favoris et Club** (`service/favorites_service.dart`, règles dans `service/firestore.rules`, déployées à la main depuis la console Firebase) :
- `favoriteEvents/{uid}_{mediaId}` : un document par favori.
- `photoStats/{mediaId}` : fiche partagée (compteur `favoriteCount`, `lastAddedAt`, `membres.{uid}` avec nom/photo/date) qui alimente le fil du Club sans relire les événements.
- Les URL sont stockées en **chemins relatifs** à `/wp-content/uploads/` (`photoPath`, `vignettePath`, `ecranPath`, via `cheminMedia`/`urlMedia`) pour fonctionner avec le site local comme en production.
- Ajout/retrait = un seul `WriteBatch` sans lecture préalable ; l'idempotence repose sur les règles Firestore (recréer ou supprimer un événement inexistant fait rejeter tout le lot). Seule exception : un membre peut supprimer son événement seul s'il n'a pas de fiche `photoStats` (orphelin) ou pas de `mediaId` (ancien format). Toute modification du modèle doit rester cohérente avec `firestore.rules` : le compteur de `photoStats` n'accepte +1/-1 que si l'événement du membre est créé/supprimé dans le même lot. Toute modification des règles se vérifie avec `firestore_test/` (scénarios à compléter) avant publication dans la console ; le site (`assets/favoris.js` de l'extension) écrit les mêmes lots que l'appli.
- Un seul abonnement Firestore aux favoris, partagé par tous les écrans, fermé au changement de compte.
- En cas d'écart, le code et `firestore.rules` font foi sur le README.

**Connexion** (`service/auth_service.dart`) : Google Sign-In + Firebase Auth, limitée au domaine `spiphoto.fr`. La version signée par Play App Signing exige son SHA-1 dans la console Firebase.

**Suppression du compte** (exigence Play Store ; « Mon compte » → « Supprimer mon compte ») : `AuthService.supprimerCompte()` enchaîne confirmation Google (même compte, AVANT toute suppression), `FavoritesService.supprimerTousMesFavoris()` (relus sur le serveur, un lot par favori comme `removeFavorite`, orphelin ou ancien format supprimé seul), `currentUser.delete()` (nouvelle confirmation si `requires-recent-login`), puis `GoogleSignIn.disconnect()`. Le compte Google @spiphoto.fr n'est pas touché. Résultat typé `ResultatSuppression` (dit où l'opération s'est arrêtée) ; messages dans `interface/textes_compte.dart`. Toute nouvelle donnée personnelle stockée dans Firestore doit être effacée ici aussi. Demande hors appli : page https://www.spiphoto.fr/politique-confidentialite-app/ (adresse déclarée dans la Play Console, « Sécurité des données ») et e-mail à webmestre@spiphoto.fr, traité à la main dans la console Firebase (utilisateur dans Authentication, ses `favoriteEvents`, son entrée `membres` et −1 sur `favoriteCount` dans `photoStats`).

**Agenda** (`service/agenda_service.dart`) : parseur iCal maison (pas de dépendance), gère `RRULE`, `EXDATE`, événements sur plusieurs jours et conversion heure de Paris → UTC calculée à la main. Les dates en français sont formatées dans `interface/dates_agenda.dart` (pas de dépendance `intl`). Les fonctions pures (`parseIcs`, `upcoming`, `nextEvent`) sont celles testées.

**Outils** (onglet entre Mes favoris et Club, téléphone uniquement, sans compte ; seuls la recherche de commune de l'heure dorée et le premier téléchargement du modèle de détourage utilisent le réseau) : liste des outils dans `interface/outils/outils_screen.dart` ; barre, disposition (deux colonnes en paysage), cartes de réglage et bouton « Essayer avec l'appareil photo » communs dans `widgets_outils.dart`. Aucun réglage mémorisé partagé ; le calculateur et la profondeur de champ passent leurs réglages à la prise de vue par ses paramètres. Calculateur d'exposition :
- Logique en Dart pur, sans import Flutter, dans `service/outils/exposition.dart` (réutilisable par d'autres outils et plateformes) : chaque réglage est un **index en tiers d'IL** dans une table de valeurs nominales (ouverture f/1.4–f/22, vitesse 1/4000–30″, ISO 100–25 600, chaque table commence et finit sur un IL entier) ; les écarts se calculent par différence d'index, jamais à partir des valeurs affichées. Sens : index ↑ = ouverture plus fermée (−), pose plus longue (+), ISO plus haut (+). `compenser` (mode Équivalence, null en butée), `arrondiAuILEntier` (garde l'exposition), intensités des effets de 0 à 1 (flou, traînée, grain) et `modeBoitier` (mode du reflex équivalent : dépend du réglage qui compense).
- Textes français dans `interface/outils/textes_exposition.dart` (fonctions pures testées, espaces insécables en `\u00A0`, `\u202F` pour les milliers) ; vignette dessinée sans image (`vignette_exposition.dart`).
- À l'écran, curseurs et boutons sont orientés selon la lumière (vers la droite / + = plus de lumière, donc ouverture inversée) ; deux colonnes en paysage. Pas de 1/3 d'IL mémorisé sous `spiphoto-calculateur-pas-tiers`.

Profondeur de champ :
- Logique en Dart pur dans `service/outils/profondeur_champ.dart` : formats `FormatCapteur` (plein format, APS-C, Micro 4/3, smartphone ; APS-C par défaut) ; une `Focale` porte sa valeur réelle et son équivalent plein format, d'où le cercle de confusion (0,030 mm × mm / équivalent) ; le smartphone a des focales réelles par module. L'ouverture reprend l'index de la table `ouvertures` d'`exposition.dart`, avec le nombre exact 2^((i+3)/6) (`nombreOuvertureExact`) plutôt que la valeur affichée. `hyperfocale` et `zoneNette` en mètres ; changer de format garde le cadrage (`focaleEquivalenteA`).
- Textes dans `interface/outils/textes_profondeur.dart` (fonctions pures testées) ; schéma de la zone nette en échelle logarithmique dessiné sans image (`schema_profondeur.dart`). Curseur d'ouverture orienté comme le calculateur ; distance continue en log de 0,25 à 100 m, calée sur des crans par les boutons. Format mémorisé sous `spiphoto-profondeur-format`.

Heure dorée et heure bleue :
- Calcul en Dart pur dans `service/outils/soleil.dart` (algorithme NOAA) : dorée de +6° à −4°, bleue de −4° à −6°, lever et coucher à −0,833°. `creneaux()` calcule en UTC et rend des heures du téléphone (`toLocal`) ; les tests comparent en UTC à des valeurs d'astral (Python) à ±2 min. Régions polaires : créneau `null` si le soleil n'entre pas dans la plage, sinon borné au midi ou au minuit solaire.
- Lieux (`service/outils/lieux.dart`, `lieux_service.dart`) : recherche de commune sur la Géoplateforme (`data.geopf.fr/geocodage/search`, 3 caractères minimum ; `api-adresse.data.gouv.fr` est abandonnée), lecture testée sur des réponses réelles (`test/fixtures/geoplateforme_*.json`). Position par `geolocator`, permission **approximative** seulement (`ACCESS_COARSE_LOCATION`), service d'arrière-plan du paquet retiré du manifeste (`tools:node="remove"`), position arrondie à 0,01° et jamais transmise. Le fournisseur des services Google peut proposer d'activer leur « précision de la localisation » : un refus donne `indisponible`, et sans elle aucune position approximative (le GPS exigerait la permission précise). Préférences `spiphoto-lieux` et `spiphoto-lieu-courant` ; Forges-les-Eaux par défaut.
- Fuseau : `Lieu.decalageHoraire` (heure de Paris avec l'heure d'été en métropole, table des fuseaux d'outre-mer par code postal) ; un écart avec l'heure du téléphone affiche un avertissement. La position du téléphone est supposée à son heure.
- Fiche « Sécurité des données » du Play Store, à revoir à chaque changement : la permission de **position approximative** est déclarée dans le manifeste, mais la position ne quitte jamais l'appareil (les règles du Play Store dispensent de déclarer une donnée traitée uniquement sur l'appareil) ; seul le texte d'une recherche de commune est envoyé, à la Géoplateforme (IGN).
- Boussole en direct (`interface/outils/boussole_directe.dart`, `service/outils/boussole.dart`) : `EventChannel('fr.enkirche/boussole')` implémenté dans `android/.../Boussole.kt` (une instance par moteur, créée dans `MainActivity.onCreate`), capteur `TYPE_ROTATION_VECTOR`, cap = haut de l'écran à plat ou dos du téléphone debout, orientation de l'écran prise en compte, lissage et au plus 20 envois/s côté Kotlin ; précision du magnétomètre transmise (≤ 1 : message d'étalonnage en 8) ; sans magnétomètre, la carte disparaît. Pas de correction de déclinaison magnétique (< 1° en France). Le capteur n'écoute que si l'écran est visible : `TickerMode` (désactivé par `main.dart` hors de l'onglet affiché, et par les pages recouvertes) et `AppLifecycleListener`.

Prise de vue (version 1 : photo en automatique, réglages choisis **simulés après coup** sur la photo ; une version native Camera2 avec vraie vitesse et vrai ISO est prévue plus tard derrière la même interface `ServicePriseDeVue`) :
- Capture (`service/outils/prise_de_vue.dart`) : paquet `camera`, objectif principal arrière, sans micro ; juste avant la photo, rafale de 16 images du viseur (YUV copiées) pour la pose longue. Appareil ouvert seulement si l'écran est visible (`TickerMode`, `AppLifecycleListener`) et aucune photo en examen. Permission `CAMERA` ; `RECORD_AUDIO` et `WRITE_EXTERNAL_STORAGE` du plugin retirés du manifeste.
- Logique pure (`service/outils/simulation.dart`) : `ReglagesPhoto` (EXIF lus par `exif_photo.dart`, paquet `image`) placés sur les tables d'`exposition.dart` ; écart par différence d'index, la part hors des tables (1/8000, ISO 50) en valeur exacte. `parametresSimulation` : gain 2^écart, images de rafale (durée / 1/30 s, plafond 16), pose plus courte non simulable, flou en 1/N **comme sur un plein format** (2,5 % du grand côté à f/1.4), grain selon la hausse d'ISO. `departSouhaite` : ouverture et vitesse reprises d'un autre outil, ISO qui compense (plus l'écart du mode Libre).
- Traitements (`traitement_image.dart`, Dart pur, dans des isolates via `atelier_simulation.dart`) dans l'ordre d'un appareil : moyenne de la rafale (rotation trouvée en comparant des miniatures à la photo), flou de l'arrière-plan (masque ML Kit adouci, trois passes de flou boîte), gain en lumière linéaire, grain de luminance à graine fixe. Aperçu à 1280 px en BMP avec caches ; pleine définition en JPEG pour enregistrer ou partager.
- Détourage (`detourage.dart`) : `google_mlkit_subject_segmentation` (bêta Google), sur le téléphone, image réduite à 640 px ; moins de 1 % de sujet = pas de flou. Modèle téléchargé par les services Google Play dès l'installation (`com.google.mlkit.vision.DEPENDENCIES` = `subject_segment` dans le manifeste).
- Enregistrement : `MethodChannel('fr.enkirche/galerie')` (`android/.../Galerie.kt`, MediaStore, `Images/SPIPHOTO`, Android 10+ sans permission) ; partage par `ShareService.partagerOctets`.
- Fiche « Sécurité des données » : photos traitées sur le téléphone, jamais transmises.

**Fond d'écran** : `MethodChannel('fr.enkirche/wallpaper')` implémenté dans `android/app/src/main/kotlin/fr/enkirche/spiphoto_app/MainActivity.kt` (téléchargement, recadrage, pose ; moteur Flutter en cache). Android uniquement.

**Tests** : tests unitaires des fonctions pures et des modèles (pas de widget tests, pas de Firebase simulé) ; extraire la logique en méthodes statiques testables (ex. `FavoritesService.favoriClubDepuisFiche`) plutôt que de tester à travers Firestore.

## Divers

- `design_handoff/` (ignoré par git) contient la maquette de la refonte ; s'en écarter est permis si la cohérence d'usage l'exige, en le signalant.
- Test sur appareil : privilégier le téléphone Android branché en USB, l'émulateur API 37 étant instable.
