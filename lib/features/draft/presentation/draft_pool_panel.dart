import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/card_languages.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/images/card_image_cache.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../card_info/data/card_info_repository.dart';
import '../../card_info/domain/card_filter.dart';
import '../../card_info/domain/card_info.dart';
import '../../card_render/generated_card.dart';
import '../../card_text/presentation/card_details_sheet.dart';
import '../../catalog/domain/models.dart';
import '../../pools/domain/play_pool.dart';
import '../domain/card_query.dart';
import 'advanced_search_dialog.dart';

/// The drafter's pool, in a zone along the bottom of the draft as the
/// tierlist keeps its unsorted cards: resized by its top edge, folded to
/// its header by a button; or, once the draft is over, filling the
/// screen ([fill]). Inside, the cards picked sit in piles the drafter
/// sorts by dragging (a new pile by dropping a card in the void), in as
/// many rows as asked, a whole pile moved to another row by a long hold;
/// a trash pile on the right takes what is set aside. A search lights the
/// cards it matches: words of the name or text, comparisons such as
/// `mv>4` or `power=5`, typed or built in the advanced search. Magic
/// cards go by default each to the pile of its mana value.
class DraftPoolPanel extends ConsumerStatefulWidget {
  const DraftPoolPanel({super.key, required this.cards, this.play, this.fill = false});

  /// The cards picked so far, in the order picked.
  final List<CardData> cards;

  /// The pool drafted from, for the cards' details.
  final PlayPool? play;

  /// Whether the zone fills the room given, open and unfolding (the
  /// draft over); else it hangs folded at the bottom, pulled open.
  final bool fill;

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

/// A pile: cards as indexes into the picks, and the mana value it stands
/// for when it is one of the default Magic columns.
class _Pile {
  _Pile([this.manaValue]);

  final num? manaValue;
  final cards = <int>[];
}

class _DraftPoolPanelState extends ConsumerState<DraftPoolPanel> {
  /// How tall the zone is pulled, the header apart.
  double _height = 220;
  late bool _collapsed = !widget.fill;

  /// The rows of piles: the first with, for Magic, one pile per mana
  /// value from 0 to 9 from the start (more beyond on demand), otherwise
  /// one pile. A card picked goes to its mana value's pile or the first
  /// one until moved.
  late final List<List<_Pile>> _rows = [
    [if (_byManaValue) for (var mv = 0; mv < 10; mv++) _Pile(mv)],
  ];

  /// The cards set aside, in a pile of their own on the right.
  final _trash = _Pile();
  bool _trashOpen = false;
  int _placed = 0;

  final _search = TextEditingController();
  final _scrolls = <ScrollController>[];
  String get _query => _search.text;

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
    final query = await showAdvancedSearch(context, initial: _query, game: widget.play?.pool.game);
    if (query == null || !mounted) return;
    setState(() => _search.text = query);
  }

