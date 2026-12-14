import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/saved_setting.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../../shared/widgets/exit_button.dart';
import '../../../shared/widgets/size_sliders.dart';
import '../../catalog/domain/models.dart';
import '../../packs/presentation/booster_to_open.dart';
import '../../pools/domain/play_pool.dart';
import '../../multiplayer/domain/protocol.dart';
import '../../pools/presentation/pool_view.dart';
import 'draft_extras.dart';
import 'draft_pool_panel.dart';

/// Whether the pack's cards size themselves to the room left above the
/// pool zone (the default), saved across launches; off, the draft's
/// gallery size and spacing settings apply.
final draftAutoSizeProvider = NotifierProvider<SavedBool, bool>(() => SavedBool('draftAutoSize'));

/// A drafter's screen while a draft runs, alone or at a table: the pack
/// in hand above, the pool picked so far in its zone below. A click sets
/// a card apart, a second one picks it ([onPick]); the pack's cards are
/// dragged into any order, the drafter's own; each round's first pack
/// comes sealed when the boosters are opened by hand; a card picked
/// flies down to the pool zone.
class DraftPackView extends ConsumerStatefulWidget {
  const DraftPackView({
    super.key,
    required this.title,
    this.status,
    required this.round,
    required this.pick,
    required this.pack,
    required this.pool,
    required this.onPick,
    required this.exitMessage,
    this.play,
    this.label = '',
    this.enabled = true,
    this.actions = const [],
    this.layout,
    this.pickedNow = const [],
    this.wheel = const [],
    this.wheelUnseen = 0,
    this.history,
    this.overview,
    this.players,
    this.done = const {},
    this.synchronous = true,
    this.onUndo,
  });

  final String title;

  /// A line under the title: the phase, or whom the pass waits on.
  final String? status;
  final int round;
  final int pick;
  final List<CardData> pack;
  final List<CardData> pool;
  final void Function(CardData card) onPick;
  final String exitMessage;

  /// The pool drafted from, for the cards' details and the booster's
  /// picture; a plain pack showing [label] without it.
  final PlayPool? play;
  final String label;

  /// Whether a pick may be made now (not while the pass waits on others).
  final bool enabled;

  /// More app bar actions, before the size and exit buttons.
  final List<Widget> actions;

  /// The pool's piles as sorted so far, kept by the owner across screens.
  final DraftPoolLayout? layout;

  /// The cards just taken from the pack in hand, kept in view while the
  /// pass waits on others; taken back by [onUndo] when it allows.
  final List<CardData> pickedNow;

  /// The cards others took from the pack in hand since it was last held,
  /// shown after it, greyed, on demand.
  final List<CardData> wheel;

  /// How many cards others took from the pack in hand before it was ever
  /// seen: shown as unknown cards after [wheel].
  final int wheelUnseen;

  /// The packs held so far; none, no history to show.
  final List<PackSnapshot>? history;

  /// Everyone's pool; none, nothing to look over.
  final List<SeatPool>? overview;

  /// The people at the table, for the synchronous view; none, no table.
  final List<RoomPlayer>? players;

  /// The seats done with their pick.
  final Set<int> done;
  final bool synchronous;

  /// Takes the last pick back; null when it cannot be.
  final VoidCallback? onUndo;

  @override
  ConsumerState<DraftPackView> createState() => _DraftPackViewState();
}

class _DraftPackViewState extends ConsumerState<DraftPackView> with TickerProviderStateMixin {
  /// The pool zone, where a picked card flies to.
  final _panelKey = GlobalKey();

  /// The cards in flight, to land or be swept away when the screen goes
  /// (a hot seat hands the device on right after a pick).
  final _flights = <AnimationController, OverlayEntry>{};

  @override
  void dispose() {
    for (final MapEntry(key: controller, value: entry) in _flights.entries) {
      entry.remove();
      controller.dispose();
    }
    _flights.clear();
    super.dispose();
  }

  /// The last round whose booster the drafter opened: each round's first
  /// pack comes sealed (see [openBoostersProvider]), the ones passed do not.
  int _openedRound = 0;

  /// The card a click set apart; a second click on it commits the pick.
  CardData? _preselected;

  /// Whether the cards that went round are shown after the pack.
  bool _showWheel = false;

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
              child: Material(
                color: Colors.transparent,
                child: CardTile(key: const Key('draftFlight'), card: card),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
    _flights[controller] = entry;
    controller.forward().whenComplete(() {
      if (_flights.remove(controller) == null) return;
      entry.remove();
      controller.dispose();
    });
  }

