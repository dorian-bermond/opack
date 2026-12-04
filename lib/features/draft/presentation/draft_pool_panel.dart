import 'package:flutter/material.dart';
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

/// The drafter's pool, in a panel along the bottom of the draft: folded
/// to its handle, pulled up by it. Inside, the cards picked sit in piles
/// the drafter sorts by dragging (a new pile on demand, or by dropping a
/// card in the void), and a search lights the cards it matches: words of
/// the name or text, comparisons such as `mv>4` or `power=5`. Magic
/// cards go by default each to the pile of its mana value.
class DraftPoolPanel extends ConsumerStatefulWidget {
  const DraftPoolPanel({super.key, required this.cards, this.play});

  /// The cards picked so far, in the order picked.
  final List<CardData> cards;

  /// The pool drafted from, for the cards' details.
  final PlayPool? play;

  /// The handle's height: what shows folded.
  static const handleHeight = 44.0;
  static const cardWidth = 90.0;
  static const step = 26.0;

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
  static const handleHeight = DraftPoolPanel.handleHeight;
  static const cardWidth = DraftPoolPanel.cardWidth;
  static const step = DraftPoolPanel.step;

  /// How tall the panel is pulled, the handle apart; 0 folded.
  double _height = 0;
  bool get _open => _height > 0;

  /// The piles; a card picked goes to its mana value's pile (Magic) or
  /// the first one until moved.
  final List<_Pile> _piles = [];
  int _placed = 0;

  String _query = '';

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

    final open = _open;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.6;
    return Material(
      elevation: 12,
      color: theme.colorScheme.surfaceContainerHigh,
      child: SizedBox(
        height: handleHeight + _height,
        child: Column(
          children: [
            // The handle: dragged up or down, or tapped.
            GestureDetector(
              key: const Key('draftPoolHandle'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _height = open ? 0 : maxHeight * 0.6),
              onVerticalDragUpdate: (d) => setState(() => _height = (_height - d.delta.dy).clamp(0.0, maxHeight)),
              onVerticalDragEnd: (_) => setState(() {
                if (_height < 80) _height = 0;
              }),
              child: SizedBox(
                height: handleHeight,
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Icon(open ? Icons.expand_more : Icons.expand_less, size: 20),
                    const SizedBox(width: 8),
                    Text('${l10n.yourPool}: ${widget.cards.length}', style: theme.textTheme.titleSmall),
                    const Spacer(),
                    Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outline,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
            if (open)
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('draftPoolSearch'),
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: const Icon(Icons.search, size: 18),
                                hintText: l10n.draftPoolSearchHint,
                                border: const OutlineInputBorder(),
                              ),
                              onChanged: (text) => setState(() => _query = text),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            key: const Key('draftPoolNewPile'),
                            icon: const Icon(Icons.add, size: 18),
                            label: Text(l10n.newPile),
                            onPressed: () => setState(() => _piles.add(_Pile())),
                          ),
                        ],
                      ),
                    ),
                    // The piles; the void around them takes a card too,
                    // into a pile of its own.
                    Expanded(
                      child: DragTarget<int>(
                        key: const Key('draftPoolVoid'),
                        onAcceptWithDetails: (d) => _moveToNew(d.data),
                        builder: (context, candidates, _) => ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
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
                                        ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5)
                                        : theme.colorScheme.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    children: [
                                      if (pile.manaValue != null)
                                        Padding(
                                          padding: const EdgeInsets.only(bottom: 4),
                                          child: Text(
                                            _manaValueLabel(pile.manaValue!),
                                            key: ValueKey('draftPileMv-$p'),
                                            style: theme.textTheme.labelMedium,
                                          ),
                                        ),
                                      Expanded(
                                        child: SingleChildScrollView(
                                          child: SizedBox(
                                            width: cardWidth,
                                            height: pile.cards.isEmpty
                                                ? cardWidth / (63 / 88)
                                                : cardWidth / (63 / 88) + step * (pile.cards.length - 1),
                                            child: Stack(
                                              children: [
                                                if (pile.cards.isEmpty)
                                                  Center(
                                                    child: Text(l10n.emptyPile,
                                                        textAlign: TextAlign.center,
                                                        style: theme.textTheme.labelSmall),
                                                  ),
                                                for (final (i, index) in pile.cards.indexed)
                                                  Positioned(
                                                    top: i * step,
                                                    width: cardWidth,
                                                    height: cardWidth / cardAspectRatio(widget.cards[index]),
                                                    child: _PoolCard(
                                                      index: index,
                                                      card: widget.cards[index],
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
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _manaValueLabel(num mv) => mv == mv.roundToDouble() ? mv.toInt().toString() : mv.toString();
}

/// A picked card in its pile: dragged to another pile by its index; lit
/// when the search matches it, dimmed when a search is on and it does not.
class _PoolCard extends ConsumerWidget {
  const _PoolCard({required this.index, required this.card, required this.lit, required this.dimmed});

  final int index;
  final CardData card;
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
          width: DraftPoolPanel.cardWidth,
          child: Material(color: Colors.transparent, child: CardTile(card: card)),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: tile),
      child: tile,
    );
  }
}
