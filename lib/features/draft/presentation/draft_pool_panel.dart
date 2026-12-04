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
/// the drafter sorts by dragging (a new pile on demand), and a search
/// lights the cards it matches: words of the name or text, comparisons
/// such as `mv>4` or `power=5`.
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

class _DraftPoolPanelState extends ConsumerState<DraftPoolPanel> {
  static const handleHeight = DraftPoolPanel.handleHeight;
  static const cardWidth = DraftPoolPanel.cardWidth;
  static const step = DraftPoolPanel.step;

  /// How tall the panel is pulled, the handle apart; 0 folded.
  double _height = 0;
  bool get _open => _height > 0;

  /// The piles, as indexes into [widget.cards]; a card picked goes to the
  /// first pile until moved.
  final List<List<int>> _piles = [[]];
  int _placed = 0;

  String _query = '';

  void _placeNew() {
    while (_placed < widget.cards.length) {
      _piles.first.add(_placed++);
    }
  }

  void _move(int index, int pile) => setState(() {
        for (final p in _piles) {
          p.remove(index);
        }
        _piles[pile].add(index);
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = dataLanguage(ref, context);
    _placeNew();
    final play = widget.play;
    final infos = play == null
        ? const <String, CardInfo>{}
        : ref.watch(poolCardInfoProvider(play.pool.id)).value?.infos ?? const <String, CardInfo>{};
    CardWithInfo itemOf(CardData card) => (
          card: card,
          info: play?.customizedInfo(card.id, localizedYgoInfo(ref, card, infos[card.id])),
          tags: const {},
        );
    final query = CardQuery.parse(_query);
    bool lit(CardData card) {
      if (query.isEmpty) return true;
      final item = itemOf(card);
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
                            onPressed: () => setState(() => _piles.add([])),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final (p, pile) in _piles.indexed)
                            DragTarget<int>(
                              onAcceptWithDetails: (d) => _move(d.data, p),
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
                                child: SingleChildScrollView(
                                  child: SizedBox(
                                    width: cardWidth,
                                    height: pile.isEmpty
                                        ? cardWidth / (63 / 88)
                                        : cardWidth / (63 / 88) + step * (pile.length - 1),
                                    child: Stack(
                                      children: [
                                        if (pile.isEmpty)
                                          Center(
                                            child: Text(l10n.emptyPile,
                                                textAlign: TextAlign.center, style: theme.textTheme.labelSmall),
                                          ),
                                        for (final (i, index) in pile.indexed)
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
                            ),
                        ],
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