  /// Picks [card], flying it from its tile (the one built in [tile]) to
  /// the pool zone.
  void _pick(CardData card, BuildContext tile) {
    final box = tile.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) _fly(card, box.localToGlobal(Offset.zero) & box.size);
    setState(() => _preselected = null);
    widget.onPick(card);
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final pack = _order(widget.pack);
    // After the pack: what was just taken (while the pass waits), then
    // what went round, both greyed and out of reach.
    final after = <({CardData? card, bool taken})>[
      for (final c in widget.pickedNow) (card: c, taken: true),
      if (_showWheel) ...[
        for (final c in widget.wheel) (card: c, taken: false),
        // Taken before the pack was ever seen: unknown.
        for (var i = 0; i < widget.wheelUnseen; i++) (card: null, taken: false),
      ],
    ];
    final game = widget.play?.pool.game ?? Game.mtg;
    final sealed =
        ref.watch(openBoostersProvider) &&
        widget.pick == 1 &&
        _openedRound < widget.round &&
        widget.enabled &&
        widget.pack.isNotEmpty;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): ?widget.onUndo,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            // No way back by the corner: the red exit asks first.
            automaticallyImplyLeading: false,
            title: Text(widget.title),
            bottom: widget.status == null
                ? null
                : PreferredSize(
                    preferredSize: const Size.fromHeight(24),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(widget.status!, key: const Key('draftStatus'), style: theme.textTheme.labelLarge),
                    ),
                  ),
            actions: [
              ...widget.actions,
              if (widget.history case final history? when history.isNotEmpty)
                IconButton(
                  key: const Key('draftHistoryButton'),
                  tooltip: l10n.draftHistory,
                  icon: const Icon(Icons.history),
                  onPressed: () => showDraftHistory(context, history, play: widget.play),
                ),
              if (widget.wheel.isNotEmpty || widget.wheelUnseen > 0 || _showWheel)
                IconButton(
                  key: const Key('draftWheelButton'),
                  tooltip: l10n.draftWheel,
                  isSelected: _showWheel,
                  icon: Icon(_showWheel ? Icons.visibility : Icons.visibility_outlined),
                  onPressed: () => setState(() => _showWheel = !_showWheel),
                ),
              if (widget.overview case final overview? when overview.isNotEmpty)
                IconButton(
                  key: const Key('draftOverviewButton'),
                  tooltip: l10n.poolsOverview,
                  icon: const Icon(Icons.public),
                  onPressed: () => showPoolsOverview(context, overview, play: widget.play),
                ),
              if (widget.players case final players? when widget.synchronous)
                IconButton(
                  key: const Key('draftSyncButton'),
                  tooltip: l10n.synchronousDraft,
                  icon: Badge(
                    isLabelVisible: widget.done.isNotEmpty,
                    label: Text('${widget.done.length}'),
                    child: const Icon(Icons.sync),
                  ),
                  onPressed: () => showSyncTable(context, players, widget.done),
                ),
              if (widget.onUndo != null)
                IconButton(
                  key: const Key('draftUndo'),
                  tooltip: l10n.undoPick,
                  icon: const Icon(Icons.undo),
                  onPressed: widget.onUndo,
                ),
              IconButton(
                key: const Key('draftSize'),
                tooltip: l10n.sizeOptions,
                icon: const Icon(Icons.photo_size_select_large),
                onPressed: _showSizeOptions,
              ),
              ExitButton(message: widget.exitMessage),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: sealed
                    ? BoosterToOpen(
                        play: widget.play,
                        label: widget.play?.name ?? widget.label,
                        game: game,
                        packKey: ValueKey('draftBooster-${widget.round}'),
                        onOpen: () => setState(() => _openedRound = widget.round),
                        onTear: () => CardTile(card: widget.pack.first),
                      )
                    : Opacity(
                        opacity: widget.enabled || after.isNotEmpty ? 1 : 0.6,
                        child: DraftPackGrid(
                          aspect: gameCardAspect(game),
                          itemCount: pack.length + after.length,
                          itemBuilder: (context, i) {
                            if (i >= pack.length) {
                              // Taken or gone: shown, greyed, out of reach.
                              final (:card, :taken) = after[i - pack.length];
                              if (card == null) return const IgnorePointer(child: UnknownCard());
                              return IgnorePointer(
                                child: Stack(
                                  fit: StackFit.passthrough,
                                  children: [
                                    Opacity(
                                      opacity: taken ? 0.8 : 0.45,
                                      child: ColorFiltered(
                                        colorFilter: taken
                                            ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                                            : greyscaleFilter,
                                        child: CardTile(key: ValueKey('draftAfter-${card.id}'), card: card),
                                      ),
                                    ),
                                    if (taken)
                                      Positioned(
                                        right: 6,
                                        top: 6,
                                        child: CircleAvatar(
                                          key: ValueKey('draftTaken-${card.id}'),
                                          radius: 12,
                                          backgroundColor: theme.colorScheme.primary,
                                          child: const Icon(Icons.check, size: 16, color: Colors.white),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            }
                            final card = pack[i];
                            final chosen = _preselected == card;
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
                                    onTap: !widget.enabled
                                        ? null
                                        : () => chosen ? _pick(card, context) : setState(() => _preselected = card),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
              // The pool picked so far, in its zone along the bottom.
              DraftPoolPanel(
                key: _panelKey,
                cards: widget.pool,
                play: widget.play,
                layout: widget.layout,
                // A card of the pack dragged into the zone: picked, placed there.
                onDrop: widget.enabled
                    ? (card) {
                        setState(() => _preselected = null);
                        widget.onPick(card);
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The pack as a gallery: sized by the draft's settings, or, by default,
/// the biggest cards that all fit the room left above the pool zone.
class DraftPackGrid extends ConsumerWidget {
  const DraftPackGrid({super.key, required this.aspect, required this.itemCount, required this.itemBuilder});

  final double aspect;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// The widest a card gets: what the size slider allows, and no taller
  /// than the room.
  double _cap(double height) => min(GalleryCardWidthSetting.max, height * aspect);

  /// The columns and card width showing all [itemCount] cards at once in
  /// [width] by [height], [gap] apart: the widest cards that fit, never
  /// past [_cap]; failing every count, cards as tall as the room, as
  /// many a row as fit.
  (int, double) fit(double width, double height, double gap) {
    final cap = _cap(height);
    bool fits(double cardWidth, int columns, double g) {
      final cardHeight = cardWidth / aspect;
      final rows = (itemCount / columns).ceil();
      final stride = (cardHeight + g).clamp(cardHeight * 0.2, double.infinity);
      return cardHeight + (rows - 1) * stride <= height;
    }

    for (var columns = 1; columns <= itemCount; columns++) {
      final g = gap.clamp(-width / columns * 0.8, gap.abs());
      final cardWidth = (width - g * (columns - 1)) / columns;
      if (cardWidth <= 0) continue;
      if (cardWidth > cap) {
        // Capped: cards of the cap's width, as many a row as fit (the
        // grid lays "as many as fit" out from the width, not a count).
        final perRow = max(1, ((width + g) / (cap + g)).floor());
        if (fits(cap, perRow, g)) return (0, cap);
        continue;
      }
      if (fits(cardWidth, columns, g)) return (columns, cardWidth);
    }
    return (0, max(1.0, cap));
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

/// A card that cannot be known: taken from the pack before it was ever
/// seen. Black, patterned with question marks.
class UnknownCard extends StatelessWidget {
  const UnknownCard({super.key});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: const ColoredBox(
      color: Colors.black,
      child: CustomPaint(painter: _QuestionMarks()),
    ),
  );
}

class _QuestionMarks extends CustomPainter {
  const _QuestionMarks();

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / 4;
    final painter = TextPainter(
      text: TextSpan(
        text: '?',
        style: TextStyle(color: Colors.white24, fontSize: step * 0.8, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    var row = 0;
    for (var y = 0.0; y < size.height; y += step, row++) {
      for (var x = row.isEven ? 0.0 : step / 2; x < size.width; x += step) {
        painter.paint(canvas, Offset(x + (step - painter.width) / 2, y + (step - painter.height) / 2));
      }
    }
    final big = TextPainter(
      text: TextSpan(
        text: '?',
        style: TextStyle(color: Colors.white70, fontSize: size.width * 0.6, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    big.paint(canvas, Offset((size.width - big.width) / 2, (size.height - big.height) / 2));
  }

  @override
  bool shouldRepaint(_QuestionMarks oldDelegate) => false;
}
