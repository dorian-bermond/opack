import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/card_languages.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../../shared/widgets/exit_button.dart';
import '../../draft/presentation/draft_extras.dart';
import '../../multiplayer/domain/protocol.dart';
import '../../card_info/data/card_info_repository.dart';
import '../../card_info/domain/card_filter.dart';
import '../../card_info/domain/card_info.dart';
import '../../card_info/presentation/filter_sheet.dart';
import '../../card_info/presentation/labels.dart';
import '../../card_render/generated_card.dart';
import '../../card_text/presentation/card_details_sheet.dart';
import '../../catalog/domain/models.dart';
import '../../packs/domain/pack_source.dart';
import '../../packs/presentation/booster_to_open.dart';
import '../../packs/presentation/opening_mode.dart';
import '../../packs/presentation/pack_stack.dart';
import '../../pools/domain/pool.dart';
import '../../pools/presentation/pool_view.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/presentation/pool_widgets.dart';
import '../../pools/presentation/pool_loader.dart';

class SealedScreen extends StatelessWidget {
  const SealedScreen({super.key, required this.game, required this.poolId, this.formatId});

  final Game game;
  final String poolId;

  /// The format to play; the pool's first sealed format without.
  final String? formatId;

  @override
  Widget build(BuildContext context) => PoolLoader(
    poolId: poolId,
    builder: (context, pool) {
      final l10n = AppLocalizations.of(context);
      final formats = pool.pool.playFormats.where((f) => f.kind == FormatKind.sealed);
      final format = formats.where((f) => f.id == formatId).firstOrNull ?? formats.firstOrNull;
      if (format == null || !pool.canPlay(format)) {
        return PoolTooSmall(pool: pool, neededPacks: format?.rounds.length ?? game.sealedPackCount);
      }
      final sources = <String, PackSource>{};
      return SealedView(
        game: pool.pool.game,
        play: pool,
        title: l10n.sealedPool,
        subtitle: [
          pool.name,
          pool.config.label(AppLocalizations.of(context)),
          l10n.packsCount(format.rounds.length),
        ].join(' · '),
        deal: () => [
          for (final round in format.rounds)
            (sources[round.booster] ??= pool.boosterPlay(round.booster)!.newSource()).nextPack(),
        ],
      );
    },
  );
}

/// One card of a sealed deal: which pack it came in and its place in it.
typedef SealedCard = ({int pack, int slot, CardData card});

/// The cards of [packs] in [order]: pack after pack (A1, A2… B1, B2…),
/// slot after slot (A1, B1… A2, B2…), or the best first (by rarity, packs
/// and slots breaking ties).
List<SealedCard> sealedOrder(List<List<CardData>> packs, SealedOrder order) {
  final cards = [
    for (final (p, pack) in packs.indexed)
      for (final (s, card) in pack.indexed) (pack: p, slot: s, card: card),
  ];
  switch (order) {
    case SealedOrder.byBooster:
      return cards;
    case SealedOrder.bySlot:
      return cards..sort((a, b) => a.slot != b.slot ? a.slot - b.slot : a.pack - b.pack);
    case SealedOrder.byQuality:
      return cards..sort(
        (a, b) => a.card.rarity != b.card.rarity
            ? b.card.rarity.index - a.card.rarity.index
            : a.pack != b.pack
            ? a.pack - b.pack
            : a.slot - b.slot,
      );
  }
}

/// Opens the packs [deal] gives (a fresh deal of a pool, or the packs a
/// host sent) the way a loose pack is opened (a grid of face-down cards,
/// or a stack swiped card by card), in the order the user picks, by hand
/// or on their own; the cards opened can be sorted, filtered and exported.
class SealedView extends ConsumerStatefulWidget {
  const SealedView({
    super.key,
    required this.title,
    required this.subtitle,
    required this.deal,
    this.canRedeal = true,
    this.game,
    this.play,
    this.overview = const [],
  });

  final String title;
  final String subtitle;
  final List<List<CardData>> Function() deal;

  /// Everyone's packs, in a room, to look over; nothing alone.
  final List<SeatPool> overview;

  /// Whether "deal again" makes sense: not with packs dealt elsewhere.
  final bool canRedeal;

  /// The game, for the filters; none without it.
  final Game? game;

  /// The pool the cards come from, for their details.
  final PlayPool? play;

  @override
  ConsumerState<SealedView> createState() => _SealedViewState();
}

