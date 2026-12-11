import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/card_languages.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/images/card_image_cache.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../../shared/widgets/size_sliders.dart';
import '../../card_info/data/card_info_repository.dart';
import '../../card_info/domain/card_filter.dart';
import '../../card_info/domain/card_info.dart';
import '../../card_render/generated_card.dart';
import '../../card_text/presentation/card_details_sheet.dart';
import '../../catalog/domain/models.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/presentation/pool_view.dart';
import '../domain/card_query.dart';
import 'advanced_search_dialog.dart';

/// A pile of the pool: cards as indexes into the picks; the [slot] it
/// stands for when it is one of the default piles (`mv:3`, `level:5-6`,
/// `kind:spell`, `extra:fusion`), by which a card picked finds it, and
/// the [label] read above it.
class DraftPile {
  DraftPile({this.slot, this.label});

  final String? slot;
  final String? label;
  final cards = <int>[];

  /// The mana value a Magic column stands for.
  num? get manaValue => slot != null && slot!.startsWith('mv:')
      ? num.tryParse(slot!.substring(3))
      : null;
}

/// The extra deck's kinds, each a pile of its own once one is picked,
/// in this order.
const ygoExtraKinds = ['fusion', 'synchro', 'xyz', 'link'];

/// How a drafter sorted their pool: the rows of piles and the trash,
/// kept by the screen that owns the draft so the zone shows the same
/// piles from the first pick to the draft complete.
class DraftPoolLayout {
  final rows = <List<DraftPile>>[];
  final trash = DraftPile();

  /// Each row's share of the zone's height, resized by the divider
  /// between two rows.
  final weights = <double>[];

  /// The row made for the extra deck once a card of it is picked.
  int? extraRow;

  /// Where the next card picked goes, when it was dropped somewhere
  /// rather than picked by a click: that pile, or a new one in a row.
  DraftPile? pending;

  /// How many of the picks are placed in a pile already.
  int placed = 0;

  Iterable<DraftPile> get piles => [for (final row in rows) ...row, trash];

  /// Starts over: the default piles of [game] in one row (one per mana
  /// value from 0 to 9 for Magic, one per kind for Yu-Gi-Oh!, one plain
  /// pile otherwise), the trash empty, nothing placed.
  void reset(Game? game) {
    rows
      ..clear()
      ..add(switch (game) {
        Game.mtg => [for (var mv = 0; mv < 10; mv++) DraftPile(slot: 'mv:$mv')],
        Game.ygo => [
          DraftPile(slot: 'level:1-4', label: 'Lv 1-4'),
          DraftPile(slot: 'level:5-6', label: 'Lv 5-6'),
          DraftPile(slot: 'level:7+', label: 'Lv 7+'),
          DraftPile(slot: 'kind:spell', label: YgoKind.spell.label),
          DraftPile(slot: 'kind:trap', label: YgoKind.trap.label),
        ],
        _ => [DraftPile()],
      });
    weights
      ..clear()
      ..add(1);
    extraRow = null;
    pending = null;
    trash.cards.clear();
    placed = 0;
  }

  /// The pile of [slot], wherever it is; null when none.
  DraftPile? pileOf(String slot) =>
      piles.where((p) => p.slot == slot).firstOrNull;

  /// A row's share; rows added since take one share each.
  double weightOf(int row) {
    while (weights.length <= row) {
      weights.add(1);
    }
    return weights[row];
  }

  /// The divider under [row] dragged by [fraction] of the zone's height:
  /// that row grows, the next shrinks, neither below a fifth of a share.
  void resize(int row, double fraction) {
    if (row + 1 >= rows.length) return;
    final total = [for (var r = 0; r < rows.length; r++) weightOf(r)]
        .fold(0.0, (a, b) => a + b);
    final d = fraction * total;
    final a = weightOf(row), b = weightOf(row + 1);
    final moved = d.clamp(0.2 - a, b - 0.2);
    weights[row] = a + moved;
    weights[row + 1] = b - moved;
  }
}

