import 'dart:async';

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../catalog/domain/models.dart';

/// A pack as a stack of face-up cards: swipe the top one away to uncover the
/// next, like a Pokémon TCG Pocket pack. Once every card has been swiped the
/// whole pack lies in a grid.
class PackStack extends StatefulWidget {
  const PackStack({
    super.key,
    required this.cards,
    this.autoAdvance,
    this.revealAll = false,
    this.onFlyOut,
    this.onDone,
    this.asideHint = false,
  });

  final List<CardData> cards;

  /// Told as each card flies out: its index, and whether it went left
  /// (set aside) rather than right (a tap, a swipe right: kept).
  final void Function(int index, {required bool left})? onFlyOut;

  /// Told once the last card is out; the spread is then the caller's.
  final VoidCallback? onDone;

  /// Whether the hint says left sets aside and right keeps.
  final bool asideHint;

  /// When given, the top card flies out on its own every so long.
  final Duration? autoAdvance;

  /// Every card face up at once: the stack opens on its spread.
  final bool revealAll;

  @override
  State<PackStack> createState() => _PackStackState();
}

class _PackStackState extends State<PackStack> with SingleTickerProviderStateMixin {
  late int _top = widget.revealAll ? widget.cards.length : 0;
  Offset _drag = Offset.zero;
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(PackStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.autoAdvance != widget.autoAdvance) {
      _auto?.cancel();
      _auto = null;
      _follow();
    }
  }

  /// Flies the top card out on its own at the pace given, until the end.
  void _follow() {
    final pace = widget.autoAdvance;
    if (pace == null) return;
    _auto = Timer.periodic(pace, (timer) {
      if (!mounted || _top >= widget.cards.length) {
        timer.cancel();
        _auto = null;
        return;
      }
      if (!_flyOut.isAnimating) _flyOut.forward();
    });
  }
  late final AnimationController _flyOut = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onFlyOut?.call(_top, left: _drag.dx < 0);
        setState(() {
          _top++;
          _drag = Offset.zero;
          _flyOut.reset();
        });
        if (_top >= widget.cards.length) widget.onDone?.call();
      }
    });

  @override
  void dispose() {
    _auto?.cancel();
    _flyOut.dispose();
    super.dispose();
  }

  void _release(DragEndDetails details, double width) {
    final flung = details.velocity.pixelsPerSecond.distance > 700;
    if (_drag.distance > width * 0.3 || flung) {
      _flyOut.forward();
    } else {
      setState(() => _drag = Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cards = widget.cards;
    if (_top >= cards.length) {
      return CardGrid(itemCount: cards.length, itemBuilder: (context, i) => CardTile(card: cards[i]));
    }

    return LayoutBuilder(builder: (context, constraints) {
      final width = (constraints.maxWidth * 0.6).clamp(160.0, 280.0);
      final remaining = cards.length - _top;
      return Column(
        children: [
          Expanded(
            child: Center(
              child: SizedBox(
                width: width,
                height: width / cardAspectRatio(cards[_top]),
                child: AnimatedBuilder(
                  animation: _flyOut,
                  builder: (context, _) {
                    final direction = _drag == Offset.zero ? const Offset(1, 0) : _drag / _drag.distance;
                    final offset = _drag + direction * (_flyOut.value * constraints.maxWidth);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Up to two cards peek from under the top one.
                        for (final depth in [2, 1])
                          if (_top + depth < cards.length)
                            Positioned.fill(
                              top: depth * 10.0,
                              bottom: -depth * 10.0,
                              child: Transform.scale(
                                scale: 1 - depth * 0.04,
                                child: IgnorePointer(child: CardTile(card: cards[_top + depth])),
                              ),
                            ),
                        Positioned.fill(
                          child: Transform.translate(
                            offset: offset,
                            child: Transform.rotate(
                              angle: offset.dx / constraints.maxWidth * 0.3,
                              child: GestureDetector(
                                key: ValueKey('stackTop$_top'),
                                onPanUpdate: (d) => setState(() => _drag += d.delta),
                                onPanEnd: (d) => _release(d, constraints.maxWidth),
                                child: CardTile(
                                  card: cards[_top],
                                  // A tap flies the card off like a swipe to the right.
                                  onTap: _flyOut.isAnimating ? null : _flyOut.forward,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              children: [
                Text(widget.asideHint ? l10n.swipeAsideHint : l10n.swipeToReveal, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 4),
                Text(l10n.cardsLeft(remaining), style: theme.textTheme.labelMedium),
              ],
            ),
          ),
        ],
      );
    });
  }
}
