import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../../shared/widgets/exit_button.dart';
import '../../../shared/widgets/size_sliders.dart';
import '../../catalog/domain/models.dart';
import '../../packs/domain/pack_source.dart';
import '../../packs/presentation/booster_to_open.dart';
import '../../pools/domain/pool.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/presentation/pool_loader.dart';
import '../../pools/presentation/pool_view.dart';
import '../domain/draft_session.dart';
import 'draft_pool_panel.dart';
import '../../../core/settings/saved_setting.dart';

class DraftScreen extends StatelessWidget {
  const DraftScreen({super.key, required this.game, required this.poolId, this.formatId});

  final Game game;
  final String poolId;

  /// The format to play; the pool's first draft format without.
  final String? formatId;

  @override
  Widget build(BuildContext context) => PoolLoader(
        poolId: poolId,
        builder: (context, pool) {
          final formats = pool.pool.playFormats.where((f) => f.kind == FormatKind.draft);
          final format = formats.where((f) => f.id == formatId).firstOrNull ?? formats.firstOrNull;
          if (format == null) return PoolTooSmall(pool: pool, neededPacks: 2 * game.draftRounds);
          final seats = pool.seatsForFormat(format);
          if (seats < 2) return PoolTooSmall(pool: pool, neededPacks: 2 * format.rounds.length);
          return DraftView(
            play: pool,
            newSession: () {
              final sources = <String, PackSource>{};
              return DraftSession.rounds(
                [
                  for (final round in format.rounds)
                    DraftRound(
                      sources[round.booster] ??= pool.boosterPlay(round.booster)!.newSource(),
                      picks: round.picks,
                      burn: round.burn,
                    ),
                ],
                seats: seats,
              );
            },
          );
        },
      );
}

/// Whether the pack's cards size themselves to the room left above the
/// pool zone (the default), saved across launches; off, the draft's
/// gallery size and spacing settings apply.
final draftAutoSizeProvider = NotifierProvider<SavedBool, bool>(() => SavedBool('draftAutoSize'));

/// Runs a draft from [newSession]; restarting creates a new one.
class DraftView extends ConsumerStatefulWidget {
  const DraftView({super.key, required this.newSession, this.play});

  final DraftSession Function() newSession;

  /// The pool drafted from, for the cards' details in the pool panel.
  final PlayPool? play;

  @override
  ConsumerState<DraftView> createState() => _DraftViewState();
}

class _DraftViewState extends ConsumerState<DraftView> with TickerProviderStateMixin {
  /// The pool zone, where a picked card flies to.
  final _panelKey = GlobalKey();

