import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/card_languages.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/images/card_image_cache.dart';
import 'package:file_picker/file_picker.dart';
import '../../card_info/data/card_info_repository.dart';
import '../../card_info/domain/card_info.dart';
import '../../card_info/domain/ygo_words.dart';
import '../../card_render/generated_card.dart';
import '../../card_render/ygo_card_face.dart';
import '../../card_text/data/card_text_repository.dart';
import '../../card_text/presentation/card_details_sheet.dart';
import 'artwork_chooser.dart';
import '../../../shared/images/artwork_picker.dart' show LanguageFlag;
import '../../../shared/images/square_crop_dialog.dart';
import '../../catalog/domain/models.dart';
import '../data/pool_repository.dart';
import '../domain/card_customs.dart';
import '../domain/play_pool.dart';
import '../domain/pool.dart';
import '../../packs/domain/best_versions.dart';
import 'card_field_icons.dart';
import 'card_prefill_dialog.dart';
import 'choice_picker.dart';
import 'pool_actions.dart';

/// Lets the user change any field of [card] for the pool: each field shows
/// its value, flagged custom once it differs from the original, which a
/// button brings back. Answers `true` when the pool changed.
Future<bool> editCardFields(BuildContext context, {required PlayPool play, required CardData card}) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 1200),
    builder: (context) => SizedBox(
      // Nearly the whole window: the drawn card is as tall as the sheet.
      height: MediaQuery.sizeOf(context).height * 0.95,
      child: CardEditSheet(play: play, card: card),
    ),
  );
  return changed ?? false;
}

/// The detail fields picked among known values rather than typed: the
/// values the pool's cards hold, plus the ones the user added for good.
const choiceFields = {
  ygoSupertypeKey,
  'attribute',
  'race',
  'archetype',
  'type',
  'frameType',
  'layout',
  'setCode',
  'setName',
};

/// The field options the user added, saved across launches per game and
/// field (`fieldOptions:ygo:attribute`).
final customFieldOptionsProvider = NotifierProvider.family<CustomFieldOptions, List<String>, (Game, String)>(
  CustomFieldOptions.new,
);

class CustomFieldOptions extends Notifier<List<String>> {
  CustomFieldOptions(this.key);

  final (Game, String) key;

  String get _prefKey => 'fieldOptions:${key.$1.name}:${key.$2}';

  @override
  List<String> build() {
    final saved = ref.read(sharedPreferencesProvider).getString(_prefKey);
    if (saved == null) return const [];
    return (jsonDecode(saved) as List).cast<String>();
  }

  void add(String option) {
    if (state.contains(option)) return;
    state = [...state, option];
    ref.read(sharedPreferencesProvider).setString(_prefKey, jsonEncode(state));
  }
}

/// The list fields picked among known words, several at once: a Yu-Gi-Oh!
/// card's subtypes (its type with its categories: Zombie, Toon, Effect…),
/// MtG's types, supertypes, subtypes and keywords, One Piece's subtypes;
/// the known words come from the pool's cards and the user.
const multiChoiceFields = {
  'subtypes': ygoCategories,
  'types': <String>[],
  'supertypes': <String>[],
  'keywords': <String>[],
};

/// The fields told from others rather than edited: a Yu-Gi-Oh! card's
/// type, categories, frame and type string all follow its subtypes.
const derivedFields = {'race', 'categories', 'frameType', 'type', 'setCode'};

/// The fields the editor keeps as they are, without a line of their own:
/// the rarities and whether the card has an effect.
// The details' own name is the card's: the card's name field edits it;
// the set name follows the set; the archetype is not edited.
const hiddenFields = {
  '${cardFieldPrefix}rarity',
  '${cardFieldPrefix}printedRarity',
  'hasEffect',
  'name',
  'setName',
  'archetype',
};

/// The virtual field standing for a Yu-Gi-Oh! card's type and categories.
const ygoSubtypesKey = 'subtypes';

/// The virtual fields a Yu-Gi-Oh! card's set code (`CIBR-FR077`) edits
/// as: its set (`CIBR`) and its number (`FR077`).
const ygoSetKey = 'set';
const ygoCodeKey = 'code';

/// Whether [key] applies to a [game]'s cards at all: MtG alone colors its
/// cards by letters on the card itself.
/// The field keys in the order a card shows them, top to bottom: name,
/// cost, attribute, level, type line, text, stats, then what is printed
/// small or not at all (rarity, archetype, set). Keys the order does not
/// know come last, as they were.
List<String> orderedFieldKeys(Iterable<String> keys) {
  const order = [
    ygoSupertypeKey,
    'manaCost',
    'manaValue',
    'cost',
    'attribute',
    'level',
    'linkRating',
    'linkMarkers',
    'scale',
    'life',
    '${cardFieldPrefix}colors',
    'colors',
    'colorIdentity',
    'supertypes',
    'types',
    'type',
    ygoSetKey,
    ygoCodeKey,
    'race',
    ygoSubtypesKey,
    'categories',
    'frameType',
    'typeLine',
    'text',
    'flavor',
    'power',
    'counter',
    'atk',
    'toughness',
    'def',
    'defense',
    'loyalty',
    'keywords',
    'producedMana',
    '${cardFieldPrefix}rarity',
    '${cardFieldPrefix}printedRarity',
    'archetype',
    'layout',
    'hasEffect',
    'setCode',
    'setName',
    'collectorNumber',
  ];
  int rank(String key) {
    // Names first, whatever their language.
    if (key.startsWith('${cardFieldPrefix}name')) return -1;
    final at = order.indexOf(key);
    return at < 0 ? order.length : at;
  }

  final list = keys.toList();
  final place = {for (final (i, key) in list.indexed) key: i};
  return list..sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : place[a]! - place[b]!);
}

bool fieldAppliesTo(String key, Game game) => key != '${cardFieldPrefix}colors' || game == Game.mtg;

/// A value a field may take: as shown, the language it comes from (a
/// name or a text) and what tells it apart (a printing, a version).
typedef _FieldValue = ({String value, String? language, String? label});

class CardEditSheet extends ConsumerStatefulWidget {
  const CardEditSheet({super.key, required this.play, required this.card});

  final PlayPool play;
  final CardData card;

  @override
  ConsumerState<CardEditSheet> createState() => _CardEditSheetState();
}

