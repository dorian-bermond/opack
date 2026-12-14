// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Opack';

  @override
  String get chooseGame => 'Choose a game';

  @override
  String get gameMtg => 'Magic: The Gathering';

  @override
  String get gameYgo => 'Yu-Gi-Oh!';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageFrench => 'Français';

  @override
  String get pictureLanguage => 'Card pictures language';

  @override
  String get dataLanguage => 'Card names and texts language';

  @override
  String get modeOpen => 'Open a pack';

  @override
  String get modeSealed => 'Sealed';

  @override
  String get modeDraft => 'Draft';

  @override
  String get playTogether => 'Play together';

  @override
  String get play => 'Play';

  @override
  String get playWho => 'Who plays?';

  @override
  String get playSolo => 'Solo';

  @override
  String get playSoloHint => 'You alone, bots in the other seats of a draft.';

  @override
  String get playHotseat => 'Hot seat';

  @override
  String get playHotseatHint =>
      'Several players on this device, taking it in turn.';

  @override
  String get playOnline => 'Online';

  @override
  String get playOnlineHint =>
      'A room others join from their device or browser; you play from this one too.';

  @override
  String get playFormat => 'Format';

  @override
  String get playSource => 'Boosters from';

  @override
  String get sourceSingle => 'Single set';

  @override
  String get sourceSingleHint => 'One pool, played by one of its formats.';

  @override
  String get sourceMultiple => 'Multiple sets';

  @override
  String get customFormat => 'Custom';

  @override
  String get chooseGameFirst => 'Choose what to play to start.';

  @override
  String get customFormatHint =>
      'Each booster is the one you choose for it, in order: any kind of booster of any pool of the game.';

  @override
  String get sourceChaos => 'Chaos';

  @override
  String get chaosHint =>
      'Each booster comes from a pool drawn at random among the ones ticked.';

  @override
  String get chaosPools => 'Pools to draw from';

  @override
  String get choosePool => 'Pool';

  @override
  String get noFormatOfKind =>
      'This pool has no format of that kind: add one from its formats page.';

  @override
  String get boostersPerPlayer => 'Boosters per player';

  @override
  String get draftRounds => 'Boosters per seat';

  @override
  String get startPlaying => 'Start';

  @override
  String get hostRoom => 'Host a room';

  @override
  String playerTurn(int player, int players) {
    return 'Player $player of $players';
  }

  @override
  String playerN(int n) {
    return 'Player $n';
  }

  @override
  String get takeDevice => 'Take the device; the others look away.';

  @override
  String get seatTableHint =>
      'Tap a seat, then another, to swap them; hold a seat to pick its color.';

  @override
  String get seatColorHint => 'Hold your seat to pick your color.';

  @override
  String get pickColor => 'Pick a color';

  @override
  String get theList => 'The List';

  @override
  String get unplacedTitle => 'Cards fitting no slot';

  @override
  String get unplacedHint =>
      'No slot of any booster pulls from a tag these cards carry, so they are never dealt. Tag them for a slot, or add a slot pulling from their tags.';

  @override
  String get unplacedNoTag => 'No tag';

  @override
  String get passDirection => 'The packs go this way on the first round';

  @override
  String get showMe => 'Show me';

  @override
  String get nextPlayer => 'Next player';

  @override
  String get finish => 'Finish';

  @override
  String get hotseatDone => 'Everyone has their pool.';

  @override
  String get backToPlay => 'Back to Play';

  @override
  String get joinRoom => 'Join a room';

  @override
  String get joinAgain => 'Try again';

  @override
  String get joinRoomHint =>
      'Someone hosts the game from a pool and gives you an address and a code: on the same Wi-Fi, or from anywhere with Tailscale.';

  @override
  String get hostRoomHint =>
      'Others on the same Wi-Fi join with the address and the code shown next; you play from this device too.';

  @override
  String get roomOpenHint =>
      'Give the players the address and the code. Start once everyone is in; the seats left are bots in a draft.';

  @override
  String get yourName => 'Your name';

  @override
  String get roomAddress => 'Address';

  @override
  String get shareRoom => 'Share the room';

  @override
  String get botBias => 'What the bot leans towards';

  @override
  String get botColors => 'Colors it favors';

  @override
  String get botStrength => 'How strongly';

  @override
  String get advancedSettings => 'Advanced settings';

  @override
  String get draftHistory => 'History';

  @override
  String get draftHistoryHint =>
      'A button to look back on every pack held, with the card taken from it.';

  @override
  String get draftWheelTitle => 'Wheel';

  @override
  String get draftWheelHint =>
      'An eye to show, after the pack, the cards others took from it since it was last held; those taken before it was first seen as unknown cards.';

  @override
  String get poolsOverviewHint =>
      'A button to look over everyone\'s pool at any time.';

  @override
  String get undoPickTitle => 'Cancel a pick';

  @override
  String get undoPickHint =>
      'A button (or Ctrl+Z) to take the last pick back while the pack is still in hand.';

  @override
  String get draftWheel =>
      'What went round: the cards others took from this pack since you last held it';

  @override
  String get poolsOverview => 'Everyone\'s pool';

  @override
  String get synchronousDraft => 'Synchronous draft';

  @override
  String get synchronousDraftHint =>
      'The packs move on together once everyone picked; off, each pack moves on as soon as its holder picked, and may queue up.';

  @override
  String get undoPick => 'Take the last pick back (Ctrl+Z)';

  @override
  String get nothingYet => 'Nothing yet';

  @override
  String packOfRound(int round, int pick) {
    return 'Round $round · Pack $pick';
  }

  @override
  String get botName => 'Name';

  @override
  String get botNameHint => 'Made up from its leaning until you write one';

  @override
  String botNameSlight(String thing) {
    return '$thing-curious';
  }

  @override
  String botNamePlain(String thing) {
    return '$thing fan';
  }

  @override
  String botNameStrong(String thing) {
    return '$thing-obsessed';
  }

  @override
  String get leansSlightly => 'Slightly favors';

  @override
  String get leansPlainly => 'Favors';

  @override
  String get leansStrongly => 'Strongly favors';

  @override
  String forcesCards(String cards) {
    return 'forces $cards';
  }

  @override
  String get botTags => 'Tags it favors';

  @override
  String get botTagsHint =>
      'A card carrying one of these tags of the pool is rated up.';

  @override
  String get botForced => 'Cards it forces';

  @override
  String get botForcedHint => 'Taken over anything else when seen in a pack.';

  @override
  String get botSearchCards => 'Find a card of the pools';

  @override
  String get botNoBias => 'No leaning';

  @override
  String get cubeCobraBotsSetting => 'Bots pick as CubeCobra\'s would';

  @override
  String get cubeCobraBotsHint =>
      'In a Magic draft, the bots ask CubeCobra\'s draft bot, a third-party service on the web, which card to take; off or unreachable, they take the best by rating.';

  @override
  String get addressLocal => 'Same Wi-Fi or hotspot';

  @override
  String get addressTailscale => 'Tailscale: works from anywhere';

  @override
  String get roomCode => 'Room code';

  @override
  String get noAddress => 'No network address found: is Wi-Fi on?';

  @override
  String get copy => 'Copy';

  @override
  String get players => 'Players';

  @override
  String get you => 'you';

  @override
  String get bot => 'bot';

  @override
  String get disconnected => 'disconnected';

  @override
  String get seats => 'Seats';

  @override
  String seatsCount(int count) {
    return '$count seats';
  }

  @override
  String get seatsHint => 'Seats no one takes are played by bots.';

  @override
  String get openRoom => 'Open the room';

  @override
  String get startGame => 'Start';

  @override
  String get leaveRoom => 'Leave';

  @override
  String get waitingForHost => 'Waiting for the host to start…';

  @override
  String waitingFor(String names) {
    return 'Waiting for $names';
  }

  @override
  String get roomClosed => 'The room closed.';

  @override
  String get roomTooSmall =>
      'The pool cannot deal enough packs for this many players.';

  @override
  String connectionFailed(String error) {
    return 'Could not join: $error';
  }

  @override
  String get wrongRoomCode => 'wrong room code';

  @override
  String get roomStarted => 'the game already started';

  @override
  String get tapToOpen => 'Tap the pack, or slash across it, to open it';

  @override
  String get revealAll => 'Reveal all';

  @override
  String get openAnother => 'Open another';

  @override
  String get openBoostersSetting => 'Open each booster by hand';

  @override
  String get openBoostersHint =>
      'In sealed and draft, each booster is torn open one by one, as a loose pack, before its cards show.';

  @override
  String get stopAfterBoosterSetting => 'Stop after each booster';

  @override
  String get stopAfterBoosterHint =>
      'In sealed, wait for you to call the next booster once every card of the one in hand shows; off, it comes by itself.';

  @override
  String boosterOf(int n, int total) {
    return 'Booster $n of $total';
  }

  @override
  String get nextBooster => 'Next booster';

  @override
  String get seePool => 'See the pool';

  @override
  String get skipOpening => 'Open them all';

  @override
  String get openingModeSetting => 'Pack opening';

  @override
  String get openingGrid => 'Grid: tap each card';

  @override
  String get openingSwipe => 'Stack: swipe card by card';

  @override
  String get swipeToReveal => 'Tap or swipe the card away to see the next one';

  @override
  String get swipeAsideHint =>
      'Swipe left to set the card aside, right (or tap) to keep it';

  @override
  String cardsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards left',
      one: '1 card left',
    );
    return '$_temp0';
  }

  @override
  String get dealAgain => 'Deal again';

  @override
  String get revealPlay => 'Turn the cards on their own';

  @override
  String get revealPause => 'Pause';

  @override
  String get revealFaster => 'Faster';

  @override
  String get paceSlow => 'Slow';

  @override
  String get paceSteady => 'Steady';

  @override
  String get paceFast => 'Fast';

  @override
  String get newPool => 'New pool';

  @override
  String get sealedPool => 'Sealed pool';

  @override
  String cardsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
    );
    return '$_temp0';
  }

  @override
  String packsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count packs',
      one: '1 pack',
    );
    return '$_temp0';
  }

  @override
  String draftHeader(int round, int rounds, int pick) {
    return 'Round $round/$rounds · Pick $pick';
  }

  @override
  String get draftDone => 'Draft complete';

  @override
  String get yourPool => 'Your pool';

  @override
  String get draftPoolSearchHint => 'Search: words, mv>4, power=5, atk>=2000…';

  @override
  String get fieldLoyalty => 'Loyalty';

  @override
  String get termIs => 'is';

  @override
  String get termIsNot => 'is not';

  @override
  String get termHas => 'has';

  @override
  String get termHasNot => 'has not';

  @override
  String get termExactly => 'exactly';

  @override
  String get termWithin => 'within';

  @override
  String get autoFit => 'Automatic: the cards fill the room above the pool';

  @override
  String get searchWords => 'Words of the name or text';

  @override
  String get addCondition => 'Add a condition';

  @override
  String get emptyPile => 'Drop cards here';

  @override
  String get newRow => 'New row of piles';

  @override
  String get trashPile => 'Trash';

  @override
  String get holdToMovePile => 'Hold to move the whole pile to another row';

  @override
  String pileOf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
      zero: 'Empty pile',
    );
    return '$_temp0';
  }

  @override
  String get restart => 'Restart';

  @override
  String get exitGame => 'Leave';

  @override
  String get exitTitle => 'Leave?';

  @override
  String get exitSealed =>
      'This sealed pool goes with you: its cards are not kept. Leave anyway?';

  @override
  String get exitDraft =>
      'This draft stops here: your picks are not kept. Leave anyway?';

  @override
  String get exitDraftDone =>
      'This drafted pool is not kept once left. Leave anyway?';

  @override
  String get rarityCommon => 'Common';

  @override
  String get rarityUncommon => 'Uncommon';

  @override
  String get rarityRare => 'Rare';

  @override
  String get rarityMythic => 'Mythic rare';

  @override
  String get raritySuperRare => 'Super rare';

  @override
  String get rarityUltraRare => 'Ultra rare';

  @override
  String get raritySecretRare => 'Secret rare';

  @override
  String get raritySpecial => 'Special';

  @override
  String get foil => 'Foil';

  @override
  String get searchSets => 'Search a set';

  @override
  String get boosterPlay => 'Play Booster';

  @override
  String get boosterDraft => 'Draft Booster';

  @override
  String get boosterStandard => 'Booster';

  @override
  String get boosterSet => 'Set Booster';

  @override
  String get boosterCollector => 'Collector Booster';

  @override
  String get tabCubes => 'Cubes';

  @override
  String get importCubeCobra => 'Import from CubeCobra';

  @override
  String get importCubeFile => 'Import a list';

  @override
  String get cubeCobraIdLabel => 'CubeCobra cube ID or link';

  @override
  String get noCubesMtg =>
      'No cube yet. Import one from CubeCobra with its ID (e.g. \"vintage\"); it is then stored on this device and playable offline.';

  @override
  String get noCubesYgo =>
      'No cube yet. Import a .ydk file or a text file with one card name per line (French or English).';

  @override
  String cubeImported(String name, int count) {
    return 'Cube \"$name\" imported: $count cards';
  }

  @override
  String unresolvedCards(int count, String examples) {
    return '$count lines not recognized: $examples';
  }

  @override
  String importFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String poolTooSmall(int packs, int packSize, int needed) {
    return 'This pool can deal $packs packs of $packSize cards; this mode needs $needed. Give the limited cards more copies, or make some unlimited.';
  }

  @override
  String get poolOpen => 'Open';

  @override
  String get poolClosed => 'Closed';

  @override
  String get poolCustom => 'Custom';

  @override
  String get poolOpenDescription =>
      'Preset: every card unlimited, as in sealed boosters';

  @override
  String get poolClosedDescription =>
      'Preset: every card a set number of times, as in a cube. Each slot draws from the copies left, so the scarcest slot limits the packs';

  @override
  String copiesPerCard(int count) {
    return '$count × each card';
  }

  @override
  String get editPool => 'Edit';

  @override
  String get createPool => 'Create a pool';

  @override
  String get noPools =>
      'No pool yet. A pool is the card list you open packs, play sealed and draft from: start one empty, from a set or from a cube, then shape it in its editor.';

  @override
  String get poolEmpty => 'Empty pool';

  @override
  String get poolFromSet => 'From a set';

  @override
  String get poolFromCube => 'From a cube';

  @override
  String get poolNoSources => 'No cards yet';

  @override
  String get poolEmptyHint =>
      'This pool has no cards yet. Edit it to add a set or a cube.';

  @override
  String packsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count packs left',
      one: '1 pack left',
    );
    return '$_temp0';
  }

  @override
  String get duplicatePool => 'Duplicate';

  @override
  String get deletePool => 'Delete pool';

  @override
  String copyOf(String name) {
    return '$name (copy)';
  }

  @override
  String get renamePool => 'Rename';

  @override
  String get apply => 'Apply';

  @override
  String get addSource => 'Add a set or cube';

  @override
  String get poolSources => 'Cards from';

  @override
  String get poolCopies => 'Copies';

  @override
  String get copiesByCard => 'Card by card…';

  @override
  String get copiesHint => 'Tap a card to set its copies.';

  @override
  String get randomPacks => 'Random packs';

  @override
  String cardsUnplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards fit no slot',
      one: '1 card fits no slot',
    );
    return '$_temp0';
  }

  @override
  String presetDropsChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This preset resets the $count cards you changed.',
      one: 'This preset resets the card you changed.',
    );
    return '$_temp0';
  }

  @override
  String get resetCards => 'Reset every card to the preset';

  @override
  String get packsUnlimited => 'Unlimited packs';

  @override
  String packsAvailable(int count, int packSize) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count packs',
      one: '1 pack',
    );
    return '$_temp0 of $packSize cards available';
  }

  @override
  String cardsChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards changed',
      one: '1 card changed',
    );
    return '$_temp0';
  }

  @override
  String get searchCards => 'Search cards';

  @override
  String listedTimes(int count) {
    return 'listed $count ×';
  }

  @override
  String get unlimitedCopies => 'Unlimited copies';

  @override
  String copiesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count copies',
      one: '1 copy',
      zero: 'Left out',
    );
    return '$_temp0';
  }

  @override
  String get deleteCube => 'Delete cube';

  @override
  String get cancel => 'Cancel';

  @override
  String get import => 'Import';

  @override
  String get settings => 'Settings';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsCards => 'Cards';

  @override
  String get settingsOpening => 'Opening';

  @override
  String get ygoKindsSection => 'Frames';

  @override
  String get ygoNormalEffectSetting => 'Tell monster frames apart';

  @override
  String get ygoNormalEffectHint =>
      'When sorting, grouping or filtering by frame, monsters split into normal, effect, ritual, fusion, synchro, xyz and link monsters.';

  @override
  String get kindRitual => 'Ritual monster';

  @override
  String get kindFusion => 'Fusion monster';

  @override
  String get kindSynchro => 'Synchro monster';

  @override
  String get kindXyz => 'Xyz monster';

  @override
  String get kindLink => 'Link monster';

  @override
  String get kindNormal => 'Normal monster';

  @override
  String get kindEffect => 'Effect monster';

  @override
  String get languagesSection => 'Languages';

  @override
  String get cardImagesSetting => 'Card pictures';

  @override
  String get cardImagesOnline => 'Download when online';

  @override
  String get sortBy => 'Sort by';

  @override
  String get stackBy => 'Stack by';

  @override
  String get sortName => 'Name';

  @override
  String get sortRarity => 'Rarity';

  @override
  String get sortManaValue => 'Mana value';

  @override
  String get sortColor => 'Color';

  @override
  String get sortType => 'Type';

  @override
  String get sortPower => 'Power';

  @override
  String get sortToughness => 'Toughness';

  @override
  String get sortCollector => 'Collector number';

  @override
  String get sortLevel => 'Level / Rank';

  @override
  String get sortAtk => 'ATK';

  @override
  String get sortDef => 'DEF';

  @override
  String get sortAttribute => 'Attribute';

  @override
  String get sortRace => 'Type';

  @override
  String get sortFrame => 'Frame';

  @override
  String get sortArchetype => 'Archetype';

  @override
  String get filters => 'Filters';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get poolStats => 'Statistics';

  @override
  String get statsAsfans => 'Asfans';

  @override
  String get statsAsfansHint =>
      'The expected number of cards a player opens, by group: in one booster, or over all the boosters of a format. Running out of copies is not counted.';

  @override
  String get asfanFor => 'For';

  @override
  String asfanBooster(String name) {
    return 'One booster · $name';
  }

  @override
  String get asfanColumn => 'Asfan';

  @override
  String get statsShare => 'Share';

  @override
  String get asfanNone => 'This pool has no booster to open yet.';

  @override
  String get statsKeyNumbers => 'Key numbers';

  @override
  String get statsCards => 'Cards';

  @override
  String get statsWithDetails => 'With details';

  @override
  String statsAverageOf(String name) {
    return 'Avg. $name';
  }

  @override
  String statsMedianOf(String name) {
    return 'Median $name';
  }

  @override
  String get statsSummary => 'Summary stats';

  @override
  String get statsOverview => 'Overview';

  @override
  String get statsAverages => 'Averages';

  @override
  String get statsTable => 'Table';

  @override
  String get statsAveragesHint =>
      'The averages of a characteristic over the cards that have it, by group.';

  @override
  String get statsTableHint =>
      'Card counts and shares along two groupings. Click a cell to list its cards.';

  @override
  String get statsCharacteristic => 'Characteristic';

  @override
  String get statsRows => 'Rows';

  @override
  String get statsColumns => 'Columns';

  @override
  String get statsPercentOf => 'Show percent of';

  @override
  String get percentTotal => 'Total';

  @override
  String get percentRow => 'Row';

  @override
  String get percentColumn => 'Column';

  @override
  String get percentNone => 'None';

  @override
  String get statMean => 'Mean';

  @override
  String get statMedian => 'Median';

  @override
  String get statDeviation => 'Std. deviation';

  @override
  String get statCount => 'Count';

  @override
  String get statSum => 'Sum';

  @override
  String get statsAllCards => 'All cards';

  @override
  String get statsScore => 'Rating';

  @override
  String cardsShown(int shown, int total) {
    return '$shown of $total cards';
  }

  @override
  String cardDataMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards without details',
      one: '1 card without details',
    );
    return '$_temp0';
  }

  @override
  String get fetchCardData => 'Download card details';

  @override
  String get fetchingCardData => 'Downloading card details…';

  @override
  String get fetchCardDataFailed =>
      'Download failed. Check the connection and try again.';

  @override
  String averageValue(String value) {
    return 'Average $value';
  }

  @override
  String highestValue(String value) {
    return 'Highest $value';
  }

  @override
  String knownOf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards with a value',
      one: '1 card with a value',
    );
    return '$_temp0';
  }

  @override
  String get facetRarity => 'Rarity';

  @override
  String get facetColor => 'Color';

  @override
  String get facetColorIdentity => 'Color identity';

  @override
  String get facetType => 'Type';

  @override
  String get facetSubtype => 'Subtype';

  @override
  String get facetKeyword => 'Keyword';

  @override
  String get facetManaValue => 'Mana value';

  @override
  String get facetSet => 'Set';

  @override
  String get facetKind => 'Frame';

  @override
  String get facetCategory => 'Monster category';

  @override
  String get facetAttribute => 'Attribute';

  @override
  String get facetRace => 'Type';

  @override
  String get facetProperty => 'Spell / Trap property';

  @override
  String get facetArchetype => 'Archetype';

  @override
  String get facetLevel => 'Level / Rank';

  @override
  String get facetLinkRating => 'Link rating';

  @override
  String get facetAtk => 'ATK';

  @override
  String get facetDef => 'DEF';

  @override
  String get metricManaCurve => 'Mana curve';

  @override
  String get metricColors => 'Colors';

  @override
  String get metricColorIdentity => 'Color identity';

  @override
  String get metricColorCount => 'Mono, multi, colorless';

  @override
  String get metricDevotion => 'Devotion (colored mana symbols)';

  @override
  String get metricTypes => 'Card types';

  @override
  String get metricSubtypes => 'Top subtypes';

  @override
  String get metricKeywords => 'Top keywords';

  @override
  String get metricCreatureSize => 'Creature sizes (power/toughness)';

  @override
  String get metricRarity => 'Rarity';

  @override
  String get metricFoil => 'Foil';

  @override
  String get metricSets => 'Sets';

  @override
  String get metricKind => 'Frames';

  @override
  String get metricCategories => 'Monster categories';

  @override
  String get metricLevels => 'Levels';

  @override
  String get metricRanks => 'Ranks';

  @override
  String get metricLinkRatings => 'Link ratings';

  @override
  String get metricAttributes => 'Attributes';

  @override
  String get metricRaces => 'Types';

  @override
  String get metricAtk => 'ATK';

  @override
  String get metricDef => 'DEF';

  @override
  String get metricArchetypes => 'Top archetypes';

  @override
  String get metricProperties => 'Spell and Trap properties';

  @override
  String get colorWhite => 'White';

  @override
  String get colorBlue => 'Blue';

  @override
  String get colorBlack => 'Black';

  @override
  String get colorRed => 'Red';

  @override
  String get colorGreen => 'Green';

  @override
  String get colorless => 'Colorless';

  @override
  String get monoColored => 'Monocolored';

  @override
  String get multiColored => 'Multicolored';

  @override
  String get kindMonster => 'Monster';

  @override
  String get kindSpell => 'Spell';

  @override
  String get kindTrap => 'Trap';

  @override
  String get kindSkill => 'Skill';

  @override
  String get fieldSupertype => 'Supertype';

  @override
  String get fieldName => 'Name';

  @override
  String get noArchetype => 'No archetype';

  @override
  String get nonFoil => 'Non-foil';

  @override
  String get advancedSearch => 'Advanced search';

  @override
  String pickedCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count picked cards',
      one: '1 picked card',
    );
    return '$_temp0';
  }

  @override
  String get searchOnline => 'Search cards online';

  @override
  String get searchHint => 'Name or text';

  @override
  String get searchButton => 'Search';

  @override
  String get noResults => 'No card found.';

  @override
  String get moreResults => 'More results exist: refine the search.';

  @override
  String get sideboard => 'Sideboard';

  @override
  String get mainboard => 'Mainboard';

  @override
  String get moveToSideboard => 'Move to the sideboard';

  @override
  String get moveToMainboard => 'Move to the mainboard';

  @override
  String get showSideboard => 'Show the sideboard';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
      zero: 'Nothing selected',
    );
    return '$_temp0';
  }

  @override
  String get addSelected => 'Add to the pool';

  @override
  String searchFailed(String error) {
    return 'Search failed: $error';
  }

  @override
  String get slotName => 'Slot name (optional)';

  @override
  String get boosterPicture => 'Booster picture';

  @override
  String get oddPictureTitle => 'Not shaped like a pack';

  @override
  String get oddPictureBody =>
      'This picture does not have the usual proportions of a booster pack. Use it as it is, or print it on a plain pack under the pool\'s name?';

  @override
  String get useAnyway => 'Use it anyway';

  @override
  String get printOnPack => 'Print it on a pack';

  @override
  String get tabPool => 'Pool';

  @override
  String get tabBooster => 'Booster';

  @override
  String get tabTransfer => 'Import / export';

  @override
  String get editCard => 'Edit the card';

  @override
  String get newCustomCard => 'New custom card';

  @override
  String get cardName => 'Card name';

  @override
  String get editCardHint =>
      'Change any field for this pool; the original stays and comes back on demand.';

  @override
  String revertField(String value) {
    return 'Back to the original: $value';
  }

  @override
  String get fieldEmpty => '(none)';

  @override
  String get customOption => 'Custom…';

  @override
  String get linkMarkersTitle => 'Link arrows';

  @override
  String get close => 'Close';

  @override
  String get noDetailsHint =>
      'No details were fetched for this card: fill them in, prefill them from another printing, or fetch them.';

  @override
  String get fetchDetails => 'Fetch';

  @override
  String get detailsFetched => 'Details fetched: open the card again.';

  @override
  String get detailsNotFound => 'No details found for this card.';

  @override
  String get saveRender => 'Save the render';

  @override
  String get saveRenderHint =>
      'Keeps the fields and a picture of the drawn card as this card\'s picture; its own print comes back from the artwork picker.';

  @override
  String get searchChoice => 'Search…';

  @override
  String get prefillFromVersion => 'Prefill from a version';

  @override
  String get prefillField => 'Take this field from another version';

  @override
  String get pickFieldValue => 'Pick among the versions and languages';

  @override
  String get latestText => 'Today\'s text';

  @override
  String get prefillTitle => 'Replace tags and slots?';

  @override
  String get prefillNoChange => 'This version reads the same.';

  @override
  String get prefillSame => 'Same as now';

  @override
  String get addWord => 'Add…';

  @override
  String get typeLine => 'Type line';

  @override
  String customOptionTitle(String field) {
    return 'New $field';
  }

  @override
  String noTextInLanguage(String wanted, String shown) {
    return 'No $wanted text: the $shown one is shown.';
  }

  @override
  String get markerQualitySetting => 'Card marker colored by';

  @override
  String get exportPool => 'Export to a file';

  @override
  String get exportPoolHint =>
      'Saves the pool\'s sources, tags, boosters, formats, copies and chosen artworks to a file to bring elsewhere. A picture of your own stays on this device.';

  @override
  String get exportPoolDone => 'Pool exported';

  @override
  String get importPool => 'Import from a file';

  @override
  String get importPoolHint =>
      'Replaces this pool with the file\'s content, its name included. The pool keeps its place in the list.';

  @override
  String importPoolConfirm(String name) {
    return 'Replace this pool with \"$name\"?';
  }

  @override
  String importPoolWrongGame(String game) {
    return 'This file holds a $game pool.';
  }

  @override
  String get importPoolInvalid => 'This is not an Opack pool file.';

  @override
  String get boosterPictureHint =>
      'The pack shown when opening: the set\'s own picture, or one of yours.';

  @override
  String get choosePicture => 'Choose a picture';

  @override
  String get removePicture => 'Back to the set\'s picture';

  @override
  String get rarityColorsSetting => 'Rarity colors';

  @override
  String get rarityColorsHint =>
      'The color of each rarity\'s marker and tier. Tap one to change it.';

  @override
  String get colorDefault => 'Default';

  @override
  String get colorReset => 'Back to the default color';

  @override
  String get gameOpc => 'One Piece Card Game';

  @override
  String get rarityLeader => 'Leader';

  @override
  String get rarityParallel => 'Parallel art';

  @override
  String get rarityManga => 'Manga art';

  @override
  String get rarityTreasure => 'Treasure rare';

  @override
  String get facetPrintedRarity => 'Printed rarity';

  @override
  String get noCubesOpc =>
      'No cube yet. Import a text file with one card per line, by name or by code (e.g. \"OP01-001\").';

  @override
  String get facetCost => 'Cost';

  @override
  String get facetCounter => 'Counter';

  @override
  String get metricCostCurve => 'Cost curve';

  @override
  String get metricPower => 'Power';

  @override
  String get metricCounters => 'Counters';

  @override
  String get metricLife => 'Leader life';

  @override
  String get groupWhichQuality => 'Group by which quality?';

  @override
  String get allQualities => 'Every quality';

  @override
  String get valueCopies => 'Copies of each card holding this value';

  @override
  String get valueCopiesHint =>
      '× sets how many copies of each card with that value the pool holds (—: the pool\'s own count, ∞: unlimited). A card\'s own count still wins.';

  @override
  String get batchImport => 'Batch import';

  @override
  String get batchImportHint =>
      'Paste a list, one card per line (\"1 Name\" or just \"Name\"). Each line is looked up online; the card named exactly like it wins, else the first match.';

  @override
  String get batchLookUp => 'Look up';

  @override
  String batchFound(int found, int unknown) {
    String _temp0 = intl.Intl.pluralLogic(
      found,
      locale: localeName,
      other: '$found cards found',
      one: '1 card found',
      zero: 'No card found',
    );
    String _temp1 = intl.Intl.pluralLogic(
      unknown,
      locale: localeName,
      other: '$unknown lines unmatched',
      one: '1 line unmatched',
      zero: 'every line matched',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get batchTags => 'Tags for the whole batch';

  @override
  String get batchTagsHint =>
      'Every imported card gets each tag ticked; type a name to make a new one.';

  @override
  String get batchAdd => 'Add to the pool';

  @override
  String get cardSpacing => 'Card spacing';

  @override
  String get editQualityTitle => 'Edit the quality';

  @override
  String get deleteQuality => 'Delete the quality';

  @override
  String deleteQualityTitle(String quality) {
    return 'Delete the quality $quality?';
  }

  @override
  String get deleteQualityAffects =>
      'Every value goes, and the cards lose them. Booster slots pulling from a value lose that option.';

  @override
  String get deleteValue => 'Delete the value';

  @override
  String get qualityValuesHintAscending =>
      'Lowest first, the order they will show in.';

  @override
  String get qualityOrder => 'Value order';

  @override
  String get orderDescending => 'Best first';

  @override
  String get orderAscending => 'Lowest first';

  @override
  String get rarityMarkerSetting => 'Rarity marker';

  @override
  String get rarityMarkerNone => 'None';

  @override
  String get rarityMarkerBorder => 'Colored border';

  @override
  String get rarityMarkerDot => 'Small dot at the bottom';

  @override
  String get tagsHint =>
      'A tag is a yes/no trait, like having facial hair: a card carries any number of tags.';

  @override
  String get qualitiesTitle => 'Qualities';

  @override
  String get qualitiesHint =>
      'A quality is a trait with one value among several, like hair color: a card holds one value of it, or none. Values are ranked, best first, each with a color.';

  @override
  String get addValue => 'Add a value';

  @override
  String get valueName => 'Value';

  @override
  String get valueColor => 'Color';

  @override
  String get hoverPreviewSizeSetting => 'Card hover preview';

  @override
  String get hoverPreviewNone => 'No preview';

  @override
  String get copiesBadgeSetting => 'Copies badge on card pictures';

  @override
  String get copiesBadgeNone => 'Never';

  @override
  String get copiesBadgeChanged => 'Only on cards set apart from the preset';

  @override
  String get copiesBadgeAlways => 'Always';

  @override
  String get hoverPreviewNormal => 'Beside the pointer';

  @override
  String get hoverPreviewLarge => 'Beside the pointer, larger';

  @override
  String get hoverPreviewFullscreen => 'Full window';

  @override
  String get collapse => 'Collapse';

  @override
  String get expand => 'Expand';

  @override
  String get cardSize => 'Card size';

  @override
  String get newQualityTitle => 'Add a quality';

  @override
  String get newQualityHint =>
      'A quality is a set of exclusive values a card can hold one of, like a rarity. Its values are ranked, best first.';

  @override
  String get qualityName => 'Quality name';

  @override
  String get qualityValues => 'Values';

  @override
  String get qualityValuesHint => 'One per line, best first.';

  @override
  String get tierlist => 'Tierlist';

  @override
  String get tierlistQuality => 'Quality';

  @override
  String get wheel => 'Wheel';

  @override
  String get wheelHint =>
      'Press and hold the middle of a card, move to a value, release. The middle takes the value away.';

  @override
  String get tierlistGroup => 'Cards';

  @override
  String get allCards => 'All cards';

  @override
  String get newQuality => 'New quality…';

  @override
  String get noQualityYet => 'none';

  @override
  String get tierlistNoQuality =>
      'Pick a quality to sort the cards by, or create one: each of its values becomes a tier.';

  @override
  String get addTier => 'Add a tier';

  @override
  String get tierlistFeedHint =>
      'Drag a card to a tier to give it that value; drop it here to take the value away. Ctrl+Z undoes.';

  @override
  String get plainTags => 'Other tags';

  @override
  String get tagBaskets => 'Tag baskets';

  @override
  String get tagModes => 'Tags and values';

  @override
  String get basketsHint =>
      'Drag a card onto a basket to give it that tag. Ctrl+Z undoes the last drop.';

  @override
  String get undo => 'Undo';

  @override
  String get cardsPerRow => 'Per row';

  @override
  String get columnsAuto => 'auto';

  @override
  String get fewerPerRow => 'Fewer cards per row';

  @override
  String get morePerRow => 'More cards per row';

  @override
  String get poolDetails => 'Pool details';

  @override
  String get tagChipHint => 'Tap a tag to pick its cards in the editor.';

  @override
  String get searchPanel => 'Search cards to add';

  @override
  String get searchPanelHint =>
      'Tap a card to add it to the pool; tap it again to take it out.';

  @override
  String get cardInPool => 'In the pool';

  @override
  String get cardFromSource => 'From a set or cube of the pool';

  @override
  String get viewList => 'List';

  @override
  String get viewGallery => 'Gallery';

  @override
  String get viewStacks => 'Stacks';

  @override
  String get viewSpoiler => 'Spoiler';

  @override
  String get facetTag => 'Tag';

  @override
  String get metricTags => 'Tags';

  @override
  String get boosterComposition => 'Booster composition';

  @override
  String get bestVersions => 'Deal the most valuable versions';

  @override
  String get bestVersionsHint =>
      'Every card pulled is replaced by the rarest version of the same card in the pool';

  @override
  String slotRow(int count, String tag) {
    return '$count × $tag';
  }

  @override
  String slotCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
      zero: 'no card',
    );
    return '$_temp0';
  }

  @override
  String get addSlot => 'Add a slot';

  @override
  String get slotCount => 'Cards per pack';

  @override
  String get poolTags => 'Tags';

  @override
  String get newTag => 'New tag';

  @override
  String get tagName => 'Tag name';

  @override
  String get deleteTag => 'Delete tag';

  @override
  String get tagCardsAction => 'Tag cards';

  @override
  String taggingTitle(String tag) {
    return 'Tagging: $tag';
  }

  @override
  String get taggingHint =>
      'Tap cards to toggle the tag. Green: added, red: removed, blue: kept, grey: not tagged.';

  @override
  String get cardTags => 'Tags of this card';

  @override
  String get noUserSlots =>
      'No slot of yours yet. A slot pulls cards from one or more tags, each with its chance.';

  @override
  String get editSlot => 'Edit slot';

  @override
  String get deleteSlot => 'Delete slot';

  @override
  String get slotOptions => 'Pull from (by chance)';

  @override
  String get addOption => 'Add an option';

  @override
  String get groupBy => 'Group by';

  @override
  String get viewOptions => 'Sort, grouping and filters';

  @override
  String get sizeOptions => 'Card size and spacing';

  @override
  String filtersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filters',
      one: '1 filter',
    );
    return '$_temp0';
  }

  @override
  String get groupNone => 'No grouping';

  @override
  String get thenBy => 'Then by';

  @override
  String get noSecondary => '—';

  @override
  String get noTagGroup => 'Without tag';

  @override
  String deleteTagTitle(String tag) {
    return 'Delete the tag $tag?';
  }

  @override
  String get deleteTagAffects =>
      'These booster slots pull from it and will change:';

  @override
  String get prefillFrom => 'Prefill again';

  @override
  String get prefillHint =>
      'Replaces every tag and slot with a set\'s booster or random packs. Your own tags and slots are lost.';

  @override
  String prefillWarning(int slots, int tags) {
    return 'The pool gets $slots slots and $tags tags from this prefill; the current ones are discarded.';
  }

  @override
  String get formats => 'Formats';

  @override
  String get newFormat => 'New format';

  @override
  String get formatName => 'Format name';

  @override
  String get formatKind => 'Played as';

  @override
  String get deleteFormat => 'Delete format';

  @override
  String get chooseFormat => 'Choose a format';

  @override
  String get rounds => 'Packs, in order';

  @override
  String get addRound => 'Add a pack';

  @override
  String roundNumber(int number) {
    return 'Pack $number';
  }

  @override
  String get picksPerPass => 'Picks per pass';

  @override
  String get burnPerPass => 'Burn per pass';

  @override
  String get boosterKinds => 'Boosters';

  @override
  String get newBooster => 'New booster';

  @override
  String get boosterName => 'Booster name';

  @override
  String get deleteBooster => 'Delete booster';

  @override
  String pickPhase(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pick $count cards',
      one: 'Pick 1 card',
    );
    return '$_temp0';
  }

  @override
  String burnPhase(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Burn $count cards',
      one: 'Burn 1 card',
    );
    return '$_temp0';
  }

  @override
  String formatSummary(String kind, int packs) {
    String _temp0 = intl.Intl.pluralLogic(
      packs,
      locale: localeName,
      other: '$packs packs',
      one: '1 pack',
    );
    return '$kind · $_temp0';
  }

  @override
  String get cardTextSetting => 'Card text';

  @override
  String get textModePrinted => 'As printed in the set';

  @override
  String get textModeLatest => 'Latest version (errata)';

  @override
  String get noCardText => 'No card text available.';

  @override
  String textVersionsCount(int count) {
    return '$count versions — tap one to use it for this card';
  }

  @override
  String textVersionNumber(int number) {
    return 'Version $number';
  }

  @override
  String get textVersionLatest => 'Latest';

  @override
  String get useDefaultVersion => 'Use default';

  @override
  String get swapArtwork => 'Change the version';

  @override
  String get versionHint =>
      'The card takes the printing\'s set code and the wording printed on it in the data language, and is drawn anew.';

  @override
  String get versionsFailed => 'The printings could not be fetched.';

  @override
  String get noVersionFound => 'No printing is known for this card.';

  @override
  String get rendering => 'Drawing the card…';

  @override
  String get chooseArtwork => 'Change the artwork';

  @override
  String get noArtworkFound => 'No other artwork is known for this card.';

  @override
  String get artworksFailed => 'The artworks could not be fetched.';

  @override
  String get uploadArtwork => 'Picture of your own';

  @override
  String get cropArtworkTitle => 'Frame the artwork';

  @override
  String get cropArtworkHint =>
      'Drag and zoom: what the square shows is the artwork.';

  @override
  String get artworkOwn => 'Own artwork';

  @override
  String get artworkChosen => 'Chosen';

  @override
  String get noOtherArtwork => 'No other artwork found for this card.';

  @override
  String artworkLoadFailed(String error) {
    return 'Could not load the artworks: $error';
  }

  @override
  String get selectionTags => 'Edit the tags…';

  @override
  String get selectionDetails => 'Card details';

  @override
  String get selectionAll => 'Select every card shown';

  @override
  String get selectionClear => 'Clear the selection';

  @override
  String get batchTabList => 'List';

  @override
  String get batchTabOptions => 'Options';

  @override
  String get batchQualities => 'Qualities for the whole batch';

  @override
  String get batchQualitiesHint =>
      'Every imported card takes the value picked for a quality, in place of the one it had; none picked leaves the quality alone.';

  @override
  String get batchRarities => 'Import the rarities';

  @override
  String get batchRaritiesHint =>
      'Each card joins the tag of its rarity, so the boosters built on rarities deal it. Off, the cards come in with only the tags and values above.';

  @override
  String get updatesSection => 'Updates';

  @override
  String updateCurrentVersion(String version) {
    return 'Opack $version';
  }

  @override
  String updateAvailable(String version) {
    return 'Version $version is available';
  }

  @override
  String get updateUpToDate => 'This is the latest version';

  @override
  String get updateDebugBuild =>
      'A debug build: updates are only looked for by release builds';

  @override
  String get updateChecking => 'Checking…';

  @override
  String updateCheckFailed(String error) {
    return 'Could not check for updates: $error';
  }

  @override
  String get updateCheckNow => 'Check now';

  @override
  String get updateCheckAtLaunch => 'Check for updates when the app starts';

  @override
  String get updateDownload => 'Download';

  @override
  String get updateSkip => 'Skip this version';

  @override
  String updateOpenFailed(String url) {
    return 'Could not open $url';
  }

  @override
  String get updateInstall => 'Install and restart';

  @override
  String updateInstalling(String version) {
    return 'Updating to $version';
  }

  @override
  String get updateDownloading => 'Downloading the update…';

  @override
  String get updateRestarting => 'Restarting the app…';

  @override
  String updateInstallFailed(String error) {
    return 'The update could not be installed: $error. You can download it and replace the app by hand.';
  }

  @override
  String get generatedCardsSetting => 'Draw edited Yu-Gi-Oh! cards';

  @override
  String get generatedCardsHint =>
      'A card whose fields were edited for a pool is drawn from its details instead of shown as its scan.';

  @override
  String get editOnCardHint => 'Click a part of the card to edit it.';

  @override
  String get exportCardList => 'Export as a card list';

  @override
  String get copyCardList => 'Copy the card list';

  @override
  String get copyCardListDone => 'Card list copied';

  @override
  String get exportCardListHint =>
      'Saves the cards as plain text, one per line with its copies (\"3 Name\"), for a deck tool or the batch import. Tags, boosters and formats are not in it.';

  @override
  String get exportCardListDone => 'Card list exported';

  @override
  String get fieldTribe => 'Tribe';

  @override
  String get fieldSpellKind => 'Kind';

  @override
  String get aboutSection => 'About';

  @override
  String get creditsTitle => 'Licences and credits';

  @override
  String get creditsHint =>
      'Where the card data, pictures, frames and fonts come from, and the licences of what the app is built with.';

  @override
  String get creditsLegalese =>
      'An unofficial fan-made tool, not affiliated with or endorsed by the games\' publishers. The games, their card frames, symbols and artworks belong to their owners.';

  @override
  String get roomBrowserLink => 'Without the app';

  @override
  String get roomBrowserHint =>
      'A player on the same network can open this link in a browser instead: a light page to join, open the packs or draft, with nothing to install.';

  @override
  String get roomInternet => 'Players elsewhere';

  @override
  String get roomInternetHint =>
      'Opens the room to players who are not on your network: they get a web link and play from a browser, or type it as the address in the app.';

  @override
  String get roomInternetOpen => 'Open to the internet';

  @override
  String get roomInternetClose => 'Close the internet link';

  @override
  String get roomInternetOpening => 'Opening…';

  @override
  String get roomInternetConfirm =>
      'The room will be reachable from anywhere through localhost.run, a third-party tunnelling service: everything the players and you exchange goes through it, and anyone who has the link and the room\'s code can join. The link works until you close it or leave the room, and is new each time.';

  @override
  String roomInternetFailed(String error) {
    return 'The room could not be opened to the internet: $error';
  }

  @override
  String get roomInternetDropped =>
      'The internet link was dropped. Open it again for a new link.';

  @override
  String get ready => 'Ready';

  @override
  String get notReady => 'Not ready';

  @override
  String get readyAsk => 'I am ready';

  @override
  String readyCount(int ready, int total) {
    return '$ready of $total ready';
  }

  @override
  String get roomWaitingReady =>
      'The game can start once every player is ready.';
}