  /// A picked card flying from [from] to the pool zone, over the whole
  /// screen, shrinking and fading on its way.
  void _fly(CardData card, Rect from) {
    final overlay = Overlay.maybeOf(context);
    final panel = _panelKey.currentContext?.findRenderObject() as RenderBox?;
    if (overlay == null || panel == null || !panel.hasSize) return;
    final top = panel.localToGlobal(Offset.zero);
    final to = Rect.fromLTWH(top.dx + 12, top.dy + 8, from.width * 0.4, from.height * 0.4);
    final controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
    final curve = CurvedAnimation(parent: controller, curve: Curves.easeInOutCubic);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => AnimatedBuilder(
        animation: curve,
        builder: (context, _) => Positioned.fromRect(
          rect: Rect.lerp(from, to, curve.value)!,
          child: IgnorePointer(
            child: Opacity(
              opacity: 1 - Curves.easeIn.transform(curve.value) * 0.6,
              child: Material(color: Colors.transparent, child: CardTile(key: const Key('draftFlight'), card: card)),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
    controller.forward().whenComplete(() {
      entry.remove();
      controller.dispose();
    });
  }

  late DraftSession _session = widget.newSession();

  /// The last round whose booster the drafter opened: each round's first
  /// pack comes sealed (see [openBoostersProvider]), the ones passed do not.
  int _openedRound = 0;

  /// The card a click set apart; a second click on it commits the pick.
  CardData? _preselected;

  /// The pack's cards in the order shown: the drafter's own, by dragging
  /// a card before another, kept while the pack is passed on, never seen
  /// by the other seats.
  List<CardData> _shown = const [];

  /// [_shown] brought up to [pack]: the cards gone dropped, the new ones
  /// appended in the pack's order.
  List<CardData> _order(List<CardData> pack) {
    final left = List.of(pack);
    final kept = <CardData>[];
    for (final card in _shown) {
      if (left.remove(card)) kept.add(card);
    }
    return _shown = [...kept, ...left];
  }

  void _moveBefore(CardData card, CardData target) => setState(() {
        final order = List.of(_shown)..remove(card);
        order.insert(order.indexOf(target), card);
        _shown = order;
      });

  /// Picks [card], flying it from its tile (the one built in [tile]) to
  /// the pool zone.
  void _pick(CardData card, BuildContext tile) {
    final box = tile.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) _fly(card, box.localToGlobal(Offset.zero) & box.size);
    setState(() {
      _session.pickCard(card);
      _preselected = null;
    });
  }

  /// The card size and spacing of the pack: automatic (the cards fill
  /// the room above the pool zone) or set by the sliders.
  Future<void> _showSizeOptions() => showDialog<void>(
        context: context,
        builder: (context) => Consumer(
          builder: (context, ref, _) {
            final l10n = AppLocalizations.of(context);
            final auto = ref.watch(draftAutoSizeProvider);
            final cardWidth = ref.watch(galleryCardWidthProvider('draft'));
            final spacing = ref.watch(gallerySpacingProvider('draft'));
            return AlertDialog(
              title: Text(l10n.sizeOptions),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    key: const Key('draftAutoSize'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.autoFit),
                    value: auto,
                    onChanged: ref.read(draftAutoSizeProvider.notifier).set,
                  ),
                  CardSizeSlider(
                    sliderKey: const Key('draftCardSize'),
                    min: GalleryCardWidthSetting.min,
                    max: GalleryCardWidthSetting.max,
                    value: cardWidth,
                    onChanged: auto ? null : ref.read(galleryCardWidthProvider('draft').notifier).set,
                  ),
                  CardSpacingSlider(
                    sliderKey: const Key('draftSpacing'),
                    min: GallerySpacingSetting.min,
                    max: GallerySpacingSetting.max,
                    value: spacing,
                    onChanged: ref.read(gallerySpacingProvider('draft').notifier).set,
                  ),
                ],
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.close))],
            );
          },
        ),
      );

  // Every way back asks first, as the red exit does.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ExitGuard(
      message: _session.isFinished ? l10n.exitDraftDone : l10n.exitDraft,
      child: _screen(context),
    );
  }

  Widget _screen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = _session;

    if (session.isFinished) {
      final pool = [...session.userPool]
        ..sort((a, b) => b.rarity.index.compareTo(a.rarity.index));
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text('${l10n.draftDone} · ${l10n.cardsCount(pool.length)}'),
          actions: [
            IconButton(
              tooltip: l10n.restart,
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(() {
                _session = widget.newSession();
                _openedRound = 0;
              }),
            ),
            ExitButton(message: l10n.exitDraftDone),
          ],
        ),
        body: CardGrid(
          itemCount: pool.length,
          itemBuilder: (context, i) => CardTile(card: pool[i]),
        ),
      );
    }

    final pack = _order(session.currentPack);
    final phase = session.phase == DraftPhase.pick
        ? l10n.pickPhase(session.remainingInPhase)
        : l10n.burnPhase(session.remainingInPhase);
    final plain = session.currentRound.picks == 1 && session.currentRound.burn == 0;
    return Scaffold(
      appBar: AppBar(
        // No way back by the corner: the red exit asks first.
        automaticallyImplyLeading: false,
        title: Text(l10n.draftHeader(session.round, session.rounds, session.pick)),
        bottom: plain
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(24),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(phase, style: Theme.of(context).textTheme.labelLarge),
                ),
              ),
        actions: [
          IconButton(
            key: const Key('draftSize'),
            tooltip: l10n.sizeOptions,
            icon: const Icon(Icons.photo_size_select_large),
            onPressed: _showSizeOptions,
          ),
          ExitButton(message: l10n.exitDraft),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ref.watch(openBoostersProvider) && session.pick == 1 && _openedRound < session.round
                ? BoosterToOpen(
                    play: widget.play,
                    label: widget.play?.name ?? '',
                    game: widget.play?.pool.game ?? Game.mtg,
                    packKey: ValueKey('draftBooster-${session.round}'),
                    onOpen: () => setState(() => _openedRound = session.round),
                    onTear: () => CardTile(card: session.currentPack.first),
                  )
                : _PackGrid(
              aspect: widget.play == null ? 63 / 88 : gameCardAspect(widget.play!.pool.game),
              itemCount: pack.length,
              itemBuilder: (context, i) {
                final card = pack[i];
                final chosen = _preselected == card;
                final theme = Theme.of(context);
                // Dragged before another card to reorder the pack as shown.
                return DragTarget<CardData>(
                  onWillAcceptWithDetails: (d) => d.data != card,
                  onAcceptWithDetails: (d) => _moveBefore(d.data, card),
                  builder: (context, candidates, _) => Container(
                    key: ValueKey('draftPick-${card.id}'),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: chosen
                          ? Border.all(color: theme.colorScheme.primary, width: 3)
                          : candidates.isNotEmpty
                              ? Border(left: BorderSide(color: theme.colorScheme.primary, width: 4))
                              : null,
                    ),
                    child: DraggableCard(
                      card: card,
                      enabled: true,
                      child: CardTile(
                        card: card,
                        // A click sets the card apart, a second one picks it;
                        // a right-click opens its details, as anywhere.
                        onTap: () => chosen ? _pick(card, context) : setState(() => _preselected = card),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // The pool picked so far, in its zone along the bottom.
          DraftPoolPanel(key: _panelKey, cards: session.userPool, play: widget.play),
        ],
      ),
    );
  }
}

/// The pack as a gallery: sized by the draft's settings, or, by default,
/// the biggest cards that all fit the room left above the pool zone.
class _PackGrid extends ConsumerWidget {
  const _PackGrid({required this.aspect, required this.itemCount, required this.itemBuilder});

  final double aspect;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// The columns and card width showing all [itemCount] cards at once in
  /// [width] by [height], [gap] apart: the widest cards that fit.
  (int, double) fit(double width, double height, double gap) {
    var best = (itemCount.clamp(1, 1 << 16), 1.0);
    for (var columns = 1; columns <= itemCount; columns++) {
      final g = gap.clamp(-width / columns * 0.8, gap.abs());
      final cardWidth = (width - g * (columns - 1)) / columns;
      if (cardWidth <= 0) continue;
      final cardHeight = cardWidth / aspect;
      final rows = (itemCount / columns).ceil();
      final stride = (cardHeight + g).clamp(cardHeight * 0.2, double.infinity);
      if (cardHeight + (rows - 1) * stride <= height) return (columns, cardWidth);
      best = (columns, cardWidth);
    }
    return best;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auto = ref.watch(draftAutoSizeProvider);
    final cardWidth = ref.watch(galleryCardWidthProvider('draft'));
    final spacing = ref.watch(gallerySpacingProvider('draft'));
    const padding = EdgeInsets.all(12);
    return LayoutBuilder(
      builder: (context, constraints) {
        final (columns, width) = auto
            ? fit(constraints.maxWidth - padding.horizontal, constraints.maxHeight - padding.vertical, spacing)
            : (0, cardWidth);
        return GridView.builder(
          key: const Key('draftPack'),
          padding: padding,
          gridDelegate: GalleryGridDelegate(columns: columns, cardWidth: width, spacing: spacing, aspect: aspect),
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        );
      },
    );
  }
}
