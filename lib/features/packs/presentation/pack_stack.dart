import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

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

  /// Flies the top card off to one side, as a swipe would: the arrow keys.
  void _swipe({required bool left, required double width}) {
    if (_flyOut.isAnimating || _top >= widget.cards.length) return;
    setState(() => _drag = Offset(left ? -width * 0.4 : width * 0.4, 0));
    _flyOut.forward();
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
      // How far the card is pulled towards a side, -1 (left, set aside)
      // to 1 (right, kept): the colors come with the distance.
      final pull = widget.asideHint ? (_drag.dx / (width * 0.3)).clamp(-1.0, 1.0) : 0.0;
      final asideColor = Colors.red.shade700;
      final keepColor = Colors.green.shade700;
      return Focus(
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent) return KeyEventResult.ignored;
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            _swipe(left: true, width: width);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            _swipe(left: false, width: width);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // A light from the side the card goes to.
                if (pull != 0)
                  IgnorePointer(
                    child: DecoratedBox(
                      key: ValueKey(pull < 0 ? 'lightAside' : 'lightKeep'),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: pull < 0 ? Alignment.centerLeft : Alignment.centerRight,
                          end: pull < 0 ? Alignment.centerRight : Alignment.centerLeft,
                          colors: [
                            (pull < 0 ? asideColor : keepColor).withValues(alpha: 0.55 * pull.abs()),
                            Colors.transparent,
                          ],
                          stops: const [0, 0.6],
                        ),
                      ),
                    ),
                  ),
                Center(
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
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    CardTile(
                                      card: cards[_top],
                                      // A tap flies the card off like a swipe to the right.
                                      onTap: _flyOut.isAnimating ? null : _flyOut.forward,
                                    ),
                                    // The hue and the stamp of the side it goes to.
                                    if (pull != 0)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: _SideStamp(
                                            color: pull < 0 ? asideColor : keepColor,
                                            label: pull < 0 ? l10n.sideboard : l10n.mainboard,
                                            strength: pull.abs(),
                                            left: pull < 0,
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
                    );
                  },
                ),
              ),
                ),
              ],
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
        ),
      );
    });
  }
}

/// A card's side told as it is pulled: a hue of [color] over it and a
/// stamped [label], both the stronger the further ([strength] 0 to 1).
class _SideStamp extends StatelessWidget {
  const _SideStamp({required this.color, required this.label, required this.strength, required this.left});

  final Color color;
  final String label;
  final double strength;
  final bool left;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: color.withValues(alpha: 0.45 * strength)),
          Center(
            child: Opacity(
              key: ValueKey(left ? 'stampAside' : 'stampKeep'),
              opacity: strength,
              child: Transform.rotate(
                angle: left ? -0.35 : 0.35,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    border: Border.all(color: color, width: 4),
                    borderRadius: BorderRadius.circular(6),
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                  child: Text(
                    label.toUpperCase(),
                    style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: 2),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}