  /// The mouse wheel scrolls a row sideways (a wheel only moves a
  /// vertical list by itself).
  void _wheel(ScrollController scroll, PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !scroll.hasClients) return;
    final delta = event.scrollDelta.dy != 0 ? event.scrollDelta.dy : event.scrollDelta.dx;
    if (delta == 0) return;
    final position = scroll.position;
    final target = (position.pixels + delta).clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target != position.pixels) scroll.jumpTo(target);
  }

  bool get _byManaValue => widget.play?.pool.game == Game.mtg;

  Iterable<_Pile> get _piles => [for (final row in _rows) ...row, _trash];

  /// Places the cards picked since the last build; Magic cards wait for
  /// their details when [ready] is false.
  void _placeNew(CardInfo? Function(CardData) infoOf, {required bool ready}) {
    if (_byManaValue && !ready) return;
    while (_placed < widget.cards.length) {
      final card = widget.cards[_placed];
      final mv = _byManaValue ? CardQuery.numberOf(infoOf(card), 'manaValue') : null;
      _pileFor(mv).cards.add(_placed++);
    }
  }

  /// The pile of mana value [mv] in the first row (made in its place
  /// among the columns if missing), the first pile when there is none.
  _Pile _pileFor(num? mv) {
    final row = _rows.first;
    if (mv == null) {
      if (row.isEmpty) row.add(_Pile());
      return row.first;
    }
    for (final pile in _piles) {
      if (pile.manaValue == mv) return pile;
    }
    final pile = _Pile(mv);
    final at = row.indexWhere((p) => p.manaValue == null || p.manaValue! > mv);
    row.insert(at < 0 ? row.length : at, pile);
    return pile;
  }

  void _move(int index, _Pile pile) => setState(() {
        for (final p in _piles) {
          p.cards.remove(index);
        }
        pile.cards.add(index);
      });

  /// A card dropped in a row's void: a pile of its own at the row's end.
  void _moveToNew(int index, int row) {
    final pile = _Pile();
    _rows[row].add(pile);
    _move(index, pile);
  }

  /// A whole pile held and dropped on another row: moved there, to its end.
  void _movePile(_Pile pile, int row) => setState(() {
        for (final r in _rows) {
          r.remove(pile);
        }
        _rows[row].add(pile);
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = dataLanguage(ref, context);
    final play = widget.play;
    final infoState = play == null ? null : ref.watch(poolCardInfoProvider(play.pool.id));
    final infos = infoState?.value?.infos ?? const <String, CardInfo>{};
    CardInfo? infoOf(CardData card) => play?.customizedInfo(card.id, localizedYgoInfo(ref, card, infos[card.id]));
    _placeNew(infoOf, ready: infoState == null || infoState.hasValue);
    final query = CardQuery.parse(_query);
    bool lit(CardData card) {
      if (query.isEmpty) return true;
      final item = (card: card, info: infoOf(card), tags: const <String>{});
      return query.matches(item, name: shownName(ref, card, language), text: cardSearchText(item.info));
    }

    final aspect = play == null ? 63 / 88 : gameCardAspect(play.pool.game);

    if (widget.fill) {
      return LayoutBuilder(
        builder: (context, constraints) =>
            _zone(context, l10n, theme, aspect: aspect, lit: lit, query: query, height: constraints.maxHeight),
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
                _height = (_height - d.delta.dy).clamp(DraftPoolPanel.minHeight, DraftPoolPanel.maxHeight);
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
                    child: Text('${l10n.yourPool}: ${widget.cards.length - _trash.cards.length}',
                        style: theme.textTheme.labelMedium),
                  ),
                ),
                IconButton(
                  key: const Key('draftPoolToggle'),
                  tooltip: _collapsed ? l10n.expand : l10n.collapse,
                  icon: Icon(_collapsed ? Icons.expand_less : Icons.expand_more),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _collapsed = !_collapsed),
                ),
              ],
            ),
          ),
          if (!_collapsed) _zone(context, l10n, theme, aspect: aspect, lit: lit, query: query, height: _height),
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
    // The cards sized by the row: a pile shows a card and a half.
    final rowHeight = (height - 56) / _rows.length;
    final cardWidth = ((rowHeight - 44) / 1.5 * aspect).clamp(60.0, 200.0);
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
                      for (final (r, row) in _rows.indexed)
                        Expanded(
                          child: _rowZone(context, l10n, theme, r, row,
                              aspect: aspect, lit: lit, query: query, cardWidth: cardWidth, step: step),
                        ),
                    ],
                  ),
                ),
                _trashZone(context, l10n, theme, aspect: aspect, lit: lit, query: query, cardWidth: cardWidth, step: step),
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
    List<_Pile> row, {
    required double aspect,
    required bool Function(CardData) lit,
    required CardQuery query,
    required double cardWidth,
    required double step,
  }) {
    final scroll = _scrollOf(r);
    var number = 0;
    for (var i = 0; i < r; i++) {
      number += _rows[i].length;
    }
    return DragTarget<_Pile>(
      onWillAcceptWithDetails: (d) => !row.contains(d.data),
      onAcceptWithDetails: (d) => _movePile(d.data, r),
      builder: (context, piles, _) => DragTarget<int>(
        key: ValueKey('draftPoolVoid-$r'),
        onAcceptWithDetails: (d) => _moveToNew(d.data, r),
        builder: (context, candidates, _) => Container(
          decoration: BoxDecoration(
            color: piles.isNotEmpty ? theme.colorScheme.secondaryContainer.withValues(alpha: 0.4) : null,
            border: r > 0 ? Border(top: BorderSide(color: theme.colorScheme.outlineVariant)) : null,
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
                    _pileZone(context, l10n, theme, pile,
                        key: ValueKey('draftPile-${number + p}'),
                        aspect: aspect,
                        lit: lit,
                        query: query,
                        cardWidth: cardWidth,
                        step: step),
                  if (row.isEmpty)
                    SizedBox(
                      width: cardWidth + 16,
                      child: Center(
                          child: Text(l10n.emptyPile, textAlign: TextAlign.center, style: theme.textTheme.labelSmall)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A pile: its count above, its cards fanned below; a drop target for
  /// cards, and lifted whole by a long hold to another row.
  Widget _pileZone(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    _Pile pile, {
    required Key key,
    required double aspect,
    required bool Function(CardData) lit,
    required CardQuery query,
    required double cardWidth,
    required double step,
    bool movable = true,
  }) {
    final header = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (movable) Icon(Icons.drag_indicator, size: 14, color: theme.colorScheme.outline),
        Text('${pile.cards.length}', style: theme.textTheme.labelSmall),
      ],
    );
    return DragTarget<int>(
      onAcceptWithDetails: (d) => _move(d.data, pile),
      builder: (context, candidates, _) => Container(
        key: key,
        width: cardWidth + 16,
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          color: candidates.isNotEmpty ? theme.colorScheme.secondaryContainer : theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
        child: Column(
          children: [
            // No tooltip here: its own long press would win over the hold.
            movable
                ? LongPressDraggable<_Pile>(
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
                        child: Text(l10n.pileOf(pile.cards.length), textAlign: TextAlign.center),
                      ),
                    ),
                    child: SizedBox(width: cardWidth, height: 18, child: header),
                  )
                : SizedBox(width: cardWidth, height: 18, child: header),
            Expanded(
              child: SingleChildScrollView(
                child: SizedBox(
                  width: cardWidth,
                  height: cardWidth / aspect + step * (pile.cards.length - 1).clamp(0, 1 << 16),
                  child: Stack(
                    children: [
                      if (pile.cards.isEmpty)
                        Center(
                          child: Text(l10n.emptyPile, textAlign: TextAlign.center, style: theme.textTheme.labelSmall),
                        ),
                      for (final (i, index) in pile.cards.indexed)
                        Positioned(
                          top: i * step,
                          width: cardWidth,
                          height: cardWidth / cardAspectRatio(widget.cards[index]),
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
      return DragTarget<int>(
        key: const Key('draftTrash'),
        onAcceptWithDetails: (d) => _move(d.data, _trash),
        builder: (context, candidates, _) => Container(
          width: 48,
          color: candidates.isNotEmpty ? theme.colorScheme.errorContainer : null,
          child: Column(children: [toggle]),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 14),
      decoration: BoxDecoration(border: Border(left: BorderSide(color: theme.colorScheme.outlineVariant))),
      child: Column(
        children: [
          toggle,
          Expanded(
            child: _pileZone(context, l10n, theme, _trash,
                key: const Key('draftTrash'),
                aspect: aspect,
                lit: lit,
                query: query,
                cardWidth: cardWidth,
                step: step,
                movable: false),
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
        border: lit && dimmed ? Border.all(color: Colors.amber, width: 3) : null,
      ),
      child: Opacity(opacity: dimmed && !lit ? 0.3 : 1, child: CardTile(card: card)),
    );
    final hover = ref.read(hoverPreviewSuppressedProvider.notifier);
    return Draggable<int>(
      data: index,
      onDragStarted: () => hover.set(true),
      onDragEnd: (_) => hover.set(false),
      feedback: IgnorePointer(
        child: SizedBox(
          width: width,
          child: Material(color: Colors.transparent, child: CardTile(card: card)),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: tile),
      child: tile,
    );
  }
}