class _CardEditSheetState extends ConsumerState<CardEditSheet> {
  /// What each field reads now, by key.
  final _controllers = <String, TextEditingController>{};
  final _focuses = <String, FocusNode>{};

  /// The word being typed into each multiple-choice field, apart from the
  /// field's value (the words picked so far).
  final _adders = <String, TextEditingController>{};

  /// The rarity fields, picked rather than typed.
  late String _rarity;
  late String? _printedRarity;

  /// The original values, by key: what a custom field reverts to.
  late final Map<String, Object?> _bases;

  /// The card's original details, `null` when none were downloaded (a
  /// Yu-Gi-Oh! card then edits a blank one).
  CardInfo? _baseInfo;
  bool _hasDetails = true;
  bool _fetching = false;

  /// The card's own name put in the name field while the texts had none.
  String? _fellBackTo;

  /// Whether the rows keep room for the values button: a card with other
  /// printings, or texts in several languages.
  bool get _valuesSlot => _versions.isNotEmpty || widget.card.passcode != null;

  /// Asks the card's details again; once there, the sheet closes to open
  /// on them.
  Future<void> _fetchDetails() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _fetching = true);
    final notifier = ref.read(poolCardInfoProvider(widget.play.pool.id).notifier);
    await notifier.fetchMissing(_game, [widget.card], language: dataLanguage(ref, context));
    if (!mounted) return;
    final found = ref.read(poolCardInfoProvider(widget.play.pool.id)).value?.infos.containsKey(_id) ?? false;
    setState(() => _fetching = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(found ? l10n.detailsFetched : l10n.detailsNotFound)));
    if (found) Navigator.pop(context, false);
  }

  /// The field keys in order: the card's, then its details'.
  late final List<String> _keys;

  /// The values the pool's cards hold per choice field, as options.
  late final Map<String, Set<String>> _poolOptions;

  /// The other printings of the card in the pool that have details, two
  /// reading the same kept once: what a field may be prefilled from.
  List<CardVersion> _versions = const [];

  /// The details of the pool's cards, to tell the other printings.
  late final Map<String, CardInfo> _infos;

  /// The language the Yu-Gi-Oh! words (attributes, types…) read in, once
  /// known from the widget tree: the data keeps the English ones.
  String _language = 'en';
  bool _languageKnown = false;

  /// The drawn card, to take a picture of; drawn sharp while one is taken.
  final _renderKey = GlobalKey();

  /// The artwork chosen for the card while the sheet is open, when it
  /// changed here (`null` for the card's own print); unset before.
  String? _artwork;
  bool _artworkChanged = false;

  /// The card as shown: with the artwork chosen here, if any.
  CardData get _shownCard => _artworkChanged ? widget.card.withArtwork(_artwork) : widget.card;

  /// The pool as it is now: the artwork may have been chosen meanwhile.
  Pool get _latestPool =>
      ref.read(poolsProvider).value?.where((p) => p.id == widget.play.pool.id).firstOrNull ?? widget.play.pool;

  /// Takes a picture of the user's own as the card's artwork, framed
  /// square by them, kept in the cache; the drawn card follows.
  Future<void> _uploadArtwork() async {
    final cache = ref.read(cardImageCacheProvider);
    if (cache == null) return;
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null || !mounted) return;
    await _cropAndUse(cache, await file.readAsBytes());
  }

  Future<void> _cropAndUse(CardImageCache cache, Uint8List bytes) async {
    final cropped = await cropSquareDialog(context, bytes);
    if (cropped == null || !mounted) return;
    final key = 'art-${widget.play.pool.id}-$_id-${DateTime.now().millisecondsSinceEpoch}'
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    await cache.store(key, cropped);
    await ref.read(poolsProvider.notifier).save(_latestPool.withArtwork(_id, customArtwork(key)));
    if (!mounted) return;
    setState(() {
      _artwork = customArtwork(key);
      _artworkChanged = true;
    });
  }

  /// Lets the user pick the artwork the drawn card shows: one of the
  /// card's arts, or a picture of their own; the drawn card follows.
  Future<void> _pickArtwork() async {
    final current = _artworkChanged ? _artwork : widget.card.artwork;
    final picked = await chooseYgoArtwork(context, card: widget.card, current: current);
    if (picked == null || !mounted) return;
    if (picked == uploadArtworkChoice) return _uploadArtwork();
    await ref.read(poolsProvider.notifier).save(_latestPool.withArtwork(_id, picked));
    if (!mounted) return;
    setState(() {
      _artwork = picked;
      _artworkChanged = true;
    });
  }
  bool _capturing = false;

  /// The fields whose words read in [_language].
  static const _wordFields = {'attribute', 'race', ygoSupertypeKey};

  bool _isWordField(String key) => _game == Game.ygo && _wordFields.contains(key);

  /// [value] of [key] as it reads in the editor.
  String _shown(String key, Object? value) =>
      _isWordField(key) ? ygoWord(_language, fieldText(value)) : fieldText(value);

  /// What the editor reads for [key] as the data keeps it.
  String _kept(String key, String shown) => _isWordField(key) ? ygoCanonical(_language, shown) : shown;

  String get _id => widget.card.id;
  Game get _game => widget.play.pool.game;
  CardCustoms get _customs => widget.play.pool.customsOf(_id);

  @override
  void initState() {
    super.initState();
    final base = widget.play.bases[_id] ?? widget.card;
    final infos = ref.read(poolCardInfoProvider(widget.play.pool.id)).value?.infos ?? const {};
    // A Yu-Gi-Oh! card without details is a blank one to fill in.
    _hasDetails = infos.containsKey(_id);
    final baseInfo = infos[_id] ?? (_game == Game.ygo ? blankYgoInfo(name: base.nameFor('en')) : null);
    _baseInfo = baseInfo;
    _bases = {
      // The names are not edited here: a card keeps its own.
      for (final key in cardFieldKeys(base))
        if (fieldAppliesTo(key, _game)) key: cardFieldValue(base, key),
      if (baseInfo != null) ...editableInfoFields(baseInfo),
    };
    // A Yu-Gi-Oh! monster has one tribe, a field of its own, and its
    // categories edit as one subtypes field; a spell or a trap only has
    // its kind, where a monster has its tribe.
    if (baseInfo is YgoCardInfo && baseInfo.kind == YgoKind.monster) {
      _bases[ygoSubtypesKey] = ygoSubtypes(categories: baseInfo.categories);
    }
    // Its set code edits as its set and its number.
    if (baseInfo is YgoCardInfo) {
      final (:set, :code) = splitPrintCode(baseInfo.setCode ?? '');
      _bases[ygoSetKey] = set;
      _bases[ygoCodeKey] = code;
    }
    _keys = orderedFieldKeys(_bases.keys);
    _poolOptions = {
      for (final key in _keys)
        if (_isChoice(key) || _isMultiChoice(key))
          key: {
            for (final info in infos.values)
              if (editableInfoFields(info)[key] case final value?)
                if (value is String && value.isNotEmpty) value else if (value is List) ...value.cast<String>(),
          },
    };
    final current = {..._bases, ..._customs};
    for (final key in _keys) {
      if (key == '${cardFieldPrefix}rarity' || key == '${cardFieldPrefix}printedRarity') continue;
      _controllers[key] = TextEditingController(text: fieldText(current[key]));
      // Every field can take the focus: a click on the drawn card sends it.
      _focuses[key] = FocusNode();
      if (_isMultiChoice(key)) _adders[key] = TextEditingController();
    }
    _rarity = '${current['${cardFieldPrefix}rarity']}';
    _printedRarity = current['${cardFieldPrefix}printedRarity'] as String?;
    _infos = infos;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    if (_languageKnown && language == _language) return;
    _languageKnown = true;
    // The words turn to the language, and the other printings read in it.
    for (final key in _keys) {
      if (!_isWordField(key)) continue;
      final controller = _controllers[key];
      if (controller == null) continue;
      controller.text = ygoWord(language, ygoCanonical(_language, controller.text));
    }
    _language = language;
    _versions = _otherVersions(_infos);
    _seedName();
    _seedText();
    _fallbackName(ref.read(cardLanguagesProvider).data ?? language);
  }

  /// Gives the name field of the data language the name the card is
  /// listed under when the card's own names lack it: the fetched texts
  /// know translations. Once the texts are loaded, or at once when they are.
  void _seedName() {
    final data = ref.read(cardLanguagesProvider).data ?? _language;
    final nameKey = '${cardFieldPrefix}name.$data';
    final controller = _controllers[nameKey];
    if (controller == null) return;
    final base = fieldText(_bases[nameKey]);
    if (base.isNotEmpty && base != _fellBackTo) return;
    final card = widget.play.bases[_id] ?? widget.card;
    final shown = readShownVersion(ref, card, data)?.name;
    if (shown == null || shown.isEmpty) return;
    _bases[nameKey] = shown;
    if (controller.text.isEmpty || controller.text == _fellBackTo) controller.text = shown;
    _fellBackTo = null;
  }

  /// Gives the text field the wording the app carries in the data
  /// language (the details fetched may read English), unless the user
  /// typed another; the original the field reverts to is that wording.
  void _seedText() {
    final controller = _controllers['text'];
    if (controller == null) return;
    final data = ref.read(cardLanguagesProvider).data ?? _language;
    final card = widget.play.bases[_id] ?? widget.card;
    final version = readShownVersion(ref, card, data);
    if (version == null || version.text.isEmpty) return;
    final base = fieldText(_bases['text']);
    if (base == version.text) return;
    final untouched = controller.text == base;
    _bases['text'] = version.text;
    if (untouched) controller.text = version.text;
  }

  /// The name shown for [data] when the texts have none: the card's own
  /// in that language, else in English.
  void _fallbackName(String data) {
    final nameKey = '${cardFieldPrefix}name.$data';
    final controller = _controllers[nameKey];
    if (controller == null || controller.text.isNotEmpty) return;
    final own = widget.card.nameFor(data);
    if (own.isEmpty) return;
    if (fieldText(_bases[nameKey]).isEmpty) _bases[nameKey] = own;
    controller.text = own;
    _fellBackTo = own;
  }

  /// The other printings of the card (same base id) with details, as the
  /// editor reads their fields; two that read the same are one.
  List<CardVersion> _otherVersions(Map<String, CardInfo> infos) {
    final baseId = baseCardId(_id);
    final seen = <String>{};
    final versions = <CardVersion>[];
    // Another printing of the card: the same base id (One Piece's version
    // suffix), the same passcode (Yu-Gi-Oh!) or the same English name.
    bool sameCard(CardData card) =>
        baseCardId(card.id) == baseId ||
        (widget.card.passcode != null && card.passcode == widget.card.passcode) ||
        (widget.card.names['en'] != null && card.names['en'] == widget.card.names['en']);
    for (final (:card, listed: _) in widget.play.entries) {
      if (card.id == _id || !sameCard(card)) continue;
      final info = infos[card.id];
      if (info == null) continue;
      final fields = {
        for (final MapEntry(:key, :value) in editableInfoFields(info).entries) key: _shown(key, value),
        if (info is YgoCardInfo && info.kind == YgoKind.monster)
          ygoSubtypesKey: fieldText(ygoSubtypes(categories: info.categories)),
        if (info is YgoCardInfo) ...{
          ygoSetKey: splitPrintCode(info.setCode ?? '').set,
          ygoCodeKey: splitPrintCode(info.setCode ?? '').code,
        },
      };
      final edited = {
        for (final key in _keys)
          if (fields.containsKey(key)) key: fields[key]!,
      };
      if (!seen.add(edited.entries.map((e) => '${e.key}=${e.value}').join('\u0000'))) continue;
      // Named by what tells it apart: the version suffix, else the print code.
      final suffix = card.id.length > baseId.length && card.id.startsWith(baseId) ? card.id.substring(baseId.length + 1) : card.id;
      final rarity = card.printed.name;
      versions.add((id: card.id, label: '$suffix · $rarity', fields: edited));
    }
    return versions;
  }

  /// What [key] may read, from the card's names and texts per language
  /// (the flag says which) and from the other printings in the pool: each
  /// value once, as the editor shows it.
  List<_FieldValue> _valuesOf(String key) {
    final out = <_FieldValue>[];
    void add(String value, {String? language, String? label}) {
      final shown = _shown(key, value);
      if (shown.trim().isEmpty || out.any((v) => v.value == shown)) return;
      out.add((value: shown, language: language, label: label));
    }

    final card = widget.play.bases[_id] ?? widget.card;
    if (key.startsWith('${cardFieldPrefix}name')) {
      final languages = {ref.read(cardLanguagesProvider).data ?? _language, 'en', 'fr', ...card.names.keys};
      for (final language in languages) {
        if (readShownVersion(ref, card, language)?.name case final name?) add(name, language: language);
        if (card.names[language] case final name?) add(name, language: language);
      }
    } else if (key == 'text' && card.passcode != null) {
      final texts = ref.read(cardTextsProvider).value?[textKey(card.passcode!)] ?? const {};
      final l10n = AppLocalizations.of(context);
      for (final MapEntry(key: language, value: versions) in texts.entries) {
        for (final version in versions) {
          add(version.text,
              language: language,
              label: version.printings.isEmpty ? l10n.latestText : version.printings.join(', '));
        }
      }
    }
    for (final version in _versions) {
      if (version.fields[key] case final value?) add(value, label: version.label);
    }
    return out;
  }

  /// Whether [key] may read something else than it does now.
  bool _hasValues(String key) {
    final now = _shown(key, _valueOf(key));
    return _valuesOf(key).any((v) => v.value != now);
  }

  /// Lets the user pick what [key] reads among [_valuesOf].
  Future<void> _pickValue(String key) async {
    final values = _valuesOf(key);
    final now = _shown(key, _valueOf(key));
    final l10n = AppLocalizations.of(context);
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        key: ValueKey('fieldValues-$key'),
        title: Text(_label(key)),
        content: SizedBox(
          width: 560,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final (i, value) in values.indexed)
                ListTile(
                  key: ValueKey('fieldValue-$key-$i'),
                  dense: true,
                  selected: value.value == now,
                  leading: value.language == null
                      ? const Icon(Icons.style_outlined, size: 20)
                      : LanguageFlag(value.language!),
                  title: Text(value.value, maxLines: 6, overflow: TextOverflow.ellipsis),
                  subtitle: value.label == null ? null : Text(value.label!),
                  trailing: value.value == now ? const Icon(Icons.check, size: 18) : null,
                  onTap: () => Navigator.pop(context, value.value),
                ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel))],
      ),
    );
    if (picked == null || !mounted) return;
    if (key == 'setCode' && _controllers.containsKey(ygoSetKey)) {
      final (:set, :code) = splitPrintCode(picked);
      setState(() {
        _controllers[ygoSetKey]!.text = set;
        _controllers[ygoCodeKey]!.text = code;
      });
      return;
    }
    setState(() {
      _controllers[key]?.text = picked;
      if (_isMultiChoice(key)) _refreshOptions(key);
    });
  }

  /// Takes fields from another printing: every field, or [field] alone,
  /// each change shown before it is made.
  Future<void> _prefill({String? field}) async {
    final split = _controllers.containsKey(ygoSetKey);
    final keys = [
      for (final key in _keys)
        if (split && key == 'setCode')
          key
        else if (!(split && (key == ygoSetKey || key == ygoCodeKey)) &&
            _controllers.containsKey(key) &&
            !_isDerived(key) &&
            !hiddenFields.contains(key) &&
            _applies(key))
          key,
    ];
    final picked = await showPrefillDialog(
      context,
      versions: _versions,
      current: {for (final key in keys) key: _shown(key, _valueOf(key))},
      keys: keys,
      label: _label,
      field: field,
    );
    if (picked == null || !mounted) return;
    setState(() {
      for (final MapEntry(:key, :value) in picked.entries) {
        if (key == 'setCode' && split) {
          final (:set, :code) = splitPrintCode(value);
          _controllers[ygoSetKey]!.text = set;
          _controllers[ygoCodeKey]!.text = code;
          continue;
        }
        _controllers[key]?.text = value;
        if (_isMultiChoice(key)) _refreshOptions(key);
      }
    });
  }

  @override
  void dispose() {
    for (final c in [..._controllers.values, ..._adders.values]) {
      c.dispose();
    }
    for (final f in _focuses.values) {
      f.dispose();
    }
    super.dispose();
  }

  bool _isChoice(String key) => choiceFields.contains(key) && _bases[key] is String?;

  bool _isMultiChoice(String key) => multiChoiceFields.containsKey(key) && _bases[key] is List;

  /// Whether [key] reads something else than its original.
  bool _isCustom(String key) => fieldText(_valueOf(key)) != fieldText(_bases[key]);

  Object? _valueOf(String key) {
    if (key == '${cardFieldPrefix}rarity') return _rarity;
    if (key == '${cardFieldPrefix}printedRarity') return _printedRarity;
    if (key == 'setCode' && _controllers.containsKey(ygoSetKey)) {
      // The set code follows its set and number; none when both are empty.
      final code = joinPrintCode(_controllers[ygoSetKey]!.text, _controllers[ygoCodeKey]!.text);
      return code.isEmpty ? null : code;
    }
    if (_game == Game.ygo && _controllers.containsKey(ygoSubtypesKey) && _isDerived(key)) {
      // The categories, frame and type string follow the subtypes: the
      // known ones in their usual order, then the words of one's own.
      final picked = _picked(ygoSubtypesKey);
      final categories = [
        for (final c in ygoCategoryOrder)
          if (picked.contains(c)) c,
        for (final w in picked)
          if (!ygoCategoryOrder.contains(w)) w,
      ];
      return switch (key) {
        'categories' => categories,
        'frameType' => ygoFrameFromCategories(categories) ?? _bases[key],
        _ => ygoTypeString(categories, '${_bases[key] ?? ''}'),
      };
    }
    return parseFieldText(_kept(key, _controllers[key]!.text), _bases[key], key: key);
  }

  /// The fields told from the subtypes rather than edited; the tribe (or a
  /// spell's kind) is a field of its own.
  bool _isDerived(String key) => _game == Game.ygo && derivedFields.contains(key) && key != 'race';

  /// Whether [key] applies to the card as it reads now: a spell or a trap
  /// has no attribute, level, stats nor subtypes; a link monster has a
  /// link rating and markers instead of a level; a scale is a pendulum's.
  bool _applies(String key) {
    if (_game != Game.ygo) return true;
    final monster = _ygoMonster;
    final picked = _controllers.containsKey(ygoSubtypesKey) ? _picked(ygoSubtypesKey) : const <String>[];
    return switch (key) {
      'attribute' || 'level' || 'atk' || 'def' || 'linkRating' || 'linkMarkers' || 'scale' || ygoSubtypesKey
          when !monster =>
        false,
      'linkRating' || 'linkMarkers' => picked.contains('Link'),
      'level' || 'def' => !picked.contains('Link'),
      'scale' => picked.contains('Pendulum'),
      _ => true,
    };
  }

  /// The type line the card reads with, from the fields as they are.
  /// The Yu-Gi-Oh! details as the fields make them now, to draw the card
  /// as it will be; `null` for another game, a card without details, or
  /// values that make no card (a level that is no number).
  YgoCardInfo? get _drawnInfo {
    final base = _baseInfo;
    if (base is! YgoCardInfo) return null;
    final json = base.toJson();
    for (final key in _keys) {
      if (key.startsWith(cardFieldPrefix) || key == ygoSubtypesKey || key == ygoSetKey || key == ygoCodeKey) continue;
      final value = _valueOf(key);
      value == null ? json.remove(key) : json[key] = value;
    }
    try {
      final info = CardInfo.fromJson(json);
      return info is YgoCardInfo ? info : null;
    } on Object {
      return null;
    }
  }

  /// A click on a part of the drawn card: the level is picked in a dialog,
  /// the other parts send the focus to their field (the name is not edited).
  Future<void> _editPart(YgoCardPart part) async {
    switch (part) {
      case YgoCardPart.attribute:
        _focusField('attribute');
      case YgoCardPart.level:
        await _pickLevel();
      case YgoCardPart.name:
        _focusField(_nameKey);
      case YgoCardPart.type:
        _focusField('race');
      case YgoCardPart.text:
        _focusField('text');
      case YgoCardPart.atk:
        _focusField('atk');
      case YgoCardPart.def:
        _focusField('def');
      case YgoCardPart.link:
        _focusField('linkRating');
      case YgoCardPart.set:
        _focusField(ygoSetKey);
      case YgoCardPart.code:
        _focusField(ygoCodeKey);
    }
  }

  /// The name field shown: the one of the data language (the others stay
  /// as they are), English when the card has no name there to edit.
  String get _nameKey {
    final own = '${cardFieldPrefix}name.${dataLanguage(ref, context)}';
    return _controllers.containsKey(own) ? own : '${cardFieldPrefix}name.en';
  }

  /// The name the drawn card shows: the one typed, else the card's own.
  String get _drawnName => switch (_controllers[_nameKey]?.text.trim()) {
    final String name when name.isNotEmpty => name,
    _ => shownName(ref, widget.card, dataLanguage(ref, context)),
  };

  /// Sends the focus to the field of [key], which scrolls it into view; a
  /// choice field opens its list.
  void _focusField(String key) {
    _focuses[key]?.requestFocus();
    if (_isChoice(key)) _pickChoice(key);
  }

  /// Opens the list of [key]'s options and takes the one picked; "Custom…"
  /// asks for a value of the user's own.
  Future<void> _pickChoice(String key) async {
    final picked = await pickChoice(
      context,
      title: _label(key),
      game: _game,
      fieldKey: key,
      options: _options(key),
      current: _controllers[key]!.text,
      iconValue: (option) => _kept(key, option),
    );
    if (picked == null || !mounted) return;
    if (picked == customChoice) {
      await _addOption(key);
    } else {
      setState(() => _controllers[key]!.text = picked);
    }
  }

  /// The link markers as the field reads them.
  List<String> get _markers => _picked('linkMarkers');

  /// Turns [marker] on or off among the card's link markers.
  void _toggleMarker(String marker) {
    final markers = _markers;
    setState(() {
      _controllers['linkMarkers']?.text = (markers.contains(marker)
              ? markers.where((m) => m != marker)
              : [for (final m in YgoCardFace.linkMarkerNames) if (m == marker || markers.contains(m)) m])
          .join(', ');
    });
  }

  /// Lets the user turn the link arrows on and off, in a dialog drawn as
  /// the card's corners: a click on an arrow toggles it, the card follows.
  Future<void> _pickLinkMarkers() async {
    if (!_controllers.containsKey('linkMarkers')) return;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final l10n = AppLocalizations.of(context);
          final theme = Theme.of(context);
          final markers = _markers;
          Widget arrow(String? marker, IconData icon) => SizedBox(
                width: 56,
                height: 56,
                child: marker == null
                    ? Center(
                        child: Text(_controllers['linkRating']?.text.trim() ?? '', style: theme.textTheme.titleLarge))
                    : IconButton.filledTonal(
                        key: ValueKey('marker-$marker'),
                        isSelected: markers.contains(marker),
                        selectedIcon: Icon(icon, color: Colors.white),
                        // Lit red, as the arrow is on the card.
                        style: IconButton.styleFrom(
                          backgroundColor: markers.contains(marker) ? const Color(0xFFD9321C) : null,
                        ),
                        icon: Icon(icon),
                        onPressed: () {
                          _toggleMarker(marker);
                          setDialogState(() {});
                        },
                      ),
              );
          return AlertDialog(
            key: const Key('linkMarkersDialog'),
            title: Text(l10n.linkMarkersTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final row in [
                  [('Top-Left', Icons.north_west), ('Top', Icons.north), ('Top-Right', Icons.north_east)],
                  [('Left', Icons.west), (null, Icons.circle), ('Right', Icons.east)],
                  [('Bottom-Left', Icons.south_west), ('Bottom', Icons.south), ('Bottom-Right', Icons.south_east)],
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [for (final (marker, icon) in row) arrow(marker, icon)],
                  ),
              ],
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.close))],
          );
        },
      ),
    );
  }

  /// Picks the level (or rank) from none to twelve.
  Future<void> _pickLevel() async {
    final controller = _controllers['level'];
    if (controller == null) return;
    final current = int.tryParse(controller.text.trim()) ?? 0;
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        key: const Key('pickLevel'),
        title: Text(_label('level')),
        contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var level = 0; level <= 12; level++)
                ChoiceChip(
                  key: ValueKey('level-$level'),
                  label: Text(level == 0 ? '—' : '$level'),
                  selected: level == current,
                  showCheckmark: false,
                  onSelected: (_) => Navigator.pop(context, level),
                ),
            ],
          ),
        ],
      ),
    );
    if (picked != null && mounted) setState(() => controller.text = picked == 0 ? '' : '$picked');
  }

  String get _typeLine {
    final line = computedTypeLine(_game, {for (final key in _keys) key: _valueOf(key)});
    // A Yu-Gi-Oh! type line reads in the language, as on the drawn card.
    return _game == Game.ygo ? line.split(' / ').map((w) => ygoWord(_language, w)).join(' / ') : line;
  }

  /// The words picked in a multiple-choice field.
  List<String> _picked(String key) => [
    for (final w in _controllers[key]!.text.split(','))
      if (w.trim().isNotEmpty) w.trim(),
  ];

  void _setPicked(String key, List<String> words) {
    setState(() => _controllers[key]!.text = words.join(', '));
    // The list of words still to pick only follows what is typed: tell it
    // the picked ones changed, so a word taken out is offered again at once.
    _refreshOptions(key);
  }

  /// Has the list of words still to pick of [key] worked out again, and
  /// shown when its field has the focus: it only follows what is typed.
  void _refreshOptions(String key) {
    if (_adders[key] case final adder?) {
      final typed = adder.value;
      adder.value = typed.copyWith(text: '${typed.text} ');
      adder.value = typed;
    }
  }

  /// Whether the card is a Yu-Gi-Oh! monster (or not known to be a spell
  /// or a trap), as its supertype field reads now: its subtypes are a
  /// tribe and categories.
  bool get _ygoMonster => switch (_controllers[ygoSupertypeKey]?.text) {
    final String typed when typed.trim().isNotEmpty =>
      YgoKind.fromLabel(_kept(ygoSupertypeKey, typed)) == YgoKind.monster,
    _ => _baseInfo is! YgoCardInfo || (_baseInfo as YgoCardInfo).kind == YgoKind.monster,
  };

  bool _isYgoSubtypes(String key) => _game == Game.ygo && key == ygoSubtypesKey;

  /// Adds [word] to the words picked for [key]. A Yu-Gi-Oh! monster's
  /// subtypes stay in printed order (Synchro, Pendulum, Tuner, Effect),
  /// words of one's own last.
  void _addPicked(String key, String word) {
    final words = [..._picked(key), word];
    _setPicked(
      key,
      _isYgoSubtypes(key)
          ? [
              for (final c in ygoPrintOrder)
                if (words.contains(c)) c,
              for (final w in words)
                if (!ygoPrintOrder.contains(w)) w,
            ]
          : words,
    );
  }

  void _revert(String key) => setState(() {
    if (key == '${cardFieldPrefix}rarity') {
      _rarity = '${_bases[key]}';
    } else if (key == '${cardFieldPrefix}printedRarity') {
      _printedRarity = _bases[key] as String?;
    } else if (key == 'setCode' && _controllers.containsKey(ygoSetKey)) {
      final (:set, :code) = splitPrintCode('${_bases[key] ?? ''}');
      _controllers[ygoSetKey]!.text = set;
      _controllers[ygoCodeKey]!.text = code;
    } else {
      _controllers[key]!.text = _shown(key, _bases[key]);
    }
  });

  /// The pool with the fields as they read now kept as customs.
  Pool _customized() {
    var pool = _latestPool;
    for (final key in _keys) {
      // The subtypes field is the editor's own: its parts are what is kept.
      if ((key == ygoSubtypesKey || key == ygoSetKey || key == ygoCodeKey) && _game == Game.ygo) continue;
      final custom = _isCustom(key);
      pool = pool.withCustom(_id, key, custom ? _valueOf(key) : null, remove: !custom);
    }
    return pool;
  }

  Future<void> _apply() async {
    final pool = _customized();
    if (pool.customs != widget.play.pool.customs) {
      await ref.read(poolsProvider.notifier).save(pool);
    }
    if (mounted) Navigator.pop(context, true);
  }

  /// Keeps the fields, and a picture of the drawn card at its printed
  /// size as the card's picture from now on (its own print comes back
  /// from the artwork picker).
  Future<void> _saveRender() async {
    final cache = ref.read(cardImageCacheProvider);
    if (cache == null) return;
    // Drawn sharp for the picture, then as before.
    setState(() => _capturing = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      final boundary = _renderKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) return;
      final image = await boundary.toImage(pixelRatio: YgoCardFace.width / boundary.size.width);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null || !mounted) return;
      final key = 'render-${widget.play.pool.id}-$_id-${DateTime.now().millisecondsSinceEpoch}'
          .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      await cache.store(key, bytes.buffer.asUint8List());
      final pool = _customized().withArtwork(_id, renderedArtwork(key));
      await ref.read(poolsProvider.notifier).save(pool);
      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  /// Every option of a choice field: the pool's values and the user's, sorted.
  List<String> _options(String key) {
    final added = ref.watch(customFieldOptionsProvider((_game, key)));
    final base = _bases[key];
    return {
      // Every tribe of the game for a Yu-Gi-Oh! monster, every kind for a
      // spell or a trap, whatever the pool's cards hold.
      if (_game == Game.ygo && key == 'race') ...(_ygoMonster ? ygoMonsterTypes : ygoSpellTrapKinds),
      // Every attribute and supertype of the game.
      if (_game == Game.ygo && key == 'attribute') ...ygoAttributes,
      if (key == ygoSupertypeKey) ...ygoSupertypes,
      // The pool's own values, a spell's kind kept out of a monster's tribes
      // (and the other way round).
      for (final option in _poolOptions[key] ?? const <String>{})
        if (!(_game == Game.ygo && key == 'race') ||
            (_ygoMonster ? !ygoSpellTrapKinds.contains(option) : !ygoMonsterTypes.contains(option)))
          option,
      if (base is String && base.isNotEmpty) base,
      ...added,
    }.map((option) => _shown(key, option)).toSet().toList()..sort();
  }

  /// Asks for a new option of [key], kept for good, and picks it.
  Future<void> _addOption(String key) async {
    final l10n = AppLocalizations.of(context);
    final option = await askName(context, l10n.customOptionTitle(_label(key)), label: _label(key));
    if (option == null || !mounted) return;
    ref.read(customFieldOptionsProvider((_game, key)).notifier).add(option);
    setState(() => _controllers[key]!.text = option);
  }

  /// A field's name as the user reads it: `manaCost` as "Mana cost",
  /// `card.name.fr` as "Name (fr)".
  String _label(String key) {
    // A Yu-Gi-Oh! monster's type is its tribe, a spell's or a trap's its kind.
    if (_game == Game.ygo && key == 'race') {
      final l10n = AppLocalizations.of(context);
      return _ygoMonster ? l10n.fieldTribe : l10n.fieldSpellKind;
    }
    if (key == ygoSupertypeKey) return AppLocalizations.of(context).fieldSupertype;
    var name = key.startsWith(cardFieldPrefix) ? key.substring(cardFieldPrefix.length) : key;
    // The one name shown is "Name": its language is the data language.
    if (name.startsWith('name.')) return AppLocalizations.of(context).fieldName;
    final words = name.replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]!.toLowerCase()}');
    return words[0].toUpperCase() + words.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // The texts may load after the sheet opened: the name follows.
    ref.listen(cardTextsProvider, (_, _) => setState(() {
      _seedName();
      _seedText();
    }));

    // What leads a field on its line: its icon and name, then the custom
    // flag and the way back to the original.
    List<Widget> leading(String key, {double nameWidth = 150}) {
      final custom = _isCustom(key);
      final base = _shown(key, _bases[key]);
      final choices = (_controllers.containsKey(key) || key == 'setCode') && _hasValues(key);
      return [
        SizedBox(
          width: nameWidth,
          child: Row(
            children: [
              SizedBox(
                width: 26,
                child: switch (fieldIcon(key)) {
                  null => null,
                  final icon => Align(
                    alignment: Alignment.centerLeft,
                    child: Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
                  ),
                },
              ),
              Expanded(child: Text(_label(key), style: theme.textTheme.bodyMedium)),
            ],
          ),
        ),
        // The slot of the values button: what the field may read, from
        // the card's languages and its other printings.
        if (_valuesSlot)
          SizedBox(
            width: 24,
            child: choices
                ? IconButton(
                    key: ValueKey('values-$key'),
                    tooltip: l10n.pickFieldValue,
                    icon: const Icon(Icons.unfold_more, size: 18),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    onPressed: () => _pickValue(key),
                  )
                : null,
          ),
        // The custom flag and the way back, right of the name.
        SizedBox(
          width: 24,
          child: custom
              ? Icon(Icons.brush, key: ValueKey('custom-$key'), size: 18, color: theme.colorScheme.primary)
              : null,
        ),
        SizedBox(
          width: 32,
          child: custom
              ? IconButton(
                  key: ValueKey('revert-$key'),
                  tooltip: l10n.revertField(base.isEmpty ? l10n.fieldEmpty : base),
                  icon: const Icon(Icons.restart_alt, size: 20),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  onPressed: () => _revert(key),
                )
              : null,
        ),
        const SizedBox(width: 8),
      ];
    }

    Widget row(String key, Widget field) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          ...leading(key),
          Expanded(child: field),
        ],
      ),
    );

    // A field typed as plain text.
    Widget textField(String key) => TextField(
      key: ValueKey('field-$key'),
      controller: _controllers[key],
      focusNode: _focuses[key],
      maxLines: key == 'text' ? null : 1,
      decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
      onChanged: (_) => setState(() {}),
    );

    // A multiple-choice field: the picked words as chips, one more typed
    // with the known words offered as one types.
    Widget multiChoiceField(String key) {
      final picked = _picked(key);
      final options = [
        for (final option in {
          ...multiChoiceFields[key]!,
          ...?_poolOptions[key],
          ...ref.watch(customFieldOptionsProvider((_game, key))),
        })
          option,
      ]..sort();
      return Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final word in picked)
            InputChip(
              key: ValueKey('pick-$key-$word'),
              avatar: valueIconWidget(_game, key, word, size: 18),
              label: Text(word),
              visualDensity: VisualDensity.compact,
              onDeleted: () => _setPicked(key, [
                for (final w in picked)
                  if (w != word) w,
              ]),
            ),
          SizedBox(
            width: 200,
            child: RawAutocomplete<String>(
              // A focus node comes with its controller, or with neither.
              textEditingController: _adders[key],
              focusNode: _focuses[key],
              optionsBuilder: (value) {
                // The words picked as they are now, not as they were when
                // this list was last built.
                final now = _picked(key);
                final query = value.text.trim().toLowerCase();
                return [
                  for (final option in options)
                    if (!now.contains(option) && option.toLowerCase().contains(query)) option,
                ];
              },
              onSelected: (option) {
                // The picked word becomes a chip: the field is free again.
                _adders[key]?.clear();
                _addPicked(key, option);
              },
              fieldViewBuilder: (context, controller, focusNode, onSubmitted) => TextField(
                key: ValueKey('field-$key'),
                controller: controller,
                focusNode: focusNode,
                decoration: InputDecoration(isDense: true, border: const OutlineInputBorder(), hintText: l10n.addWord),
                // A click on the field shows the words again, also when
                // it already had the focus.
                onTap: () => _refreshOptions(key),
                onSubmitted: (text) {
                  // A word of one's own is kept among the known ones.
                  final word = text.trim();
                  if (word.isNotEmpty && !picked.contains(word)) {
                    ref.read(customFieldOptionsProvider((_game, key)).notifier).add(word);
                    _addPicked(key, word);
                  }
                  controller.clear();
                },
              ),
              optionsViewBuilder: (context, onSelected, options) => Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240, maxWidth: 240),
                    child: ListView(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      children: [
                        for (final option in options)
                          ListTile(
                            dense: true,
                            leading: ValueIcon(_game, key, _kept(key, option), size: 22),
                            title: Text(option),
                            onTap: () => onSelected(option),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    // A choice field: what it reads, the list opened by a click on it, with
    // a search box over it.
    Widget choiceField(String key) => TextField(
      key: ValueKey('field-$key'),
      controller: _controllers[key],
      focusNode: _focuses[key],
      readOnly: true,
      mouseCursor: SystemMouseCursors.click,
      decoration: InputDecoration(
        isDense: true,
        border: const OutlineInputBorder(),
        prefixIcon: switch (valueIconWidget(
          _game,
          key,
          _kept(key, _controllers[key]!.text),
          size: 22,
          key: ValueKey('valueIcon-$key'),
        )) {
          null => null,
          // Its own size, not stretched to the field's height.
          final icon => Padding(padding: const EdgeInsets.all(8), child: icon),
        },
        prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
        suffixIcon: const Icon(Icons.arrow_drop_down),
      ),
      onTap: () => _pickChoice(key),
    );

    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Text(l10n.editCard, style: theme.textTheme.titleLarge),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(l10n.editCardHint, style: theme.textTheme.bodySmall),
        ),
        Expanded(
          child: Builder(
            builder: (context) {
              // The last of the fields a type line is made of: it reads under it.
              final typeLineAfter = _keys
                  .where((k) => const {'supertypes', 'types', 'type', 'subtypes'}.contains(k) && !_isDerived(k))
                  .lastOrNull;
              // Every row is built, so any field can be focused from the card.
              final fields = SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_hasDetails)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, size: 18, color: theme.colorScheme.onSurfaceVariant),
                            const SizedBox(width: 8),
                            Expanded(child: Text(l10n.noDetailsHint, style: theme.textTheme.bodySmall)),
                            TextButton.icon(
                              key: const Key('fetchDetails'),
                              onPressed: _fetching || ref.read(cardInfoFetcherProvider) == null ? null : _fetchDetails,
                              icon: const Icon(Icons.cloud_download_outlined, size: 18),
                              label: Text(l10n.fetchDetails),
                            ),
                          ],
                        ),
                      ),
                    // What can be done with the whole card: prefilled from
                    // another printing, kept as a picture.
                    Wrap(
                      spacing: 8,
                      children: [
                        if (_versions.isNotEmpty)
                          TextButton.icon(
                            key: const Key('prefillCard'),
                            onPressed: _prefill,
                            icon: const Icon(Icons.file_download_outlined, size: 18),
                            label: Text(l10n.prefillFromVersion),
                          ),
                        if (_game == Game.ygo && ref.watch(cardImageCacheProvider) != null)
                          TextButton.icon(
                            key: const Key('editArtwork'),
                            onPressed: _pickArtwork,
                            icon: const Icon(Icons.image_outlined, size: 18),
                            label: Text(l10n.chooseArtwork),
                          ),
                        if (_drawnInfo != null && ref.watch(cardImageCacheProvider) != null)
                          Tooltip(
                            message: l10n.saveRenderHint,
                            child: TextButton.icon(
                              key: const Key('saveRender'),
                              onPressed: _capturing ? null : _saveRender,
                              icon: const Icon(Icons.photo_camera_outlined, size: 18),
                              label: Text(l10n.saveRender),
                            ),
                          ),
                      ],
                    ),
                    for (final key in _keys) ...[
                      // Not edited here: what follows other fields, the rarities
                      // (a matter of the pool's tags) and whether the card has
                      // an effect (its subtypes say it). DEF sits on ATK's line.
                      // The names of other languages than the data one are not edited.
                      if (key.startsWith('${cardFieldPrefix}name') && key != _nameKey)
                        const SizedBox.shrink()
                      else if (!_applies(key) || key == 'linkMarkers')
                        const SizedBox.shrink()
                      else if (key == 'linkRating')
                        // The rating, and the arrows picked in a dialog.
                        row(
                          key,
                          Row(
                            children: [
                              Expanded(child: textField(key)),
                              const SizedBox(width: 4),
                              IconButton(
                                key: const Key('linkMarkersButton'),
                                tooltip: l10n.linkMarkersTitle,
                                icon: const Icon(Icons.open_with),
                                onPressed: _pickLinkMarkers,
                              ),
                            ],
                          ),
                        )
                      else if (key == ygoSetKey && _controllers.containsKey(ygoCodeKey))
                        // The set code as one line: its set, a dash, its number.
                        row(
                          'setCode',
                          Row(
                            key: const Key('setCodeRow'),
                            children: [
                              Expanded(child: textField(ygoSetKey)),
                              const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('-')),
                              Expanded(child: textField(ygoCodeKey)),
                            ],
                          ),
                        )
                      else if (key == ygoCodeKey && _controllers.containsKey(ygoSetKey))
                        const SizedBox.shrink()
                      else if (_isDerived(key) || hiddenFields.contains(key) || (key == 'def' && _keys.contains('atk')))
                        const SizedBox.shrink()
                      else if (_isMultiChoice(key))
                        row(key, multiChoiceField(key))
                      else if (key == 'atk' && _keys.contains('def') && _applies('def'))
                        Padding(
                          key: const Key('statsRow'),
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              ...leading('atk'),
                              Expanded(child: textField('atk')),
                              const SizedBox(width: 16),
                              ...leading('def', nameWidth: 70),
                              Expanded(child: textField('def')),
                            ],
                          ),
                        )
                      else if (_isChoice(key))
                        row(key, choiceField(key))
                      else
                        row(key, textField(key)),
                      // The type line as those fields make it, live, under them.
                      if (key == typeLineAfter)
                        Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 10),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 150,
                                child: Row(
                                  children: [
                                    const SizedBox(width: 26),
                                    Expanded(child: Text(l10n.typeLine, style: theme.textTheme.bodySmall)),
                                  ],
                                ),
                              ),
                              // As wide as a row's prefill, custom flag and revert buttons.
                              SizedBox(width: _valuesSlot ? 88 : 64),
                              Expanded(
                                child: Text(_typeLine, key: const Key('typeLine'), style: theme.textTheme.titleSmall),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              );
              return fields;
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            children: [
              const Spacer(),
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
              const SizedBox(width: 8),
              FilledButton(key: const Key('applyCardEdit'), onPressed: _apply, child: Text(l10n.apply)),
            ],
          ),
        ),
      ],
    );

    // The card as its fields make it, beside them when there is room: as
    // tall as the sheet, as long as the fields keep enough width.
    return LayoutBuilder(
      builder: (context, constraints) {
        final drawn = constraints.maxWidth >= 760 ? _drawnInfo : null;
        if (drawn == null) return form;
        const ratio = YgoCardFace.width / YgoCardFace.height;
        const hint = 30.0;
        final height = constraints.maxHeight - 16;
        final width = ((height - hint) * ratio).clamp(160.0, constraints.maxWidth - 16 - 480);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 0, 16),
              child: SizedBox(
                width: width,
                height: height,
                child: Column(
                  children: [
                    Flexible(
                      child: AspectRatio(
                        aspectRatio: ratio,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(width / 22),
                          child: RepaintBoundary(
                            key: _renderKey,
                            child: GeneratedYgoCard(
                              key: const Key('editDrawnCard'),
                              card: _shownCard,
                              info: drawn,
                              name: _drawnName,
                              code: _valueOf('setCode') as String? ?? '',
                              onPart: _editPart,
                              onMarker: (_) => _pickLinkMarkers(),
                              sharp: _capturing,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        l10n.editOnCardHint,
                        style: theme.textTheme.bodySmall,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: form),
          ],
        );
      },
    );
  }
}
