import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
/// its header by a button. Inside, the cards picked sit in piles the
/// drafter sorts by dragging (a new pile by dropping a card in the void),
/// and a search lights the cards it matches: words of the name or text,
/// comparisons such as `mv>4` or `power=5`, typed or built in the
/// advanced search. Magic cards go by default each to the pile of its
/// mana value.
class DraftPoolPanel extends ConsumerStatefulWidget {
  const DraftPoolPanel({super.key, required this.cards, this.play});

  /// The cards picked so far, in the order picked.
  final List<CardData> cards;

  /// The pool drafted from, for the cards' details.
  final PlayPool? play;

  /// The resizer and the header: what shows folded.
  static const handleHeight = 12.0 + 40.0;

  /// The lowest and highest the zone opens.
  static const minHeight = 120.0;
  static const maxHeight = 600.0;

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
  bool _collapsed = true;

  /// The piles: for Magic, one per mana value from 0 to 9 from the
  /// start (more beyond on demand); otherwise the first one. A card
  /// picked goes to its mana value's pile or the first one until moved.
  late final List<_Pile> _piles = [if (_byManaValue) for (var mv = 0; mv < 10; mv++) _Pile(mv)];
  int _placed = 0;

  final _search = TextEditingController();
  final _scroll = ScrollController();
  String get _query => _search.text;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _advancedSearch() async {
    final query = await showAdvancedSearch(context, initial: _query, game: widget.play?.pool.game);
    if (query == null || !mounted) return;
    setState(() => _search.text = query);
  }

  /// The mouse wheel scrolls the piles sideways (a wheel only moves a
  /// vertical list by itself).
  void _wheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_scroll.hasClients) return;
    final delta = event.scrollDelta.dy != 0 ? event.scrollDelta.dy : event.scrollDelta.dx;
    if (delta == 0) return;
    final position = _scroll.position;
    final target = (position.pixels + delta).clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target != position.pixels) _scroll.jumpTo(target);
  }

  bool get _byManaValue => widget.play?.pool.game == Game.mtg;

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

  /// The pile of mana value [mv] (made in its place among the columns if
  /// missing), the first pile when there is none.
  _Pile _pileFor(num? mv) {
    if (mv == null) {
      if (_piles.isEmpty) _piles.add(_Pile());
      return _piles.first;
    }
    for (final pile in _piles) {
      if (pile.manaValue == mv) return pile;
    }
    final pile = _Pile(mv);
    final at = _piles.indexWhere((p) => p.manaValue == null || p.manaValue! > mv);
    _piles.insert(at < 0 ? _piles.length : at, pile);
    return pile;
  }

  void _move(int index, _Pile pile) => setState(() {
        for (final p in _piles) {
          p.cards.remove(index);
        }
        pile.cards.add(index);
      });

  /// A card dropped in the void: a pile of its own at the end.
  void _moveToNew(int index) {
    final pile = _Pile();
    _piles.add(pile);
    _move(index, pile);
  }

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

    // The cards sized by the zone: a pile shows a card and a half.
    final aspect = play == null ? 63 / 88 : gameCardAspect(play.pool.game);
    final cardWidth = ((_height - 56 - 16) / 1.5 * aspect).clamp(60.0, 200.0);
    final step = cardWidth * 0.3;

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
                    child: Text('${l10n.yourPool}: ${widget.cards.length}', style: theme.textTheme.labelMedium),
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
          if (!_collapsed)
            SizedBox(
              height: _height,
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
                      ],
                    ),
                  ),
                  // The piles, scrolled sideways; the void around them
                  // takes a card too, into a pile of its own.
                  Expanded(
                    child: DragTarget<int>(
                      key: const Key('draftPoolVoid'),
                      onAcceptWithDetails: (d) => _moveToNew(d.data),
                      builder: (context, candidates, _) => Listener(
                        onPointerSignal: _wheel,
                        child: Scrollbar(
                          controller: _scroll,
                          thumbVisibility: true,
                          child: ListView(
                            controller: _scroll,
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
                            children: [
                              for (final (p, pile) in _piles.indexed)
                                DragTarget<int>(
                                  onAcceptWithDetails: (d) => _move(d.data, pile),
                                  builder: (context, candidates, _) => Container(
                                    key: ValueKey('draftPile-$p'),
                                    width: cardWidth + 16,
                                    margin: const EdgeInsets.only(right: 8),
                                    decoration: BoxDecoration(
                                      color: candidates.isNotEmpty
                                          ? theme.colorScheme.secondaryContainer
                                          : theme.colorScheme.surfaceContainerLow,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.all(8),
                                    child: SingleChildScrollView(
                                      child: SizedBox(
                                        width: cardWidth,
                                        height: cardWidth / aspect + step * (pile.cards.length - 1).clamp(0, 1 << 16),
                                        child: Stack(
                                          children: [
                                            if (pile.cards.isEmpty)
                                              Center(
                                                child: Text(l10n.emptyPile,
                                                    textAlign: TextAlign.center, style: theme.textTheme.labelSmall),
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
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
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