/// The drafter's pool, in a zone along the bottom of the draft as the
/// tierlist keeps its unsorted cards: resized by its top edge, folded to
/// its header by a button; or, once the draft is over, filling the
/// screen ([fill]). Inside, the cards picked sit in piles the drafter
/// sorts by dragging (a new pile by dropping a card in the void), in as
/// many rows as asked, a whole pile moved to another row by a long hold;
/// a trash pile on the right takes what is set aside. A search lights the
/// cards it matches: words of the name or text, comparisons such as
/// `mv>4` or `power=5`, typed or built in the advanced search. Magic
/// cards go by default each to the pile of its mana value, Yu-Gi-Oh!
/// cards to the pile of their kind. The piles live in [layout] when
/// given, to outlast the zone.
class DraftPoolPanel extends ConsumerStatefulWidget {
  const DraftPoolPanel({
    super.key,
    required this.cards,
    this.play,
    this.layout,
    this.fill = false,
    this.onDrop,
  });

  /// The cards picked so far, in the order picked.
  final List<CardData> cards;

  /// The pool drafted from, for the cards' details.
  final PlayPool? play;

  /// The piles as sorted so far, the owner's; the zone keeps its own
  /// without.
  final DraftPoolLayout? layout;

  /// Whether the zone fills the room given, open and unfolding (the
  /// draft over); else it hangs folded at the bottom, pulled open.
  final bool fill;

  /// Called with a card of the pack dropped into the zone: the pick is
  /// made, and the card lands where it was dropped. None, no dropping.
  final void Function(CardData card)? onDrop;

  /// The resizer and the header: what shows folded.
  static const handleHeight = 12.0 + 40.0;

  /// The lowest and highest the zone opens.
  static const minHeight = 120.0;
  static const maxHeight = 600.0;

  /// How long a pile is held before it lifts off to another row.
  static const holdToMove = Duration(milliseconds: 900);

  @override
  ConsumerState<DraftPoolPanel> createState() => _DraftPoolPanelState();
}

class _DraftPoolPanelState extends ConsumerState<DraftPoolPanel> {
  /// How tall the zone is pulled, the header apart.
  double _height = 220;
  late bool _collapsed = !widget.fill;
  bool _trashOpen = false;

  late final DraftPoolLayout _layout = widget.layout ?? DraftPoolLayout();
  List<List<DraftPile>> get _rows => _layout.rows;
  DraftPile get _trash => _layout.trash;

  final _search = TextEditingController();
  final _scrolls = <ScrollController>[];
  String get _query => _search.text;

  @override
  void initState() {
    super.initState();
    if (_layout.rows.isEmpty) _layout.reset(widget.play?.pool.game);
  }

  @override
  void dispose() {
    _search.dispose();
    for (final s in _scrolls) {
      s.dispose();
    }
    super.dispose();
  }

  ScrollController _scrollOf(int row) {
    while (_scrolls.length <= row) {
      _scrolls.add(ScrollController());
    }
    return _scrolls[row];
  }

  Future<void> _advancedSearch() async {
    final query = await showAdvancedSearch(
      context,
      initial: _query,
      game: widget.play?.pool.game,
    );
    if (query == null || !mounted) return;
    setState(() => _search.text = query);
  }