class _SealedViewState extends ConsumerState<SealedView> {
  late List<List<CardData>> _packs = widget.deal();

  /// Cards turned face up, as (pack, slot), so a change of order keeps them.
  final Set<(int, int)> _revealed = {};
  int _deals = 0;

  /// Whether the cards turn on their own, and how fast; paused, the pace
  /// goes back to slow.
  bool _playing = false;
  SealedPace _pace = SealedPace.slow;
  Timer? _auto;

  /// The pause before the next booster comes by itself, the one in hand
  /// all seen (see [stopAfterBoosterProvider]).
  Timer? _advance;

  /// The stack opened on its spread at once.
  bool _allAtOnce = false;

  /// The booster in hand while the deal's boosters are opened one by one
  /// (see [openBoostersProvider]), and whether it is torn open, its cards
  /// showing; `null` once they all are, or when they are not opened by hand.
  late int? _opening = ref.read(openBoostersProvider) && _packs.isNotEmpty ? 0 : null;
  bool _torn = false;

  /// The booster in hand is open: its first card was seen in the tear.
  void _tearOpen() => setState(() {
    _torn = true;
    _revealed.add((_opening!, 0));
  });

  /// On to the next booster; after the last, to the whole pool, face up.
  void _nextBooster() => setState(() {
    _advance?.cancel();
    _advance = null;
    final next = _opening! + 1;
    _torn = false;
    if (next < _packs.length) {
      _opening = next;
    } else {
      _endOpening();
    }
  });

  /// Every booster open at once: the whole pool, face up.
  void _endOpening() {
    _opening = null;
    _torn = false;
    _revealed.addAll([
      for (final (p, pack) in _packs.indexed)
        for (var s = 0; s < pack.length; s++) (p, s),
    ]);
    _allAtOnce = true;
  }

