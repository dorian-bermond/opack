// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Opack';

  @override
  String get chooseGame => 'Choisissez un jeu';

  @override
  String get gameMtg => 'Magic: The Gathering';

  @override
  String get gameYgo => 'Yu-Gi-Oh!';

  @override
  String get language => 'Langue';

  @override
  String get languageSystem => 'Système';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageFrench => 'Français';

  @override
  String get pictureLanguage => 'Langue des images de cartes';

  @override
  String get dataLanguage => 'Langue des noms et textes de cartes';

  @override
  String get modeOpen => 'Ouvrir un booster';

  @override
  String get modeSealed => 'Scellé';

  @override
  String get modeDraft => 'Draft';

  @override
  String get playTogether => 'Jouer ensemble';

  @override
  String get play => 'Jouer';

  @override
  String get playWho => 'Qui joue ?';

  @override
  String get playSolo => 'Solo';

  @override
  String get playSoloHint =>
      'Vous seul, des bots aux autres places d\'un draft.';

  @override
  String get playHotseat => 'Chacun son tour';

  @override
  String get playHotseatHint =>
      'Plusieurs joueurs sur cet appareil, qui se le passent.';

  @override
  String get playOnline => 'En ligne';

  @override
  String get playOnlineHint =>
      'Une salle que d\'autres rejoignent depuis leur appareil ou navigateur ; vous jouez aussi depuis celui-ci.';

  @override
  String get playFormat => 'Format';

  @override
  String get playSource => 'Boosters issus de';

  @override
  String get sourceSingle => 'Un seul set';

  @override
  String get sourceSingleHint => 'Un pool, joué selon l\'un de ses formats.';

  @override
  String get sourceMultiple => 'Plusieurs sets';

  @override
  String get customFormat => 'Personnalisé';

  @override
  String get chooseGameFirst => 'Choisissez quoi jouer pour commencer.';

  @override
  String get customFormatHint =>
      'Chaque booster est celui que vous lui choisissez, dans l\'ordre : n\'importe quel booster de n\'importe quel pool du jeu.';

  @override
  String get sourceChaos => 'Chaos';

  @override
  String get chaosHint =>
      'Chaque booster vient d\'un pool tiré au sort parmi ceux cochés.';

  @override
  String get chaosPools => 'Pools où piocher';

  @override
  String get choosePool => 'Pool';

  @override
  String get noFormatOfKind =>
      'Ce pool n\'a pas de format de ce type : ajoutez-en un depuis sa page des formats.';

  @override
  String get boostersPerPlayer => 'Boosters par joueur';

  @override
  String get draftRounds => 'Boosters par place';

  @override
  String get startPlaying => 'Commencer';

  @override
  String get hostRoom => 'Ouvrir une salle';

  @override
  String playerTurn(int player, int players) {
    return 'Joueur $player sur $players';
  }

  @override
  String playerN(int n) {
    return 'Joueur $n';
  }

  @override
  String get takeDevice =>
      'Prenez l\'appareil ; les autres détournent le regard.';

  @override
  String get seatTableHint =>
      'Touchez une place, puis une autre, pour les échanger ; appuyez longuement sur une place pour choisir sa couleur.';

  @override
  String get seatColorHint =>
      'Appuyez longuement sur votre place pour choisir votre couleur.';

  @override
  String get pickColor => 'Choisir une couleur';

  @override
  String get theList => 'The List';

  @override
  String get unplacedTitle => 'Cartes sans emplacement';

  @override
  String get unplacedHint =>
      'Aucun emplacement d\'aucun booster ne tire d\'une étiquette que portent ces cartes : elles ne sont jamais distribuées. Étiquetez-les pour un emplacement, ou ajoutez un emplacement tirant de leurs étiquettes.';

  @override
  String get unplacedNoTag => 'Aucune étiquette';

  @override
  String get passDirection =>
      'Les boosters tournent dans ce sens au premier tour';

  @override
  String get showMe => 'Me montrer';

  @override
  String get nextPlayer => 'Joueur suivant';

  @override
  String get finish => 'Terminer';

  @override
  String get hotseatDone => 'Tout le monde a son pool.';

  @override
  String get backToPlay => 'Retour à Jouer';

  @override
  String get joinRoom => 'Rejoindre une partie';

  @override
  String get joinAgain => 'Réessayer';

  @override
  String get joinRoomHint =>
      'Quelqu\'un héberge la partie depuis un pool et vous donne une adresse et un code : sur le même Wi-Fi, ou de partout avec Tailscale.';

  @override
  String get hostRoomHint =>
      'Les autres sur le même Wi-Fi rejoignent avec l\'adresse et le code affichés ensuite ; vous jouez aussi depuis cet appareil.';

  @override
  String get roomOpenHint =>
      'Donnez l\'adresse et le code aux joueurs. Lancez une fois tout le monde là ; les sièges restants sont tenus par des bots en draft.';

  @override
  String get yourName => 'Votre nom';

  @override
  String get roomAddress => 'Adresse';

  @override
  String get shareRoom => 'Partager la salle';

  @override
  String get botBias => 'Ce vers quoi le bot penche';

  @override
  String get botColors => 'Couleurs qu\'il privilégie';

  @override
  String get botStrength => 'À quel point';

  @override
  String get advancedSettings => 'Paramètres avancés';

  @override
  String get draftHistory => 'Historique';

  @override
  String get draftHistoryHint =>
      'Un bouton pour revoir chaque booster tenu, avec la carte qui en a été prise.';

  @override
  String get draftWheelTitle => 'Retour de booster';

  @override
  String get draftWheelHint =>
      'Un œil pour afficher, après le booster, les cartes que les autres y ont prises depuis son dernier passage ; celles prises avant qu\'il soit vu pour la première fois en cartes inconnues.';

  @override
  String get poolsOverviewHint =>
      'Un bouton pour voir le pool de chacun à tout moment.';

  @override
  String get undoPickTitle => 'Annuler un choix';

  @override
  String get undoPickHint =>
      'Un bouton (ou Ctrl+Z) pour reprendre le dernier choix tant que le booster est en main.';

  @override
  String get draftWheel =>
      'Ce qui a tourné : les cartes que les autres ont prises dans ce booster depuis votre dernier passage';

  @override
  String get poolsOverview => 'Le pool de chacun';

  @override
  String get synchronousDraft => 'Draft synchrone';

  @override
  String get synchronousDraftHint =>
      'Les boosters passent ensemble une fois que tout le monde a choisi ; sinon chaque booster passe dès que celui qui le tient a choisi, et peut faire la queue.';

  @override
  String get undoPick => 'Annuler le dernier choix (Ctrl+Z)';

  @override
  String get nothingYet => 'Rien pour l\'instant';

  @override
  String packOfRound(int round, int pick) {
    return 'Tour $round · Booster $pick';
  }

  @override
  String get botName => 'Nom';

  @override
  String get botNameHint =>
      'Tiré de son penchant tant que vous n\'en écrivez pas un';

  @override
  String botNameSlight(String thing) {
    return 'Curieux de $thing';
  }

  @override
  String botNamePlain(String thing) {
    return 'Fan de $thing';
  }

  @override
  String botNameStrong(String thing) {
    return 'Obsédé par $thing';
  }

  @override
  String get leansSlightly => 'Privilégie un peu';

  @override
  String get leansPlainly => 'Privilégie';

  @override
  String get leansStrongly => 'Privilégie fortement';

  @override
  String forcesCards(String cards) {
    return 'force $cards';
  }

  @override
  String get botTags => 'Étiquettes qu\'il privilégie';

  @override
  String get botTagsHint =>
      'Une carte portant l\'une de ces étiquettes du pool est mieux notée.';

  @override
  String get botForced => 'Cartes qu\'il force';

  @override
  String get botForcedHint =>
      'Prises avant tout le reste quand il les voit dans un booster.';

  @override
  String get botSearchCards => 'Chercher une carte des pools';

  @override
  String get botNoBias => 'Aucun penchant';

  @override
  String get cubeCobraBotsSetting =>
      'Les bots choisissent comme ceux de CubeCobra';

  @override
  String get cubeCobraBotsHint =>
      'En draft Magic, les bots demandent au bot de draft de CubeCobra, un service tiers sur le web, quelle carte prendre ; désactivé ou injoignable, ils prennent la meilleure selon la note.';

  @override
  String get addressLocal => 'Même Wi-Fi ou partage de connexion';

  @override
  String get addressTailscale => 'Tailscale : fonctionne de partout';

  @override
  String get roomCode => 'Code de la partie';

  @override
  String get noAddress =>
      'Aucune adresse réseau trouvée : le Wi-Fi est-il allumé ?';

  @override
  String get copy => 'Copier';

  @override
  String get players => 'Joueurs';

  @override
  String get you => 'vous';

  @override
  String get bot => 'bot';

  @override
  String get disconnected => 'déconnecté';

  @override
  String get seats => 'Sièges';

  @override
  String seatsCount(int count) {
    return '$count sièges';
  }

  @override
  String get seatsHint =>
      'Les sièges que personne ne prend sont joués par des bots.';

  @override
  String get openRoom => 'Ouvrir la partie';

  @override
  String get startGame => 'Lancer';

  @override
  String get leaveRoom => 'Quitter';

  @override
  String get waitingForHost => 'En attente du lancement par l\'hôte…';

  @override
  String waitingFor(String names) {
    return 'En attente de $names';
  }

  @override
  String get roomClosed => 'La partie est fermée.';

  @override
  String get roomTooSmall =>
      'Le pool ne peut pas fournir assez de boosters pour autant de joueurs.';

  @override
  String connectionFailed(String error) {
    return 'Impossible de rejoindre : $error';
  }

  @override
  String get wrongRoomCode => 'mauvais code';

  @override
  String get roomStarted => 'la partie a déjà commencé';

  @override
  String get tapToOpen =>
      'Touchez le booster, ou déchirez-le d\'un trait, pour l\'ouvrir';

  @override
  String get revealAll => 'Tout révéler';

  @override
  String get openAnother => 'Ouvrir un autre';

  @override
  String get openBoostersSetting => 'Ouvrir chaque booster à la main';

  @override
  String get openBoostersHint =>
      'En scellé et en draft, chaque booster est déchiré un par un, comme un booster seul, avant que ses cartes ne s\'affichent.';

  @override
  String get stopAfterBoosterSetting => 'S\'arrêter après chaque booster';

  @override
  String get stopAfterBoosterHint =>
      'En scellé, attendre que vous appeliez le booster suivant une fois toutes les cartes de celui en main affichées ; sinon, il vient de lui-même.';

  @override
  String boosterOf(int n, int total) {
    return 'Booster $n sur $total';
  }

  @override
  String get nextBooster => 'Booster suivant';

  @override
  String get seePool => 'Voir le pool';

  @override
  String get skipOpening => 'Tout ouvrir';

  @override
  String get openingModeSetting => 'Ouverture des boosters';

  @override
  String get openingGrid => 'Grille : touchez chaque carte';

  @override
  String get openingSwipe => 'Pile : glissez carte par carte';

  @override
  String get swipeToReveal =>
      'Touchez ou glissez la carte pour voir la suivante';

  @override
  String get swipeAsideHint =>
      'Glissez à gauche pour mettre la carte en réserve, à droite (ou touchez) pour la garder';

  @override
  String cardsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cartes restantes',
      one: '1 carte restante',
    );
    return '$_temp0';
  }

  @override
  String get dealAgain => 'Redistribuer';

  @override
  String get revealPlay => 'Retourner les cartes toutes seules';

  @override
  String get revealPause => 'Pause';

  @override
  String get revealFaster => 'Plus vite';

  @override
  String get paceSlow => 'Lent';

  @override
  String get paceSteady => 'Régulier';

  @override
  String get paceFast => 'Rapide';

  @override
  String get newPool => 'Nouveau pool';

  @override
  String get sealedPool => 'Pool scellé';

  @override
  String cardsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cartes',
      one: '1 carte',
    );
    return '$_temp0';
  }

  @override
  String packsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count boosters',
      one: '1 booster',
    );
    return '$_temp0';
  }

  @override
  String draftHeader(int round, int rounds, int pick) {
    return 'Ronde $round/$rounds · Choix $pick';
  }

  @override
  String get draftDone => 'Draft terminé';

  @override
  String get yourPool => 'Votre pool';

  @override
  String get draftPoolSearchHint =>
      'Recherche : mots, mv>4, power=5, atk>=2000…';

  @override
  String get fieldLoyalty => 'Loyauté';

  @override
  String get termIs => 'est';

  @override
  String get termIsNot => 'n\'est pas';

  @override
  String get termHas => 'a';

  @override
  String get termHasNot => 'n\'a pas';

  @override
  String get termExactly => 'exactement';

  @override
  String get termWithin => 'parmi';

  @override
  String get autoFit =>
      'Automatique : les cartes remplissent la place au-dessus du pool';

  @override
  String get searchWords => 'Mots du nom ou du texte';

  @override
  String get addCondition => 'Ajouter une condition';

  @override
  String get emptyPile => 'Déposez des cartes ici';

  @override
  String get newRow => 'Nouvelle rangée de piles';

  @override
  String get trashPile => 'Défausse';

  @override
  String get holdToMovePile =>
      'Maintenez pour déplacer toute la pile vers une autre rangée';

  @override
  String pileOf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cartes',
      one: '1 carte',
      zero: 'Pile vide',
    );
    return '$_temp0';
  }

  @override
  String get restart => 'Recommencer';

  @override
  String get exitGame => 'Quitter';

  @override
  String get exitTitle => 'Quitter ?';

  @override
  String get exitSealed =>
      'Ce pool scellé disparaît en partant : ses cartes ne sont pas gardées. Quitter quand même ?';

  @override
  String get exitDraft =>
      'Ce draft s\'arrête ici : vos choix ne sont pas gardés. Quitter quand même ?';

  @override
  String get exitDraftDone =>
      'Ce pool drafté n\'est pas gardé une fois quitté. Quitter quand même ?';

  @override
  String get rarityCommon => 'Commune';

  @override
  String get rarityUncommon => 'Peu commune';

  @override
  String get rarityRare => 'Rare';

  @override
  String get rarityMythic => 'Rare mythique';

  @override
  String get raritySuperRare => 'Super rare';

  @override
  String get rarityUltraRare => 'Ultra rare';

  @override
  String get raritySecretRare => 'Secret rare';

  @override
  String get raritySpecial => 'Spéciale';

  @override
  String get foil => 'Premium';

  @override
  String get searchSets => 'Rechercher une extension';

  @override
  String get boosterPlay => 'Booster de jeu';

  @override
  String get boosterDraft => 'Booster de draft';

  @override
  String get boosterStandard => 'Booster';

  @override
  String get boosterSet => 'Booster d\'extension';

  @override
  String get boosterCollector => 'Booster collector';

  @override
  String get tabCubes => 'Cubes';

  @override
  String get importCubeCobra => 'Importer depuis CubeCobra';

  @override
  String get importCubeFile => 'Importer une liste';

  @override
  String get cubeCobraIdLabel => 'ID ou lien du cube CubeCobra';

  @override
  String get noCubesMtg =>
      'Aucun cube. Importez-en un depuis CubeCobra avec son ID (ex. « vintage ») ; il est ensuite enregistré sur cet appareil et jouable hors ligne.';

  @override
  String get noCubesYgo =>
      'Aucun cube. Importez un fichier .ydk ou un fichier texte avec un nom de carte par ligne (français ou anglais).';

  @override
  String cubeImported(String name, int count) {
    return 'Cube « $name » importé : $count cartes';
  }

  @override
  String unresolvedCards(int count, String examples) {
    return '$count lignes non reconnues : $examples';
  }

  @override
  String importFailed(String error) {
    return 'Échec de l\'import : $error';
  }

  @override
  String poolTooSmall(int packs, int packSize, int needed) {
    return 'Ce pool peut fournir $packs boosters de $packSize cartes ; ce mode en demande $needed. Donnez plus d\'exemplaires aux cartes limitées, ou rendez-en certaines illimitées.';
  }

  @override
  String get poolOpen => 'Ouvert';

  @override
  String get poolClosed => 'Fermé';

  @override
  String get poolCustom => 'Personnalisé';

  @override
  String get poolOpenDescription =>
      'Préréglage : toutes les cartes en illimité, comme dans des boosters';

  @override
  String get poolClosedDescription =>
      'Préréglage : chaque carte un nombre fixe de fois, comme dans un cube. Chaque emplacement pioche dans les exemplaires restants, donc le plus rare limite le nombre de boosters';

  @override
  String copiesPerCard(int count) {
    return '$count × chaque carte';
  }

  @override
  String get editPool => 'Modifier';

  @override
  String get createPool => 'Créer un pool';

  @override
  String get noPools =>
      'Aucun pool pour l\'instant. Un pool est la liste de cartes dont on ouvre les boosters et avec laquelle on joue en scellé et en draft : créez-en un vide, à partir d\'une extension ou d\'un cube, puis ajustez-le dans son éditeur.';

  @override
  String get poolEmpty => 'Pool vide';

  @override
  String get poolFromSet => 'À partir d\'une extension';

  @override
  String get poolFromCube => 'À partir d\'un cube';

  @override
  String get poolNoSources => 'Aucune carte pour l\'instant';

  @override
  String get poolEmptyHint =>
      'Ce pool n\'a pas encore de cartes. Modifiez-le pour ajouter une extension ou un cube.';

  @override
  String packsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count boosters restants',
      one: '1 booster restant',
    );
    return '$_temp0';
  }

  @override
  String get duplicatePool => 'Dupliquer';

  @override
  String get deletePool => 'Supprimer le pool';

  @override
  String copyOf(String name) {
    return '$name (copie)';
  }

  @override
  String get renamePool => 'Renommer';

  @override
  String get apply => 'Appliquer';

  @override
  String get addSource => 'Ajouter une extension ou un cube';

  @override
  String get poolSources => 'Cartes de';

  @override
  String get poolCopies => 'Exemplaires';

  @override
  String get copiesByCard => 'Carte par carte…';

  @override
  String get copiesHint => 'Touchez une carte pour fixer ses exemplaires.';

  @override
  String get randomPacks => 'Boosters aléatoires';

  @override
  String cardsUnplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cartes ne correspondent à aucun emplacement',
      one: '1 carte ne correspond à aucun emplacement',
    );
    return '$_temp0';
  }

  @override
  String presetDropsChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ce préréglage annule les $count cartes que vous avez modifiées.',
      one: 'Ce préréglage annule la carte que vous avez modifiée.',
    );
    return '$_temp0';
  }

  @override
  String get resetCards => 'Remettre toutes les cartes au préréglage';

  @override
  String get packsUnlimited => 'Boosters illimités';

  @override
  String packsAvailable(int count, int packSize) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count boosters',
      one: '1 booster',
    );
    return '$_temp0 de $packSize cartes disponibles';
  }

  @override
  String cardsChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cartes modifiées',
      one: '1 carte modifiée',
    );
    return '$_temp0';
  }

  @override
  String get searchCards => 'Rechercher des cartes';

  @override
  String listedTimes(int count) {
    return 'listée $count ×';
  }

  @override
  String get unlimitedCopies => 'Exemplaires illimités';

  @override
  String copiesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exemplaires',
      one: '1 exemplaire',
      zero: 'Exclue',
    );
    return '$_temp0';
  }

  @override
  String get deleteCube => 'Supprimer le cube';

  @override
  String get cancel => 'Annuler';

  @override
  String get import => 'Importer';

  @override
  String get settings => 'Paramètres';

  @override
  String get settingsGeneral => 'Général';

  @override
  String get settingsCards => 'Cartes';

  @override
  String get settingsOpening => 'Ouverture';

  @override
  String get ygoKindsSection => 'Cadres';

  @override
  String get ygoNormalEffectSetting => 'Distinguer les cadres de monstres';

  @override
  String get ygoNormalEffectHint =>
      'Au tri, au regroupement ou au filtrage par cadre, les monstres se séparent en monstres normaux, à effet, rituels, fusion, synchro, xyz et lien.';

  @override
  String get kindRitual => 'Monstre Rituel';

  @override
  String get kindFusion => 'Monstre Fusion';

  @override
  String get kindSynchro => 'Monstre Synchro';

  @override
  String get kindXyz => 'Monstre Xyz';

  @override
  String get kindLink => 'Monstre Lien';

  @override
  String get kindNormal => 'Monstre normal';

  @override
  String get kindEffect => 'Monstre à effet';

  @override
  String get languagesSection => 'Langues';

  @override
  String get cardImagesSetting => 'Images des cartes';

  @override
  String get cardImagesOnline => 'Télécharger en ligne';

  @override
  String get sortBy => 'Trier par';

  @override
  String get stackBy => 'Empiler par';

  @override
  String get sortName => 'Nom';

  @override
  String get sortRarity => 'Rareté';

  @override
  String get sortManaValue => 'Valeur de mana';

  @override
  String get sortColor => 'Couleur';

  @override
  String get sortType => 'Type';

  @override
  String get sortPower => 'Force';

  @override
  String get sortToughness => 'Endurance';

  @override
  String get sortCollector => 'Numéro de collection';

  @override
  String get sortLevel => 'Niveau / Rang';

  @override
  String get sortAtk => 'ATK';

  @override
  String get sortDef => 'DEF';

  @override
  String get sortAttribute => 'Attribut';

  @override
  String get sortRace => 'Type';

  @override
  String get sortFrame => 'Cadre';

  @override
  String get sortArchetype => 'Archétype';

  @override
  String get filters => 'Filtres';

  @override
  String get clearFilters => 'Effacer les filtres';

  @override
  String get poolStats => 'Statistiques';

  @override
  String get statsAsfans => 'Asfans';

  @override
  String get statsAsfansHint =>
      'Le nombre de cartes qu\'un joueur s\'attend à ouvrir, par groupe : dans un booster, ou sur tous les boosters d\'un format. L\'épuisement des exemplaires n\'est pas compté.';

  @override
  String get asfanFor => 'Pour';

  @override
  String asfanBooster(String name) {
    return 'Un booster · $name';
  }

  @override
  String get asfanColumn => 'Asfan';

  @override
  String get statsShare => 'Part';

  @override
  String get asfanNone => 'Ce pool n\'a pas encore de booster à ouvrir.';

  @override
  String get statsKeyNumbers => 'Chiffres clés';

  @override
  String get statsCards => 'Cartes';

  @override
  String get statsWithDetails => 'Avec détails';

  @override
  String statsAverageOf(String name) {
    return 'Moy. $name';
  }

  @override
  String statsMedianOf(String name) {
    return 'Médiane $name';
  }

  @override
  String get statsSummary => 'Résumé';

  @override
  String get statsOverview => 'Vue d\'ensemble';

  @override
  String get statsAverages => 'Moyennes';

  @override
  String get statsTable => 'Tableau';

  @override
  String get statsAveragesHint =>
      'Les moyennes d\'une caractéristique sur les cartes qui l\'ont, par groupe.';

  @override
  String get statsTableHint =>
      'Nombre et part des cartes selon deux regroupements. Cliquez une case pour lister ses cartes.';

  @override
  String get statsCharacteristic => 'Caractéristique';

  @override
  String get statsRows => 'Lignes';

  @override
  String get statsColumns => 'Colonnes';

  @override
  String get statsPercentOf => 'Pourcentage de';

  @override
  String get percentTotal => 'Total';

  @override
  String get percentRow => 'Ligne';

  @override
  String get percentColumn => 'Colonne';

  @override
  String get percentNone => 'Aucun';

  @override
  String get statMean => 'Moyenne';

  @override
  String get statMedian => 'Médiane';

  @override
  String get statDeviation => 'Écart type';

  @override
  String get statCount => 'Nombre';

  @override
  String get statSum => 'Somme';

  @override
  String get statsAllCards => 'Toutes les cartes';

  @override
  String get statsScore => 'Note';

  @override
  String cardsShown(int shown, int total) {
    return '$shown cartes sur $total';
  }

  @override
  String cardDataMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cartes sans détails',
      one: '1 carte sans détails',
    );
    return '$_temp0';
  }

  @override
  String get fetchCardData => 'Télécharger les détails des cartes';

  @override
  String get fetchingCardData => 'Téléchargement des détails…';

  @override
  String get fetchCardDataFailed =>
      'Téléchargement impossible. Vérifiez la connexion et réessayez.';

  @override
  String averageValue(String value) {
    return 'Moyenne $value';
  }

  @override
  String highestValue(String value) {
    return 'Maximum $value';
  }

  @override
  String knownOf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cartes avec une valeur',
      one: '1 carte avec une valeur',
    );
    return '$_temp0';
  }

  @override
  String get facetRarity => 'Rareté';

  @override
  String get facetColor => 'Couleur';

  @override
  String get facetColorIdentity => 'Identité de couleur';

  @override
  String get facetType => 'Type';

  @override
  String get facetSubtype => 'Sous-type';

  @override
  String get facetKeyword => 'Mot-clé';

  @override
  String get facetManaValue => 'Valeur de mana';

  @override
  String get facetSet => 'Extension';

  @override
  String get facetKind => 'Cadre';

  @override
  String get facetCategory => 'Catégorie de monstre';

  @override
  String get facetAttribute => 'Attribut';

  @override
  String get facetRace => 'Type';

  @override
  String get facetProperty => 'Propriété Magie / Piège';

  @override
  String get facetArchetype => 'Archétype';

  @override
  String get facetLevel => 'Niveau / Rang';

  @override
  String get facetLinkRating => 'Classification Lien';

  @override
  String get facetAtk => 'ATK';

  @override
  String get facetDef => 'DEF';

  @override
  String get metricManaCurve => 'Courbe de mana';

  @override
  String get metricColors => 'Couleurs';

  @override
  String get metricColorIdentity => 'Identité de couleur';

  @override
  String get metricColorCount => 'Mono, multi, incolore';

  @override
  String get metricDevotion => 'Dévotion (symboles de mana colorés)';

  @override
  String get metricTypes => 'Types de carte';

  @override
  String get metricSubtypes => 'Sous-types principaux';

  @override
  String get metricKeywords => 'Mots-clés principaux';

  @override
  String get metricCreatureSize => 'Tailles des créatures (force/endurance)';

  @override
  String get metricRarity => 'Rareté';

  @override
  String get metricFoil => 'Premium';

  @override
  String get metricSets => 'Extensions';

  @override
  String get metricKind => 'Cadres';

  @override
  String get metricCategories => 'Catégories de monstres';

  @override
  String get metricLevels => 'Niveaux';

  @override
  String get metricRanks => 'Rangs';

  @override
  String get metricLinkRatings => 'Classifications Lien';

  @override
  String get metricAttributes => 'Attributs';

  @override
  String get metricRaces => 'Types';

  @override
  String get metricAtk => 'ATK';

  @override
  String get metricDef => 'DEF';

  @override
  String get metricArchetypes => 'Archétypes principaux';

  @override
  String get metricProperties => 'Propriétés des Magies et Pièges';

  @override
  String get colorWhite => 'Blanc';

  @override
  String get colorBlue => 'Bleu';

  @override
  String get colorBlack => 'Noir';

  @override
  String get colorRed => 'Rouge';

  @override
  String get colorGreen => 'Vert';

  @override
  String get colorless => 'Incolore';

  @override
  String get monoColored => 'Monocolore';

  @override
  String get multiColored => 'Multicolore';

  @override
  String get kindMonster => 'Monstre';

  @override
  String get kindSpell => 'Magie';

  @override
  String get kindTrap => 'Piège';

  @override
  String get kindSkill => 'Compétence';

  @override
  String get fieldSupertype => 'Supertype';

  @override
  String get fieldName => 'Nom';

  @override
  String get noArchetype => 'Sans archétype';

  @override
  String get nonFoil => 'Non premium';

  @override
  String get advancedSearch => 'Recherche avancée';

  @override
  String pickedCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cartes choisies',
      one: '1 carte choisie',
    );
    return '$_temp0';
  }

  @override
  String get searchOnline => 'Rechercher des cartes en ligne';

  @override
  String get searchHint => 'Nom ou texte';

  @override
  String get searchButton => 'Rechercher';

  @override
  String get noResults => 'Aucune carte trouvée.';

  @override
  String get moreResults =>
      'Il y a d\'autres résultats : affinez la recherche.';

  @override
  String get sideboard => 'Réserve';

  @override
  String get mainboard => 'Deck';

  @override
  String get moveToSideboard => 'Mettre en réserve';

  @override
  String get moveToMainboard => 'Remettre dans le deck';

  @override
  String get showSideboard => 'Afficher la réserve';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sélectionnées',
      one: '1 sélectionnée',
      zero: 'Aucune sélection',
    );
    return '$_temp0';
  }

  @override
  String get addSelected => 'Ajouter au pool';

  @override
  String searchFailed(String error) {
    return 'Recherche impossible : $error';
  }

  @override
  String get slotName => 'Nom de l\'emplacement (facultatif)';

  @override
  String get boosterPicture => 'Image du booster';

  @override
  String get oddPictureTitle => 'Pas la forme d\'un booster';

  @override
  String get oddPictureBody =>
      'Cette image n\'a pas les proportions habituelles d\'un booster. L\'utiliser telle quelle, ou l\'imprimer sur un booster sous le nom du pool ?';

  @override
  String get useAnyway => 'L\'utiliser quand même';

  @override
  String get printOnPack => 'L\'imprimer sur un booster';

  @override
  String get tabPool => 'Pool';

  @override
  String get tabBooster => 'Booster';

  @override
  String get tabTransfer => 'Import / export';

  @override
  String get editCard => 'Modifier la carte';

  @override
  String get newCustomCard => 'Nouvelle carte personnalisée';

  @override
  String get cardName => 'Nom de la carte';

  @override
  String get editCardHint =>
      'Changez n\'importe quel champ pour ce pool ; l\'original reste et revient à la demande.';

  @override
  String revertField(String value) {
    return 'Revenir à l\'original : $value';
  }

  @override
  String get fieldEmpty => '(aucun)';

  @override
  String get customOption => 'Personnalisé…';

  @override
  String get linkMarkersTitle => 'Flèches Lien';

  @override
  String get close => 'Fermer';

  @override
  String get noDetailsHint =>
      'Aucun détail n\'a été récupéré pour cette carte : remplissez-les, préremplissez-les depuis une autre impression, ou récupérez-les.';

  @override
  String get fetchDetails => 'Récupérer';

  @override
  String get detailsFetched => 'Détails récupérés : rouvrez la carte.';

  @override
  String get detailsNotFound => 'Aucun détail trouvé pour cette carte.';

  @override
  String get saveRender => 'Enregistrer le rendu';

  @override
  String get saveRenderHint =>
      'Garde les champs et une image de la carte dessinée comme image de cette carte ; son impression revient depuis le choix d\'illustration.';

  @override
  String get searchChoice => 'Rechercher…';

  @override
  String get prefillFromVersion => 'Préremplir depuis une version';

  @override
  String get prefillField => 'Prendre ce champ d\'une autre version';

  @override
  String get pickFieldValue => 'Choisir parmi les versions et les langues';

  @override
  String get latestText => 'Texte actuel';

  @override
  String get prefillTitle => 'Remplacer les étiquettes et emplacements ?';

  @override
  String get prefillNoChange => 'Cette version se lit pareil.';

  @override
  String get prefillSame => 'Identique';

  @override
  String get addWord => 'Ajouter…';

  @override
  String get typeLine => 'Ligne de type';

  @override
  String customOptionTitle(String field) {
    return 'Nouveau $field';
  }

  @override
  String noTextInLanguage(String wanted, String shown) {
    return 'Pas de texte en $wanted : celui en $shown est affiché.';
  }

  @override
  String get markerQualitySetting => 'Marque des cartes colorée selon';

  @override
  String get exportPool => 'Exporter vers un fichier';

  @override
  String get exportPoolHint =>
      'Enregistre les sources, étiquettes, boosters, formats, exemplaires et illustrations choisies du pool dans un fichier à emporter ailleurs. Une image à vous reste sur cet appareil.';

  @override
  String get exportPoolDone => 'Pool exporté';

  @override
  String get importPool => 'Importer depuis un fichier';

  @override
  String get importPoolHint =>
      'Remplace ce pool par le contenu du fichier, nom compris. Le pool garde sa place dans la liste.';

  @override
  String importPoolConfirm(String name) {
    return 'Remplacer ce pool par « $name » ?';
  }

  @override
  String importPoolWrongGame(String game) {
    return 'Ce fichier contient un pool $game.';
  }

  @override
  String get importPoolInvalid => 'Ce n\'est pas un fichier de pool Opack.';

  @override
  String get boosterPictureHint =>
      'Le paquet montré à l\'ouverture : l\'image de l\'extension, ou une des vôtres.';

  @override
  String get choosePicture => 'Choisir une image';

  @override
  String get removePicture => 'Revenir à l\'image de l\'extension';

  @override
  String get rarityColorsSetting => 'Couleurs des raretés';

  @override
  String get rarityColorsHint =>
      'La couleur de la marque et du tier de chaque rareté. Touchez-en une pour la changer.';

  @override
  String get colorDefault => 'Par défaut';

  @override
  String get colorReset => 'Revenir à la couleur par défaut';

  @override
  String get gameOpc => 'One Piece Card Game';

  @override
  String get rarityLeader => 'Leader';

  @override
  String get rarityParallel => 'Art parallèle';

  @override
  String get rarityManga => 'Art manga';

  @override
  String get rarityTreasure => 'Treasure rare';

  @override
  String get facetPrintedRarity => 'Rareté imprimée';

  @override
  String get noCubesOpc =>
      'Aucun cube. Importez un fichier texte avec une carte par ligne, par nom ou par code (ex. « OP01-001 »).';

  @override
  String get facetCost => 'Coût';

  @override
  String get facetCounter => 'Contre';

  @override
  String get metricCostCurve => 'Courbe de coût';

  @override
  String get metricPower => 'Puissance';

  @override
  String get metricCounters => 'Contres';

  @override
  String get metricLife => 'Vie des leaders';

  @override
  String get groupWhichQuality => 'Grouper selon quelle qualité ?';

  @override
  String get allQualities => 'Toutes les qualités';

  @override
  String get valueCopies => 'Exemplaires de chaque carte portant cette valeur';

  @override
  String get valueCopiesHint =>
      '× fixe le nombre d\'exemplaires de chaque carte portant cette valeur (— : le nombre du pool, ∞ : illimité). Le nombre propre à une carte l\'emporte.';

  @override
  String get batchImport => 'Import en lot';

  @override
  String get batchImportHint =>
      'Collez une liste, une carte par ligne (« 1 Nom » ou juste « Nom »). Chaque ligne est cherchée en ligne ; la carte nommée exactement comme elle l\'emporte, sinon la première trouvée.';

  @override
  String get batchLookUp => 'Chercher';

  @override
  String batchFound(int found, int unknown) {
    String _temp0 = intl.Intl.pluralLogic(
      found,
      locale: localeName,
      other: '$found cartes trouvées',
      one: '1 carte trouvée',
      zero: 'Aucune carte trouvée',
    );
    String _temp1 = intl.Intl.pluralLogic(
      unknown,
      locale: localeName,
      other: '$unknown lignes inconnues',
      one: '1 ligne inconnue',
      zero: 'toutes les lignes reconnues',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get batchTags => 'Tags pour tout le lot';

  @override
  String get batchTagsHint =>
      'Chaque carte importée reçoit chaque tag coché ; saisissez un nom pour en créer un.';

  @override
  String get batchAdd => 'Ajouter au pool';

  @override
  String get cardSpacing => 'Espacement des cartes';

  @override
  String get editQualityTitle => 'Modifier la qualité';

  @override
  String get deleteQuality => 'Supprimer la qualité';

  @override
  String deleteQualityTitle(String quality) {
    return 'Supprimer la qualité $quality ?';
  }

  @override
  String get deleteQualityAffects =>
      'Toutes ses valeurs disparaissent, et les cartes les perdent. Les emplacements de booster qui en tiraient perdent cette option.';

  @override
  String get deleteValue => 'Supprimer la valeur';

  @override
  String get qualityValuesHintAscending =>
      'La plus basse en premier, dans l\'ordre où elles s\'afficheront.';

  @override
  String get qualityOrder => 'Ordre des valeurs';

  @override
  String get orderDescending => 'Meilleure en premier';

  @override
  String get orderAscending => 'Plus basse en premier';

  @override
  String get rarityMarkerSetting => 'Marque de rareté';

  @override
  String get rarityMarkerNone => 'Aucune';

  @override
  String get rarityMarkerBorder => 'Bordure colorée';

  @override
  String get rarityMarkerDot => 'Petit point en bas';

  @override
  String get tagsHint =>
      'Un tag est un trait oui/non, comme porter la barbe : une carte porte autant de tags qu\'elle veut.';

  @override
  String get qualitiesTitle => 'Qualités';

  @override
  String get qualitiesHint =>
      'Une qualité est un trait à une valeur parmi plusieurs, comme la couleur des cheveux : une carte en porte une valeur, ou aucune. Les valeurs sont classées, la meilleure en premier, chacune avec une couleur.';

  @override
  String get addValue => 'Ajouter une valeur';

  @override
  String get valueName => 'Valeur';

  @override
  String get valueColor => 'Couleur';

  @override
  String get hoverPreviewSizeSetting => 'Aperçu au survol d\'une carte';

  @override
  String get hoverPreviewNone => 'Aucun aperçu';

  @override
  String get copiesBadgeSetting =>
      'Badge d\'exemplaires sur les images de cartes';

  @override
  String get copiesBadgeNone => 'Jamais';

  @override
  String get copiesBadgeChanged =>
      'Seulement sur les cartes modifiées par rapport au préréglage';

  @override
  String get copiesBadgeAlways => 'Toujours';

  @override
  String get hoverPreviewNormal => 'À côté du pointeur';

  @override
  String get hoverPreviewLarge => 'À côté du pointeur, plus grand';

  @override
  String get hoverPreviewFullscreen => 'Plein écran';

  @override
  String get collapse => 'Replier';

  @override
  String get expand => 'Déplier';

  @override
  String get cardSize => 'Taille des cartes';

  @override
  String get newQualityTitle => 'Ajouter une qualité';

  @override
  String get newQualityHint =>
      'Une qualité est un ensemble de valeurs exclusives dont une carte porte une seule, comme une rareté. Ses valeurs sont classées, la meilleure en premier.';

  @override
  String get qualityName => 'Nom de la qualité';

  @override
  String get qualityValues => 'Valeurs';

  @override
  String get qualityValuesHint => 'Une par ligne, la meilleure en premier.';

  @override
  String get tierlist => 'Tierlist';

  @override
  String get tierlistQuality => 'Qualité';

  @override
  String get wheel => 'Roue';

  @override
  String get wheelHint =>
      'Maintenez le milieu d\'une carte, glissez vers une valeur, relâchez. Le milieu retire la valeur.';

  @override
  String get tierlistGroup => 'Cartes';

  @override
  String get allCards => 'Toutes les cartes';

  @override
  String get newQuality => 'Nouvelle qualité…';

  @override
  String get noQualityYet => 'aucune';

  @override
  String get tierlistNoQuality =>
      'Choisissez la qualité selon laquelle trier les cartes, ou créez-en une : chacune de ses valeurs devient un tier.';

  @override
  String get addTier => 'Ajouter un tier';

  @override
  String get tierlistFeedHint =>
      'Glissez une carte vers un tier pour lui donner cette valeur ; déposez-la ici pour la lui retirer. Ctrl+Z annule.';

  @override
  String get plainTags => 'Autres tags';

  @override
  String get tagBaskets => 'Paniers de tags';

  @override
  String get tagModes => 'Tags et valeurs';

  @override
  String get basketsHint =>
      'Glissez une carte sur un panier pour lui donner ce tag. Ctrl+Z annule le dernier dépôt.';

  @override
  String get undo => 'Annuler';

  @override
  String get cardsPerRow => 'Par ligne';

  @override
  String get columnsAuto => 'auto';

  @override
  String get fewerPerRow => 'Moins de cartes par ligne';

  @override
  String get morePerRow => 'Plus de cartes par ligne';

  @override
  String get poolDetails => 'Détails du pool';

  @override
  String get tagChipHint =>
      'Touchez un tag pour choisir ses cartes dans l\'éditeur.';

  @override
  String get searchPanel => 'Chercher des cartes à ajouter';

  @override
  String get searchPanelHint =>
      'Touchez une carte pour l\'ajouter au pool ; touchez-la encore pour la retirer.';

  @override
  String get cardInPool => 'Dans le pool';

  @override
  String get cardFromSource => 'Issue d\'une extension ou d\'un cube du pool';

  @override
  String get viewList => 'Liste';

  @override
  String get viewGallery => 'Galerie';

  @override
  String get viewStacks => 'Piles';

  @override
  String get viewSpoiler => 'Spoiler';

  @override
  String get facetTag => 'Étiquette';

  @override
  String get metricTags => 'Étiquettes';

  @override
  String get boosterComposition => 'Composition du booster';

  @override
  String get bestVersions => 'Distribuer les versions les plus précieuses';

  @override
  String get bestVersionsHint =>
      'Chaque carte tirée est remplacée par la version la plus rare de la même carte dans le pool';

  @override
  String slotRow(int count, String tag) {
    return '$count × $tag';
  }

  @override
  String slotCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cartes',
      one: '1 carte',
      zero: 'aucune carte',
    );
    return '$_temp0';
  }

  @override
  String get addSlot => 'Ajouter un emplacement';

  @override
  String get slotCount => 'Cartes par booster';

  @override
  String get poolTags => 'Étiquettes';

  @override
  String get newTag => 'Nouvelle étiquette';

  @override
  String get tagName => 'Nom de l\'étiquette';

  @override
  String get deleteTag => 'Supprimer l\'étiquette';

  @override
  String get tagCardsAction => 'Étiqueter des cartes';

  @override
  String taggingTitle(String tag) {
    return 'Étiquetage : $tag';
  }

  @override
  String get taggingHint =>
      'Touchez les cartes pour ajouter ou retirer l\'étiquette. Vert : ajoutée, rouge : retirée, bleu : conservée, gris : sans étiquette.';

  @override
  String get cardTags => 'Étiquettes de cette carte';

  @override
  String get noUserSlots =>
      'Aucun emplacement à vous pour l\'instant. Un emplacement tire des cartes d\'une ou plusieurs étiquettes, chacune avec sa probabilité.';

  @override
  String get editSlot => 'Modifier l\'emplacement';

  @override
  String get deleteSlot => 'Supprimer l\'emplacement';

  @override
  String get slotOptions => 'Tirer parmi (au hasard)';

  @override
  String get addOption => 'Ajouter une option';

  @override
  String get groupBy => 'Grouper par';

  @override
  String get viewOptions => 'Tri, regroupement et filtres';

  @override
  String get sizeOptions => 'Taille et espacement des cartes';

  @override
  String filtersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filtres',
      one: '1 filtre',
    );
    return '$_temp0';
  }

  @override
  String get groupNone => 'Sans regroupement';

  @override
  String get thenBy => 'Puis par';

  @override
  String get noSecondary => '—';

  @override
  String get noTagGroup => 'Sans étiquette';

  @override
  String deleteTagTitle(String tag) {
    return 'Supprimer l\'étiquette $tag ?';
  }

  @override
  String get deleteTagAffects =>
      'Ces emplacements de booster en tirent des cartes et vont changer :';

  @override
  String get prefillFrom => 'Préremplir à nouveau';

  @override
  String get prefillHint =>
      'Remplace toutes les étiquettes et tous les emplacements par le booster d\'une extension ou des boosters aléatoires. Vos étiquettes et emplacements sont perdus.';

  @override
  String prefillWarning(int slots, int tags) {
    return 'Le pool reçoit $slots emplacements et $tags étiquettes de ce préremplissage ; les actuels sont abandonnés.';
  }

  @override
  String get formats => 'Formats';

  @override
  String get newFormat => 'Nouveau format';

  @override
  String get formatName => 'Nom du format';

  @override
  String get formatKind => 'Joué en';

  @override
  String get deleteFormat => 'Supprimer le format';

  @override
  String get chooseFormat => 'Choisissez un format';

  @override
  String get rounds => 'Boosters, dans l\'ordre';

  @override
  String get addRound => 'Ajouter un booster';

  @override
  String roundNumber(int number) {
    return 'Booster $number';
  }

  @override
  String get picksPerPass => 'Cartes prises par passage';

  @override
  String get burnPerPass => 'Cartes brûlées par passage';

  @override
  String get boosterKinds => 'Boosters';

  @override
  String get newBooster => 'Nouveau booster';

  @override
  String get boosterName => 'Nom du booster';

  @override
  String get deleteBooster => 'Supprimer le booster';

  @override
  String pickPhase(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Prenez $count cartes',
      one: 'Prenez 1 carte',
    );
    return '$_temp0';
  }

  @override
  String burnPhase(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Brûlez $count cartes',
      one: 'Brûlez 1 carte',
    );
    return '$_temp0';
  }

  @override
  String formatSummary(String kind, int packs) {
    String _temp0 = intl.Intl.pluralLogic(
      packs,
      locale: localeName,
      other: '$packs boosters',
      one: '1 booster',
    );
    return '$kind · $_temp0';
  }

  @override
  String get cardTextSetting => 'Texte des cartes';

  @override
  String get textModePrinted => 'Tel qu\'imprimé dans l\'extension';

  @override
  String get textModeLatest => 'Dernière version (errata)';

  @override
  String get noCardText => 'Aucun texte disponible pour cette carte.';

  @override
  String textVersionsCount(int count) {
    return '$count versions — touchez-en une pour l\'utiliser pour cette carte';
  }

  @override
  String textVersionNumber(int number) {
    return 'Version $number';
  }

  @override
  String get textVersionLatest => 'Dernière';

  @override
  String get useDefaultVersion => 'Par défaut';

  @override
  String get swapArtwork => 'Changer la version';

  @override
  String get versionHint =>
      'La carte prend le code d\'extension de l\'impression et le texte qui y est imprimé dans la langue des données, et est redessinée.';

  @override
  String get versionsFailed => 'Les impressions n\'ont pas pu être récupérées.';

  @override
  String get noVersionFound =>
      'Aucune impression n\'est connue pour cette carte.';

  @override
  String get rendering => 'Dessin de la carte…';

  @override
  String get chooseArtwork => 'Changer l\'illustration';

  @override
  String get noArtworkFound =>
      'Aucune autre illustration n\'est connue pour cette carte.';

  @override
  String get artworksFailed =>
      'Les illustrations n\'ont pas pu être récupérées.';

  @override
  String get uploadArtwork => 'Image personnelle';

  @override
  String get cropArtworkTitle => 'Cadrer l\'illustration';

  @override
  String get cropArtworkHint =>
      'Déplacez et zoomez : ce que montre le carré est l\'illustration.';

  @override
  String get artworkOwn => 'Illustration d\'origine';

  @override
  String get artworkChosen => 'Choisie';

  @override
  String get noOtherArtwork =>
      'Aucune autre illustration trouvée pour cette carte.';

  @override
  String artworkLoadFailed(String error) {
    return 'Impossible de charger les illustrations : $error';
  }

  @override
  String get selectionTags => 'Modifier les étiquettes…';

  @override
  String get selectionDetails => 'Détails de la carte';

  @override
  String get selectionAll => 'Sélectionner toutes les cartes affichées';

  @override
  String get selectionClear => 'Effacer la sélection';

  @override
  String get batchTabList => 'Liste';

  @override
  String get batchTabOptions => 'Options';

  @override
  String get batchQualities => 'Qualités pour tout le lot';

  @override
  String get batchQualitiesHint =>
      'Chaque carte importée prend la valeur choisie pour une qualité, à la place de celle qu\'elle avait ; sans choix, la qualité n\'est pas touchée.';

  @override
  String get batchRarities => 'Importer les raretés';

  @override
  String get batchRaritiesHint =>
      'Chaque carte rejoint l\'étiquette de sa rareté, pour que les boosters construits sur les raretés la distribuent. Désactivé, les cartes n\'arrivent qu\'avec les étiquettes et valeurs ci-dessus.';

  @override
  String get updatesSection => 'Mises à jour';

  @override
  String updateCurrentVersion(String version) {
    return 'Opack $version';
  }

  @override
  String updateAvailable(String version) {
    return 'La version $version est disponible';
  }

  @override
  String get updateUpToDate => 'C\'est la dernière version';

  @override
  String get updateDebugBuild =>
      'Version de débogage : seules les versions publiées cherchent les mises à jour';

  @override
  String get updateChecking => 'Vérification…';

  @override
  String updateCheckFailed(String error) {
    return 'Impossible de vérifier les mises à jour : $error';
  }

  @override
  String get updateCheckNow => 'Vérifier';

  @override
  String get updateCheckAtLaunch => 'Vérifier les mises à jour au démarrage';

  @override
  String get updateDownload => 'Télécharger';

  @override
  String get updateSkip => 'Ignorer cette version';

  @override
  String updateOpenFailed(String url) {
    return 'Impossible d\'ouvrir $url';
  }

  @override
  String get updateInstall => 'Installer et redémarrer';

  @override
  String updateInstalling(String version) {
    return 'Mise à jour vers $version';
  }

  @override
  String get updateDownloading => 'Téléchargement de la mise à jour…';

  @override
  String get updateRestarting => 'Redémarrage de l\'application…';

  @override
  String updateInstallFailed(String error) {
    return 'La mise à jour n\'a pas pu être installée : $error. Vous pouvez la télécharger et remplacer l\'application à la main.';
  }

  @override
  String get generatedCardsSetting => 'Dessiner les cartes Yu-Gi-Oh! modifiées';

  @override
  String get generatedCardsHint =>
      'Une carte dont les champs ont été modifiés pour un pool est dessinée d\'après ses détails au lieu de son scan.';

  @override
  String get editOnCardHint =>
      'Cliquez sur une partie de la carte pour la modifier.';

  @override
  String get exportCardList => 'Exporter en liste de cartes';

  @override
  String get copyCardList => 'Copier la liste de cartes';

  @override
  String get copyCardListDone => 'Liste de cartes copiée';

  @override
  String get exportCardListHint =>
      'Enregistre les cartes en texte simple, une par ligne avec ses exemplaires (« 3 Nom »), pour un outil de deck ou l\'import par lot. Les étiquettes, boosters et formats n\'y sont pas.';

  @override
  String get exportCardListDone => 'Liste de cartes exportée';

  @override
  String get fieldTribe => 'Tribu';

  @override
  String get fieldSpellKind => 'Genre';

  @override
  String get aboutSection => 'À propos';

  @override
  String get creditsTitle => 'Licences et crédits';

  @override
  String get creditsHint =>
      'D\'où viennent les données, images, cadres et polices des cartes, et les licences de ce avec quoi l\'application est faite.';

  @override
  String get creditsLegalese =>
      'Un outil de fan non officiel, sans lien avec les éditeurs des jeux ni approuvé par eux. Les jeux, leurs cadres de cartes, symboles et illustrations appartiennent à leurs propriétaires.';

  @override
  String get roomBrowserLink => 'Sans l\'application';

  @override
  String get roomBrowserHint =>
      'Un joueur du même réseau peut ouvrir ce lien dans un navigateur : une page légère pour rejoindre, ouvrir les boosters ou drafter, sans rien installer.';

  @override
  String get roomInternet => 'Joueurs ailleurs';

  @override
  String get roomInternetHint =>
      'Ouvre le salon aux joueurs qui ne sont pas sur votre réseau : ils reçoivent un lien web et jouent depuis un navigateur, ou le saisissent comme adresse dans l\'application.';

  @override
  String get roomInternetOpen => 'Ouvrir à Internet';

  @override
  String get roomInternetClose => 'Fermer le lien Internet';

  @override
  String get roomInternetOpening => 'Ouverture…';

  @override
  String get roomInternetConfirm =>
      'Le salon sera joignable de partout via localhost.run, un service de tunnel tiers : tout ce que les joueurs et vous échangez passe par lui, et toute personne ayant le lien et le code du salon peut rejoindre. Le lien fonctionne jusqu\'à ce que vous le fermiez ou quittiez le salon, et change à chaque fois.';

  @override
  String roomInternetFailed(String error) {
    return 'Le salon n\'a pas pu être ouvert à Internet : $error';
  }

  @override
  String get roomInternetDropped =>
      'Le lien Internet a été coupé. Ouvrez-le de nouveau pour un nouveau lien.';

  @override
  String get ready => 'Prêt';

  @override
  String get notReady => 'Pas prêt';

  @override
  String get readyAsk => 'Je suis prêt';

  @override
  String readyCount(int ready, int total) {
    return '$ready sur $total prêts';
  }

  @override
  String get roomWaitingReady =>
      'La partie pourra commencer quand tous les joueurs seront prêts.';
}