  /// The mouse wheel scrolls a row sideways (a wheel only moves a
  /// vertical list by itself).
  void _wheel(ScrollController scroll, PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !scroll.hasClients) return;
    final delta = event.scrollDelta.dy != 0
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    if (delta == 0) return;
    final position = scroll.position;
    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target != position.pixels) scroll.jumpTo(target);
  }

  Game? get _game => widget.play?.pool.game;
  bool get _byDetails => _game == Game.mtg || _game == Game.ygo;

  /// Places the cards picked since the last build; the cards sorted by
  /// their details wait for them when [ready] is false.
  void _placeNew(CardInfo? Function(CardData) infoOf, {required bool ready}) {
    if (_byDetails && !ready) return;
    while (_layout.placed < widget.cards.length) {
      final card = widget.cards[_layout.placed];
      _pileFor(infoOf(card)).cards.add(_layout.placed++);
    }
  }

  /// The default pile of a card by its details, where it was dropped
  /// apart: its mana value's (made in its place among the columns if
  /// missing); its level's, its spell or trap kind's, or its extra deck
  /// kind's (made in a row of its own at the first); else the first pile.
  DraftPile _pileFor(CardInfo? info) {
    if (_layout.pending case final pile?) {
      _layout.pending = null;
      return pile;
    }
    final row = _rows.first;
    DraftPile first() {
      if (row.isEmpty) row.add(DraftPile());
      return row.first;
    }

    switch (_game) {
      case Game.mtg:
        final raw = CardQuery.numberOf(info, 'manaValue');
        if (raw == null) return first();
        final mv = raw == raw.roundToDouble() ? raw.toInt() : raw;
        if (_layout.pileOf('mv:$mv') case final pile?) return pile;
        final pile = DraftPile(slot: 'mv:$mv');
        final at = row.indexWhere(
          (p) => p.manaValue == null || p.manaValue! > mv,
        );
        row.insert(at < 0 ? row.length : at, pile);
        return pile;
      case Game.ygo:
        if (info is! YgoCardInfo) return first();
        switch (info.kind) {
          case YgoKind.spell:
          case YgoKind.trap:
            return _layout.pileOf('kind:${info.kind.name}') ?? first();
          case YgoKind.monster:
          case YgoKind.skill:
            final extra = ygoExtraKinds
                .where((k) => info.frameType.toLowerCase().contains(k))
                .firstOrNull;
            if (extra != null) return _extraPile(extra);
            final level = info.linkRating ?? info.level ?? 1;
            final slot = level <= 4
                ? 'level:1-4'
                : level <= 6
                ? 'level:5-6'
                : 'level:7+';
            return _layout.pileOf(slot) ?? first();
        }
      default:
        return first();
    }
  }

  /// The extra deck pile of [kind], made at the first card of it: in a
  /// row of its own, in the kinds' order.
  DraftPile _extraPile(String kind) {
    if (_layout.pileOf('extra:$kind') case final pile?) return pile;
    var at = _layout.extraRow;
    if (at == null || at >= _rows.length) {
      _rows.add([]);
      at = _layout.extraRow = _rows.length - 1;
    }
    final row = _rows[at];
    final pile = DraftPile(
      slot: 'extra:$kind',
      label: kind[0].toUpperCase() + kind.substring(1),
    );
    final after = ygoExtraKinds.indexOf(kind);
    final index = row.indexWhere((p) {
      final k = p.slot?.startsWith('extra:') == true
          ? p.slot!.substring(6)
          : null;
      return k != null && ygoExtraKinds.indexOf(k) > after;
    });
    row.insert(index < 0 ? row.length : index, pile);
    return pile;
  }

  void _move(int index, DraftPile pile) => setState(() {
    for (final p in _layout.piles) {
      p.cards.remove(index);
    }
    pile.cards.add(index);
  });

  /// A card dropped in a row's void: a pile of its own at the row's end.
  void _moveToNew(int index, int row) {
    final pile = DraftPile();
    _rows[row].add(pile);
    _move(index, pile);
  }

  /// A whole pile held and dropped on another row: moved there, to its end.
  void _movePile(DraftPile pile, int row) => setState(() {
    for (final r in _rows) {
      r.remove(pile);
    }
    _rows[row].add(pile);
  });

  /// A whole pile held and dropped on another: set right before it.
  void _movePileBefore(DraftPile pile, DraftPile target) => setState(() {
    if (pile == target) return;
    for (final r in _rows) {
      r.remove(pile);
    }
    for (final r in _rows) {
      final at = r.indexOf(target);
      if (at >= 0) {
        r.insert(at, pile);
        return;
      }
    }
    _rows.first.add(pile);
  });

  /// A card of the pack dropped on [pile] (or on a row, for a pile of
  /// its own there): picked, and placed there rather than by default.
  void _dropPick(CardData card, {DraftPile? pile, int? row}) {
    final onDrop = widget.onDrop;
    if (onDrop == null) return;
    setState(() {
      if (pile == null && row != null) {
        final made = DraftPile();
        _rows[row].add(made);
        _layout.pending = made;
      } else {
        _layout.pending = pile;
      }
    });
    onDrop(card);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = dataLanguage(ref, context);
    final play = widget.play;
    final infoState = play == null
        ? null
        : ref.watch(poolCardInfoProvider(play.pool.id));
    final infos = infoState?.value?.infos ?? const <String, CardInfo>{};
    CardInfo? infoOf(CardData card) => play?.customizedInfo(
      card.id,
      localizedYgoInfo(ref, card, infos[card.id]),
    );
    _placeNew(infoOf, ready: infoState == null || infoState.hasValue);
    final query = CardQuery.parse(_query);
    bool lit(CardData card) {
      if (query.isEmpty) return true;
      final item = (card: card, info: infoOf(card), tags: const <String>{});
      return query.matches(
        item,
        name: shownName(ref, card, language),
        text: cardSearchText(item.info),
      );
    }

    final aspect = play == null ? 63 / 88 : gameCardAspect(play.pool.game);

    if (widget.fill) {
      return LayoutBuilder(
        builder: (context, constraints) => _zone(
          context,
          l10n,
          theme,
          aspect: aspect,
          lit: lit,
          query: query,
          height: constraints.maxHeight,
        ),
      );
    }
    return Material(
      key: const Key('draftPoolPanel'),
      elevation: 12,
      color: theme.colorScheme.surfaceContainerHighest,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The resizer: drag the top edge to change the zone's height.
          MouseRegion(
            cursor: SystemMouseCursors.resizeUpDown,
            child: GestureDetector(
              key: const Key('draftPoolHandle'),
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (d) => setState(() {
                _collapsed = false;
                _height = (_height - d.delta.dy).clamp(
                  DraftPoolPanel.minHeight,
                  DraftPoolPanel.maxHeight,
                );
              }),
              child: SizedBox(
                height: 12,
                child: Center(
                  child: Container(
                    width: 48,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      '${l10n.yourPool}: ${widget.cards.length - _trash.cards.length}',
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('draftPoolToggle'),
                  tooltip: _collapsed ? l10n.expand : l10n.collapse,
                  icon: Icon(
                    _collapsed ? Icons.expand_less : Icons.expand_more,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _collapsed = !_collapsed),
                ),
              ],
            ),
          ),
          if (!_collapsed)
            _zone(
              context,
              l10n,
              theme,
              aspect: aspect,
              lit: lit,
              query: query,
              height: _height,
            ),
        ],
      ),
    );
  }

  /// The zone open: the search, the rows of piles, the trash on the right.
  Widget _zone(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme, {
    required double aspect,
    required bool Function(CardData) lit,
    required CardQuery query,
    required double height,
  }) {
    // The rows share the height by their weights, a divider between two
    // dragged to change them; the cards sized by the slider when the
    // zone fills the screen, else by the smallest row: a pile shows a
    // card and a half.
    const dividers = 8.0;
    final roomForRows = height - 56 - dividers * (_rows.length - 1);
    final total = [for (var r = 0; r < _rows.length; r++) _layout.weightOf(r)]
        .fold(0.0, (a, b) => a + b);
    final rowHeights = [
      for (var r = 0; r < _rows.length; r++)
        roomForRows * _layout.weightOf(r) / total,
    ];
    final cardWidth = widget.fill
        ? ref.watch(galleryCardWidthProvider('draftPool')).clamp(60.0, 200.0)
        : ((rowHeights.reduce((a, b) => a < b ? a : b) - 44) / 1.5 * aspect)
              .clamp(60.0, 200.0);
    final step = cardWidth * 0.3;
    return SizedBox(
      height: height,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('draftPoolSearch'),
                    controller: _search,
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(Icons.search, size: 18),
                      hintText: l10n.draftPoolSearchHint,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  key: const Key('draftPoolAdvanced'),
                  icon: const Icon(Icons.tune),
                  tooltip: l10n.advancedSearch,
                  onPressed: _advancedSearch,
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  key: const Key('draftPoolNewRow'),
                  icon: const Icon(Icons.playlist_add),
                  tooltip: '${l10n.newRow} · ${l10n.holdToMovePile}',
                  onPressed: () => setState(() => _rows.add([])),
                ),
                if (widget.fill)
                  CardSizeSlider(
                    sliderKey: const Key('draftPoolSize'),
                    width: 170,
                    min: 60,
                    max: 200,
                    value: cardWidth,
                    onChanged: ref
                        .read(galleryCardWidthProvider('draftPool').notifier)
                        .set,
                  ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      for (final (r, row) in _rows.indexed) ...[
                        if (r > 0)
                          // The divider: dragged to give a row more or less.
                          MouseRegion(
                            cursor: SystemMouseCursors.resizeUpDown,
                            child: GestureDetector(
                              key: ValueKey('draftRowDivider-$r'),
                              behavior: HitTestBehavior.opaque,
                              onVerticalDragUpdate: (d) => setState(
                                () => _layout.resize(
                                  r - 1,
                                  d.delta.dy / roomForRows,
                                ),
                              ),
                              child: SizedBox(
                                height: dividers,
                                child: Center(
                                  child: Container(
                                    width: 48,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.outlineVariant,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        SizedBox(
                          height: rowHeights[r],
                          child: _rowZone(
                            context,
                            l10n,
                            theme,
                            r,
                            row,
                            aspect: aspect,
                            lit: lit,
                            query: query,
                            cardWidth: cardWidth,
                            step: step,
                            pileHeight: rowHeights[r] - 18 - 28,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                _trashZone(
                  context,
                  l10n,
                  theme,
                  aspect: aspect,
                  lit: lit,
                  query: query,
                  cardWidth: cardWidth,
                  step: step,
                  pileHeight: height - 56 - 48 - 14 - 28,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One row: its piles scrolled sideways, the void around them taking a
  /// card into a pile of its own, a whole pile held onto it joining it.
  Widget _rowZone(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    int r,
    List<DraftPile> row, {
    required double aspect,
    required bool Function(CardData) lit,
    required CardQuery query,
    required double cardWidth,
    required double step,
    required double pileHeight,
  }) {
    final scroll = _scrollOf(r);
    var number = 0;
    for (var i = 0; i < r; i++) {
      number += _rows[i].length;
    }
    return DragTarget<CardData>(
      onWillAcceptWithDetails: (_) => widget.onDrop != null,
      onAcceptWithDetails: (d) => _dropPick(d.data, row: r),
      builder: (context, dropped, _) => DragTarget<DraftPile>(
        onWillAcceptWithDetails: (d) => !row.contains(d.data),
        onAcceptWithDetails: (d) => _movePile(d.data, r),
        builder: (context, piles, _) => DragTarget<int>(
          key: ValueKey('draftPoolVoid-$r'),
          onAcceptWithDetails: (d) => _moveToNew(d.data, r),
          builder: (context, candidates, _) => Container(
            decoration: BoxDecoration(
              color: piles.isNotEmpty || dropped.isNotEmpty
                  ? theme.colorScheme.secondaryContainer.withValues(alpha: 0.4)
                  : null,
              border: r > 0
                  ? Border(
                      top: BorderSide(color: theme.colorScheme.outlineVariant),
                    )
                  : null,
            ),
            child: Listener(
              onPointerSignal: (e) => _wheel(scroll, e),
              child: Scrollbar(
                controller: scroll,
                thumbVisibility: true,
                child: ListView(
                  controller: scroll,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 14),
                  children: [
                    for (final (p, pile) in row.indexed)
                      _pileZone(
                        context,
                        l10n,
                        theme,
                        pile,
                        key: ValueKey('draftPile-${number + p}'),
                        aspect: aspect,
                        lit: lit,
                        query: query,
                        cardWidth: cardWidth,
                        step: step,
                        pileHeight: pileHeight,
                      ),
                    if (row.isEmpty)
                      SizedBox(
                        width: cardWidth + 16,
                        child: Center(
                          child: Text(
                            l10n.emptyPile,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A pile: its kind and count above, its cards fanned below in as many
  /// columns as [pileHeight] needs, nothing to scroll; a drop target for
  /// cards, and lifted whole by a long hold to another row.
  Widget _pileZone(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    DraftPile pile, {
    required Key key,
    required double aspect,
    required bool Function(CardData) lit,
    required CardQuery query,
    required double cardWidth,
    required double step,
    required double pileHeight,
    bool movable = true,
  }) {
    // How many cards a column fans before the next starts beside it.
    final cardHeight = cardWidth / aspect;
    final perColumn = (((pileHeight - cardHeight) / step).floor() + 1).clamp(
      1,
      1 << 16,
    );
    final columns = pile.cards.isEmpty
        ? 1
        : (pile.cards.length / perColumn).ceil();
    const gap = 6.0;
    final fanWidth = columns * cardWidth + (columns - 1) * gap;
    final fanHeight =
        cardHeight + step * ((pile.cards.length.clamp(1, perColumn)) - 1);
    final header = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (movable)
          Icon(
            Icons.drag_indicator,
            size: 14,
            color: theme.colorScheme.outline,
          ),
        if (pile.label case final label?)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ),
        Text('${pile.cards.length}', style: theme.textTheme.labelSmall),
      ],
    );
    // Dropped on: a card of the pool joins it, a card of the pack is
    // picked into it, a pile held is set right before it.
    return DragTarget<CardData>(
      onWillAcceptWithDetails: (_) => widget.onDrop != null,
      onAcceptWithDetails: (d) => _dropPick(d.data, pile: pile),
      builder: (context, dropped, _) => DragTarget<DraftPile>(
        onWillAcceptWithDetails: (d) => movable && d.data != pile,
        onAcceptWithDetails: (d) => _movePileBefore(d.data, pile),
        builder: (context, piles, _) => DragTarget<int>(
          onAcceptWithDetails: (d) => _move(d.data, pile),
          builder: (context, candidates, _) => Container(
            key: key,
            width: fanWidth + 16,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: candidates.isNotEmpty || dropped.isNotEmpty
                  ? theme.colorScheme.secondaryContainer
                  : theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(8),
              border: piles.isNotEmpty
                  ? Border(
                      left: BorderSide(
                        color: theme.colorScheme.primary,
                        width: 4,
                      ),
                    )
                  : null,
            ),
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
            child: Column(
              children: [
                // No tooltip here: its own long press would win over the hold.
                movable
                    ? LongPressDraggable<DraftPile>(
                        data: pile,
                        delay: DraftPoolPanel.holdToMove,
                        feedback: Material(
                          color: Colors.transparent,
                          child: Container(
                            width: cardWidth + 16,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              l10n.pileOf(pile.cards.length),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        child: SizedBox(
                          width: fanWidth,
                          height: 18,
                          child: header,
                        ),
                      )
                    : SizedBox(width: fanWidth, height: 18, child: header),
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: fanWidth,
                      height: fanHeight,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          if (pile.cards.isEmpty)
                            Center(
                              child: Text(
                                l10n.emptyPile,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall,
                              ),
                            ),
                          for (final (i, index) in pile.cards.indexed)
                            Positioned(
                              left: (i / perColumn).floor() * (cardWidth + gap),
                              top: (i % perColumn) * step,
                              width: cardWidth,
                              height:
                                  cardWidth /
                                  cardAspectRatio(widget.cards[index]),
                              child: _PoolCard(
                                index: index,
                                card: widget.cards[index],
                                width: cardWidth,
                                lit: lit(widget.cards[index]),
                                dimmed: !query.isEmpty,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The trash on the right: folded to its icon and count, opened to its
  /// pile; a drop target for cards set aside.
  Widget _trashZone(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme, {
    required double aspect,
    required bool Function(CardData) lit,
    required CardQuery query,
    required double cardWidth,
    required double step,
    required double pileHeight,
  }) {
    final toggle = IconButton(
      key: const Key('draftTrashToggle'),
      tooltip: l10n.trashPile,
      icon: Badge(
        isLabelVisible: _trash.cards.isNotEmpty,
        label: Text('${_trash.cards.length}'),
        child: Icon(_trashOpen ? Icons.delete : Icons.delete_outline),
      ),
      onPressed: () => setState(() => _trashOpen = !_trashOpen),
    );
    if (!_trashOpen) {
      return DragTarget<CardData>(
        onWillAcceptWithDetails: (_) => widget.onDrop != null,
        onAcceptWithDetails: (d) => _dropPick(d.data, pile: _trash),
        builder: (context, dropped, _) => DragTarget<int>(
          key: const Key('draftTrash'),
          onAcceptWithDetails: (d) => _move(d.data, _trash),
          builder: (context, candidates, _) => Container(
            width: 48,
            color: candidates.isNotEmpty || dropped.isNotEmpty
                ? theme.colorScheme.errorContainer
                : null,
            child: Column(children: [toggle]),
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 14),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        children: [
          toggle,
          Expanded(
            child: _pileZone(
              context,
              l10n,
              theme,
              _trash,
              key: const Key('draftTrash'),
              aspect: aspect,
              lit: lit,
              query: query,
              cardWidth: cardWidth,
              step: step,
              pileHeight: pileHeight,
              movable: false,
            ),
          ),
        ],
      ),
    );
  }
}

/// A picked card in its pile: dragged to another pile by its index; lit
/// when the search matches it, dimmed when a search is on and it does not.
class _PoolCard extends ConsumerWidget {
  const _PoolCard({
    required this.index,
    required this.card,
    required this.width,
    required this.lit,
    required this.dimmed,
  });

  final int index;
  final CardData card;
  final double width;
  final bool lit;
  final bool dimmed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tile = DecoratedBox(
      key: ValueKey('draftPoolCard-$index'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: lit && dimmed
            ? Border.all(color: Colors.amber, width: 3)
            : null,
      ),
      child: Opacity(
        opacity: dimmed && !lit ? 0.3 : 1,
        child: CardTile(card: card),
      ),
    );
    final hover = ref.read(hoverPreviewSuppressedProvider.notifier);
    return Draggable<int>(
      data: index,
      onDragStarted: () => hover.set(true),
      onDragEnd: (_) => hover.set(false),
      feedback: IgnorePointer(
        child: SizedBox(
          width: width,
          child: Material(
            color: Colors.transparent,
            child: CardTile(card: card),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: tile),
      child: tile,
    );
  }
}