  /// The boosters opened one by one: the one in hand sealed, then its
  /// cards, turned as a loose pack's are, before the next.
  Widget _openingScreen(BuildContext context, int index) {
    final l10n = AppLocalizations.of(context);
    final swipe = ref.watch(openingModeProvider) == OpeningMode.swipe;
    final pack = _packs[index];
    final last = index == _packs.length - 1;
    final count = l10n.boosterOf(index + 1, _packs.length);
    // Every card seen and no stop asked: the next booster after a breath.
    final allSeen = _torn && [for (var i = 0; i < pack.length; i++) (index, i)].every(_revealed.contains);
    if (allSeen && !ref.watch(stopAfterBoosterProvider) && _advance == null) {
      _advance = Timer(const Duration(milliseconds: 900), () {
        _advance = null;
        if (mounted && _opening == index) _nextBooster();
      });
    }
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(widget.title),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${widget.subtitle} · $count', key: const Key('sealedBoosterCount')),
          ),
        ),
        actions: [
          IconButton(
            key: const Key('sealedSkipOpening'),
            tooltip: l10n.skipOpening,
            icon: const Icon(Icons.skip_next),
            onPressed: () => setState(_endOpening),
          ),
          if (widget.overview.isNotEmpty)
            IconButton(
              key: const Key('sealedOverviewButton'),
              tooltip: l10n.poolsOverview,
              icon: const Icon(Icons.public),
              onPressed: () => showPoolsOverview(context, widget.overview, play: widget.play),
            ),
          ExitButton(message: l10n.exitSealed),
        ],
      ),
      body: !_torn
          ? BoosterToOpen(
              play: widget.play,
              label: widget.title,
              game: widget.game ?? Game.ygo,
              packKey: ValueKey('sealedBooster-$_deals-$index'),
              onOpen: _tearOpen,
              onTear: () => CardTile(card: pack.first),
              below: [
                const SizedBox(height: 4),
                Text(count, style: Theme.of(context).textTheme.labelMedium),
              ],
            )
          : swipe
          ? PackStack(
              key: ValueKey('sealedOpen-$_deals-$index'),
              cards: pack,
              asideHint: true,
              onFlyOut: (i, {required left}) => setState(() {
                _revealed.add((index, i));
                if (left) _aside.add((index, i));
              }),
            )
          : CardGrid(
              key: ValueKey('sealedOpen-$_deals-$index'),
              itemCount: pack.length,
              itemBuilder: (context, i) => _tile((pack: index, slot: i, card: pack[i])),
            ),
      bottomNavigationBar: !_torn
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: swipe || [for (var i = 0; i < pack.length; i++) (index, i)].every(_revealed.contains)
                            ? null
                            : () =>
                                  setState(() => _revealed.addAll([for (var i = 0; i < pack.length; i++) (index, i)])),
                        child: Text(l10n.revealAll),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        key: const Key('sealedNextBooster'),
                        onPressed: _nextBooster,
                        child: Text(last ? l10n.seePool : l10n.nextBooster),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  /// The cards set aside (as (pack, slot)): swiped left in the stack, or
  /// moved across in the spread; listed apart, out of the export's deck.
  final Set<(int, int)> _aside = {};

  void _toggleAside(SealedCard c) => setState(() {
    final key = (c.pack, c.slot);
    _aside.contains(key) ? _aside.remove(key) : _aside.add(key);
  });

  CardSort _sort = CardSort.rarity;
  GroupBy _groupBy = GroupBy.none;
  CardFilter _filter = const CardFilter();

  /// The cards as a grid, or as stacks: one per value of [_stackBy], the
  /// cards inside in the sort's order, the groups folded on demand.
  bool _stacks = false;
  GroupBy _stackBy = GroupBy.rarity;
  final Set<String> _collapsed = {};

  Future<void> _showSizeOptions() => showDialog<void>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return AlertDialog(
        title: Text(l10n.sizeOptions),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GalleryColumnsControl(settingKey: 'sealed'),
            SizedBox(height: 8),
            GallerySizeControls(settingKey: 'sealed'),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.close))],
      );
    },
  );

  /// A tile of the deal: face down until its (pack, slot) is turned; a
  /// right-click (a long press) moves it to the sideboard, or back.
  Widget _tile(SealedCard c) => CardTile(
    card: c.card,
    revealed: _revealed.contains((c.pack, c.slot)),
    onTap: () => setState(() => _revealed.add((c.pack, c.slot))),
    onMenu: _revealed.contains((c.pack, c.slot)) ? (_) => _toggleAside(c) : null,
  );

  /// [group] as stacks: one column per value of [_stackBy], the cards in
  /// the sort's order, cut into stacks of a few cards, as the editor lays
  /// them; the cards as wide as the grid's, the step set by the spacing.
  Widget _stacksOf(
    List<({SealedCard sealed, CardWithInfo item})> group,
    String language,
    String Function(CardData) nameOf,
    AppLocalizations l10n,
    ThemeData theme,
    Pool pool,
  ) {
    final columns = <String, List<({SealedCard sealed, CardWithInfo item})>>{};
    for (final e in group) {
      for (final label in _stackBy.labelsOf(e.item, language)) {
        (columns[label] ??= []).add(e);
      }
    }
    final ordered = [for (final MapEntry(:key, :value) in columns.entries) (key, value)]
      ..sort(
        (a, b) => compareGroups(
          _stackBy,
          pool,
          language,
          a: (a.$1, [for (final e in a.$2) e.item]),
          b: (b.$1, [for (final e in b.$2) e.item]),
        ),
      );
    final width = ref.watch(galleryCardWidthProvider('sealed'));
    final height = width / gameCardAspect(widget.game ?? Game.ygo);
    final step =
        (width * PoolStacksSliver.step / PoolStacksSliver.cardWidth + ref.watch(gallerySpacingProvider('sealed')))
            .clamp(6.0, height);
    const perStack = PoolStacksSliver.maxPerStack;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.start,
        children: [
          for (final (label, cards) in ordered)
            Card(
              key: ValueKey('sealedStack-$label'),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                      child: Text(
                        '${groupHeader(l10n, _stackBy, label, game: widget.game)} · ${cards.length}',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var start = 0; start < cards.length; start += perStack)
                          SizedBox(
                            width: width,
                            height: height + step * ((cards.length - start).clamp(1, perStack) - 1),
                            child: Stack(
                              children: [
                                for (final (i, e) in cards.skip(start).take(perStack).indexed)
                                  Positioned(top: i * step, width: width, height: height, child: _tile(e.sealed)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The cards in the order the grid shows them: the order they turn in.
  List<SealedCard> _sequence = const [];

  void _dealAgain() => setState(() {
    _packs = widget.deal();
    _revealed.clear();
    _aside.clear();
    _deals++;
    _allAtOnce = false;
    _opening = ref.read(openBoostersProvider) && _packs.isNotEmpty ? 0 : null;
    _torn = false;
    _stop();
  });

  @override
  void dispose() {
    _auto?.cancel();
    _advance?.cancel();
    super.dispose();
  }

  void _stop() {
    _auto?.cancel();
    _auto = null;
    _playing = false;
    _pace = SealedPace.slow;
  }

  /// Turns the cards on their own at [_pace], as the grid shows them, from
  /// the first still face down, until none is.
  void _play(List<SealedCard> cards) {
    _auto?.cancel();
    _auto = Timer.periodic(_pace.every, (timer) {
      final next = _sequence.where((c) => !_revealed.contains((c.pack, c.slot))).firstOrNull;
      if (next == null || !mounted) {
        timer.cancel();
        _auto = null;
        if (mounted) setState(() => _playing = false);
        return;
      }
      setState(() => _revealed.add((next.pack, next.slot)));
    });
  }

  void _togglePlay(List<SealedCard> cards) => setState(() {
    if (_playing) {
      _stop();
    } else {
      _playing = true;
      _play(cards);
    }
  });

  /// Faster: the next pace; paused, starts over at slow.
  void _faster(List<SealedCard> cards) => setState(() {
    if (!_playing) {
      _pace = SealedPace.slow;
      _playing = true;
    } else {
      _pace = SealedPace.values[(_pace.index + 1) % SealedPace.values.length];
    }
    _play(cards);
  });

  /// Everything face up at once.
  void _revealAll(List<SealedCard> cards) => setState(() {
    _stop();
    _revealed.addAll([for (final c in cards) (c.pack, c.slot)]);
    _allAtOnce = true;
  });

  /// The cards dealt as a plain list, `n Name` per line, names in the data
  /// language, sorted by name.
  String _cardList(String language) {
    final l10n = AppLocalizations.of(context);
    List<String> lines(bool aside) {
      final counts = <String, int>{};
      for (final (p, pack) in _packs.indexed) {
        for (final (s, card) in pack.indexed) {
          if (_aside.contains((p, s)) != aside) continue;
          final name = shownName(ref, card, language);
          counts[name] = (counts[name] ?? 0) + 1;
        }
      }
      final names = counts.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return [for (final name in names) '${counts[name]} $name'];
    }

    return [
      ...lines(false),
      if (_aside.isNotEmpty) ...['', l10n.sideboard, ...lines(true)],
      '',
    ].join('\n');
  }

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final list = _cardList(dataLanguage(ref, context));
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              key: const Key('sealedCopyList'),
              leading: const Icon(Icons.content_copy),
              title: Text(l10n.copyCardList),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            ListTile(
              key: const Key('sealedSaveList'),
              leading: const Icon(Icons.format_list_numbered),
              title: Text(l10n.exportCardList),
              onTap: () => Navigator.pop(context, 'save'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'copy') {
      await Clipboard.setData(ClipboardData(text: list));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.copyCardListDone)));
    } else {
      final saved = await FilePicker.saveFile(
        dialogTitle: l10n.exportCardList,
        fileName: '${widget.title}.txt'.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), ' '),
        bytes: utf8.encode(list),
      );
      if (saved != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.exportCardListDone)));
      }
    }
  }

  // Every way back asks first, as the red exit does.
  @override
  Widget build(BuildContext context) =>
      ExitGuard(message: AppLocalizations.of(context).exitSealed, child: _screen(context));

  Widget _screen(BuildContext context) {
    if (_opening case final index?) return _openingScreen(context, index);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final swipe = ref.watch(openingModeProvider) == OpeningMode.swipe;
    final language = dataLanguage(ref, context);
    final cards = sealedOrder(_packs, SealedOrder.byBooster);
    final total = cards.length;

    // The cards as the grid shows them: the details known, sorted and
    // filtered as asked; the reveal keeps the chosen order.
    final play = widget.play;
    final infos = play == null
        ? const <String, CardInfo>{}
        : ref.watch(poolCardInfoProvider(play.pool.id)).value?.infos ?? const {};
    String nameOf(CardData card) => shownName(ref, card, language);
    final items =
        [
            for (final c in cards)
              (
                sealed: c,
                item: (
                  card: c.card,
                  info: play?.customizedInfo(c.card.id, localizedYgoInfo(ref, c.card, infos[c.card.id])),
                  tags: play?.tagsOfCard(c.card.id) ?? const <String>{},
                ),
              ),
          ].where((e) => _filter.matches(e.item)).toList()
          ..sort((a, b) => _sort.compare(a.item, b.item, language, nameOf: nameOf));
    // Grouped as asked, the groups in their grouping's order.
    final groups = <String, List<({SealedCard sealed, CardWithInfo item})>>{};
    for (final e in items) {
      for (final label in _groupBy.labelsOf(e.item, language)) {
        (groups[label] ??= []).add(e);
      }
    }
    // Without a pool behind (packs a host sent), an empty one orders them.
    final pool = play?.pool ?? Pool.empty(widget.game ?? Game.ygo, name: '', id: '');
    final ordered = [for (final MapEntry(:key, :value) in groups.entries) (key, value)];
    ordered.sort(
      (a, b) => compareGroups(
        _groupBy,
        pool,
        language,
        a: (a.$1, [for (final e in a.$2) e.item]),
        b: (b.$1, [for (final e in b.$2) e.item]),
      ),
    );
    // The sideboard apart, last, folded like any group.
    const asideLabel = '\u0000aside';
    final aside = [
      for (final (_, group) in ordered)
        for (final e in group)
          if (_aside.contains((e.sealed.pack, e.sealed.slot))) e,
    ];
    for (var i = 0; i < ordered.length; i++) {
      ordered[i] = (
        ordered[i].$1,
        [
          for (final e in ordered[i].$2)
            if (!_aside.contains((e.sealed.pack, e.sealed.slot))) e,
        ],
      );
    }
    ordered.removeWhere((g) => g.$2.isEmpty);
    if (aside.isNotEmpty) ordered.add((asideLabel, aside));
    _sequence = [
      for (final (_, group) in ordered)
        for (final e in group) e.sealed,
    ];
    final done = _revealed.length == total;

    return Scaffold(
      appBar: AppBar(
        // No way back by the corner: the red exit asks first.
        automaticallyImplyLeading: false,
        title: Text(widget.title),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${widget.subtitle} · ${l10n.cardsCount(total)}'),
          ),
        ),
        actions: [
          // The reveal, as a player: play or pause, faster, all at once.
          if (!_allAtOnce && !done) ...[
            IconButton(
              key: const Key('sealedPlay'),
              tooltip: _playing ? l10n.revealPause : l10n.revealPlay,
              icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
              onPressed: () => _togglePlay(cards),
            ),
            IconButton(
              key: const Key('sealedFaster'),
              tooltip: '${l10n.revealFaster} · ${_pace.label(l10n)}',
              icon: Badge(
                isLabelVisible: _playing,
                label: Text('${_pace.index + 1}'),
                child: const Icon(Icons.fast_forward),
              ),
              onPressed: () => _faster(cards),
            ),
            IconButton(
              key: const Key('sealedAll'),
              tooltip: l10n.revealAll,
              icon: const Icon(Icons.skip_next),
              onPressed: () => _revealAll(cards),
            ),
          ],
          // As a grid or as stacks.
          SegmentedButton<bool>(
            key: const Key('sealedView'),
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.grid_view, size: 18), tooltip: l10n.viewGallery),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.view_column_outlined, size: 18),
                tooltip: l10n.viewStacks,
              ),
            ],
            selected: {_stacks},
            onSelectionChanged: (selection) => setState(() => _stacks = selection.single),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: const Key('sealedExport'),
            tooltip: l10n.exportCardList,
            icon: const Icon(Icons.ios_share),
            onPressed: _export,
          ),
          if (widget.canRedeal)
            IconButton(tooltip: l10n.dealAgain, icon: const Icon(Icons.refresh), onPressed: _dealAgain),
          if (widget.overview.isNotEmpty)
            IconButton(
              key: const Key('sealedOverviewButton'),
              tooltip: l10n.poolsOverview,
              icon: const Icon(Icons.public),
              onPressed: () => showPoolsOverview(context, widget.overview, play: widget.play),
            ),
          ExitButton(message: l10n.exitSealed),
        ],
      ),
      body: swipe && !_allAtOnce
          ? PackStack(
              key: ValueKey(_deals),
              cards: [for (final c in cards) c.card],
              autoAdvance: _playing ? _pace.every : null,
              asideHint: true,
              onFlyOut: (i, {required left}) => setState(() {
                _revealed.add((cards[i].pack, cards[i].slot));
                if (left) _aside.add((cards[i].pack, cards[i].slot));
              }),
              onDone: () => setState(() {
                _stop();
                _allAtOnce = true;
              }),
            )
          : Column(
              children: [
                // Sorted and filtered as asked, once the cards show.
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // Stacks: what each stack holds, then the order inside.
                      if (_stacks) ...[
                        Text('${l10n.stackBy} ', style: theme.textTheme.bodyMedium),
                        DropdownButton<GroupBy>(
                          key: const Key('sealedStackBy'),
                          value: _stackBy,
                          items: [
                            for (final group in GroupBy.forGame(widget.game ?? Game.ygo))
                              if (!group.byTags && group != GroupBy.none)
                                DropdownMenuItem(
                                  value: group,
                                  child: Text(groupLabel(l10n, group, game: widget.game)),
                                ),
                          ],
                          onChanged: (group) => setState(() => _stackBy = group!),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Text('${l10n.sortBy} ', style: theme.textTheme.bodyMedium),
                      DropdownButton<CardSort>(
                        key: const Key('sealedSort'),
                        value: _sort,
                        items: [
                          for (final sort in CardSort.forGame(widget.game ?? Game.ygo))
                            DropdownMenuItem(
                              value: sort,
                              child: Text(sortLabel(l10n, sort, game: widget.game ?? Game.ygo)),
                            ),
                        ],
                        onChanged: (sort) => setState(() => _sort = sort!),
                      ),
                      IconButton(
                        key: const Key('sealedSize'),
                        tooltip: l10n.sizeOptions,
                        icon: const Icon(Icons.photo_size_select_small),
                        visualDensity: VisualDensity.compact,
                        onPressed: _showSizeOptions,
                      ),
                      Text('${l10n.groupBy} ', style: theme.textTheme.bodyMedium),
                      DropdownButton<GroupBy>(
                        key: const Key('sealedGroup'),
                        value: _groupBy,
                        items: [
                          // The card's own facets: the pool's tags and
                          // qualities mean nothing to a deal.
                          for (final group in GroupBy.forGame(widget.game ?? Game.ygo))
                            if (!group.byTags)
                              DropdownMenuItem(
                                value: group,
                                child: Text(groupLabel(l10n, group, game: widget.game)),
                              ),
                        ],
                        onChanged: (group) => setState(() => _groupBy = group!),
                      ),
                      const SizedBox(width: 12),
                      if (widget.game case final game?)
                        OutlinedButton.icon(
                          key: const Key('sealedFilters'),
                          icon: Badge(
                            isLabelVisible: !_filter.isEmpty,
                            label: Text('${_filter.activeCount}'),
                            child: const Icon(Icons.filter_list),
                          ),
                          label: Text(l10n.filters),
                          onPressed: () => showFilterSheet(
                            context,
                            game: game,
                            items: [for (final e in items) e.item],
                            filter: _filter,
                            onChanged: (filter) => setState(() => _filter = filter),
                            poolFacets: false,
                          ),
                        ),
                      Text(l10n.cardsCount(items.length), style: theme.textTheme.labelMedium),
                    ],
                  ),
                ),
                Expanded(
                  child: CustomScrollView(
                    key: ValueKey(_deals),
                    slivers: [
                      for (final (label, group) in ordered) ...[
                        if (_groupBy != GroupBy.none || label == asideLabel)
                          SliverToBoxAdapter(
                            // Folded on a tap.
                            child: InkWell(
                              key: ValueKey('sealedGroup-$label'),
                              onTap: () => setState(
                                () => _collapsed.contains(label) ? _collapsed.remove(label) : _collapsed.add(label),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                                child: Row(
                                  children: [
                                    Icon(
                                      _collapsed.contains(label) ? Icons.chevron_right : Icons.expand_more,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        '${label == asideLabel ? l10n.sideboard : groupHeader(l10n, _groupBy, label, game: widget.game)} · ${group.length}',
                                        style: theme.textTheme.titleSmall,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        if ((_groupBy != GroupBy.none || label == asideLabel) && _collapsed.contains(label))
                          const SliverToBoxAdapter(child: SizedBox.shrink())
                        else if (_stacks)
                          SliverToBoxAdapter(child: _stacksOf(group, language, nameOf, l10n, theme, pool))
                        else
                          SliverPadding(
                            padding: const EdgeInsets.all(12),
                            sliver: SliverGrid.builder(
                              gridDelegate: GalleryGridDelegate(
                                columns: ref.watch(galleryColumnsProvider('sealed')),
                                cardWidth: ref.watch(galleryCardWidthProvider('sealed')),
                                spacing: ref.watch(gallerySpacingProvider('sealed')),
                                aspect: gameCardAspect(widget.game ?? Game.ygo),
                              ),
                              itemCount: group.length,
                              itemBuilder: (context, i) => _tile(group[i].sealed),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
