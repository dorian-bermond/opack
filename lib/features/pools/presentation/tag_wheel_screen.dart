import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/card_languages.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../card_info/presentation/labels.dart';
import '../../card_text/presentation/card_details_sheet.dart';
import '../../catalog/domain/models.dart';
import '../data/pool_repository.dart';
import '../domain/play_pool.dart';
import '../domain/pool.dart';
import 'pool_loader.dart';
import 'pool_widgets.dart';

/// Wheel mode: gives cards a value of one quality with a wheel. Pressing
/// the middle of a card opens a wheel of the quality's values around the
/// pointer; moving to a value and releasing gives the card that value,
/// releasing in the middle takes its value away. Ctrl+Z undoes the last.
class TagWheelScreen extends StatelessWidget {
  const TagWheelScreen({super.key, required this.poolId, this.quality});

  final String poolId;

  /// The quality to start on, else the pool's tierlist one.
  final String? quality;

  @override
  Widget build(BuildContext context) => PoolLoader(
        poolId: poolId,
        builder: (context, pool) => TagWheelView(play: pool, quality: quality),
      );
}

/// The part of the wheel under [offset] from its center, among [count]
/// equal parts clockwise from the top; `null` within [deadzone] of the
/// center, where releasing means no value.
int? wheelPartAt(Offset offset, {required int count, required double deadzone}) {
  if (count == 0 || offset.distance < deadzone) return null;
  // The angle from the top, clockwise, in turns.
  var turns = (math.atan2(offset.dx, -offset.dy) / (2 * math.pi)) % 1;
  if (turns < 0) turns += 1;
  // The parts are centered on their angle: the first straddles the top.
  return ((turns * count) + 0.5).floor() % count;
}

class TagWheelView extends ConsumerStatefulWidget {
  const TagWheelView({super.key, required this.play, this.quality});

  final PlayPool play;
  final String? quality;

  @override
  ConsumerState<TagWheelView> createState() => _TagWheelViewState();
}

class _TagWheelViewState extends ConsumerState<TagWheelView> {
  static const _cardWidth = 140.0;

  /// How far the wheel reaches from the pointer, and the middle where
  /// releasing means no value.
  static const _radius = 120.0;
  static const _deadzone = 34.0;

  String? _quality;
  String _query = '';
  final List<Pool> _undo = [];

  /// The wheel while a card is held: the card, where it opened, and the
  /// pointer's offset from there.
  CardData? _held;
  Offset _origin = Offset.zero;
  Offset _offset = Offset.zero;
  OverlayEntry? _wheel;

  /// Whether the pointer reached the wheel's parts since it pressed: back
  /// in the middle then, releasing takes the value away.
  bool _reached = false;

  /// Where the pointer pressed: the wheel may open elsewhere, kept within
  /// the window, and nothing happens until the pointer moves from there.
  Offset _press = Offset.zero;

  /// The room kept between the wheel and the window's edges.
  static const _margin = 12.0;

  Pool get _pool => widget.play.pool;

  @override
  void initState() {
    super.initState();
    _quality = widget.quality ?? _pool.defaultTierlistQuality;
  }

  @override
  void dispose() {
    _wheel?.remove();
    super.dispose();
  }

  void _save(Pool pool) => ref.read(poolsProvider.notifier).save(pool);

  /// Stands for the plain tags (the ones of no quality) as the wheel's
  /// choice: a card holds any number of them, each part toggling one.
  static const plainTags = '\u0000tags';

  bool get _plain => _quality == plainTags;

  /// The plain tags of the pool.
  List<String> get _plainTagNames => [for (final t in _pool.tags.keys) if (Pool.qualityOf(t) == null) t];

  List<String> get _values => switch (_quality) {
        null => const [],
        plainTags => _plainTagNames,
        final quality => _pool.orderedValuesOf(quality),
      };

  /// The parts [card] holds: its value of the quality (one at most), or
  /// its plain tags.
  List<String> _heldBy(CardData card) {
    final held = widget.play.tagsOfCard(card.id);
    return [for (final v in _values) if (held.contains(v)) v];
  }

  /// The value of the quality [card] holds, `null` for none.
  String? _valueOf(CardData card) => _heldBy(card).firstOrNull;

  /// A part as the user reads it: a value's name, or a tag's.
  String _labelOf(AppLocalizations l10n, String tag) =>
      _plain ? tagLabel(l10n, tag) : tagLabel(l10n, tag.substring(_quality!.length + 1));

  /// A part's color: a value's, or a tag's own (the palette's by rank).
  Color _colorOf(String tag) =>
      _plain ? (tagColor(_pool, tag) ?? defaultValueColor(_values.indexOf(tag))) : valueColor(_pool, tag);

  Future<void> _pickQuality() async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(l10n.tierlistQuality, style: Theme.of(context).textTheme.titleMedium)),
            for (final quality in _pool.qualities)
              ListTile(
                leading: Icon(quality == _quality ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                title: Text(qualityLabel(l10n, quality)),
                onTap: () => Navigator.pop(context, quality),
              ),
            // The plain tags, each toggled on its own.
            if (_plainTagNames.isNotEmpty)
              ListTile(
                key: const Key('wheelPlainTags'),
                leading: Icon(_plain ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                title: Text(l10n.poolTags),
                subtitle: Text(_plainTagNames.map((t) => tagLabel(l10n, t)).join(', ')),
                onTap: () => Navigator.pop(context, plainTags),
              ),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) setState(() => _quality = chosen);
  }

  void _undoLast() {
    if (_undo.isEmpty) return;
    final previous = _undo.removeLast();
    setState(() {});
    _save(previous.copyWith());
  }

  /// Gives [card] the value [tag] of the quality (its other value goes),
  /// or takes its value away with `null`; a plain tag is toggled.
  void _apply(CardData card, String? tag) {
    if (_plain) {
      if (tag == null) return;
      _undo.add(_pool);
      final held = _pool.tags[tag]?.cards ?? const <String>[];
      _save(held.contains(card.id)
          ? _pool.withTag(tag, held.where((id) => id != card.id))
          : _pool.withCardInTag(tag, card.id));
      return;
    }
    final current = _valueOf(card);
    if (tag == current) return;
    _undo.add(_pool);
    if (tag == null) {
      _save(_pool.withTag(current!, _pool.tags[current]!.cards.where((id) => id != card.id)));
    } else {
      _save(_pool.withCardInTag(tag, card.id));
    }
  }

  // --- The wheel, from press to release.

  void _open(CardData card, Offset at) {
    _held = card;
    _press = at;
    // The wheel whole within the window: moved in from an edge.
    final size = MediaQuery.sizeOf(context);
    final reach = _radius + 40 + _margin;
    double within(double v, double max) => max < 2 * reach ? max / 2 : v.clamp(reach, max - reach);
    _origin = Offset(within(at.dx, size.width), within(at.dy, size.height));
    _offset = at - _origin;
    _reached = false;
    _wheel = OverlayEntry(builder: (_) => _buildWheel());
    Overlay.of(context).insert(_wheel!);
  }

  void _move(Offset at) {
    if (_held == null) return;
    _offset = at - _origin;
    // Reached once the pointer left where it pressed for a part.
    if ((at - _press).distance >= 8 && _offset.distance >= _deadzone) _reached = true;
    _wheel?.markNeedsBuild();
  }

  void _release({bool cancel = false}) {
    final card = _held;
    if (card == null) return;
    final part = wheelPartAt(_offset, count: _values.length, deadzone: _deadzone);
    _wheel?.remove();
    _wheel = null;
    _held = null;
    if (cancel) return;
    // Releasing without having reached the wheel leaves the card as it
    // is; coming back to the middle from a part takes its value away.
    if (!_reached) return;
    _apply(card, part == null ? null : _values[part]);
  }

  Widget _buildWheel() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final card = _held!;
    final values = _values;
    final part = wheelPartAt(_offset, count: values.length, deadzone: _deadzone);
    final held = _heldBy(card);
    return Positioned(
      left: _origin.dx - _radius - 40,
      top: _origin.dy - _radius - 40,
      width: (_radius + 40) * 2,
      height: (_radius + 40) * 2,
      child: IgnorePointer(
        child: CustomPaint(
          key: const Key('tagWheel'),
          painter: _WheelPainter(
            labels: [for (final v in values) _labelOf(l10n, v)],
            colors: [for (final v in values) _colorOf(v)],
            highlighted: part,
            currentParts: {for (final v in held) values.indexOf(v)},
            radius: _radius,
            deadzone: _deadzone,
            centerLabel: null,
            textStyle: theme.textTheme.labelMedium!,
            onSurface: theme.colorScheme.onSurface,
            surface: theme.colorScheme.surface,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = dataLanguage(ref, context);
    final query = _query.trim().toLowerCase();
    final cards = [
      for (final e in widget.play.entries)
        if (query.isEmpty ||
            shownName(ref, e.card, language).toLowerCase().contains(query) ||
            e.card.id.toLowerCase().contains(query))
          e.card,
    ]..sort((a, b) => shownName(ref, a, language).compareTo(shownName(ref, b, language)));
    final quality = _quality;

    return Scaffold(
      appBar: AppBar(
        title: Text('${l10n.wheel} · ${_pool.name}'),
        actions: [
          IconButton(
            key: const Key('wheelUndo'),
            tooltip: l10n.undo,
            icon: const Icon(Icons.undo),
            onPressed: _undo.isEmpty ? null : _undoLast,
          ),
        ],
      ),
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undoLast,
          const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _undoLast,
        },
        child: Focus(
          autofocus: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ActionChip(
                      key: const Key('wheelQuality'),
                      avatar: const Icon(Icons.category_outlined, size: 18),
                      label: Text(
                          '${l10n.tierlistQuality}: ${switch (quality) { null => l10n.noQualityYet, plainTags => l10n.poolTags, final q => qualityLabel(l10n, q) }}'),
                      onPressed: _pickQuality,
                    ),
                    Text(l10n.wheelHint, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: SearchBar(
                  leading: const Icon(Icons.search),
                  hintText: l10n.searchCards,
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: _cardWidth,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: gameCardAspect(_pool.game) * 0.86,
                  ),
                  itemCount: cards.length,
                  itemBuilder: (context, i) {
                    final card = cards[i];
                    final held = _heldBy(card);
                    return _WheelCard(
                      key: ValueKey('wheelCard-${card.id}'),
                      card: card,
                      valueLabel: held.isEmpty ? null : held.map((v) => _labelOf(l10n, v)).join(', '),
                      valueColor: held.isEmpty ? null : _colorOf(held.first),
                      enabled: _values.isNotEmpty,
                      onPress: (at) => _open(card, at),
                      onMove: _move,
                      onRelease: () => _release(),
                      onCancel: () => _release(cancel: true),
                      onDetails: () => showCardDetails(context, card, poolId: _pool.id, play: widget.play),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card of the wheel mode: the card with its value under it; pressing
/// its middle opens the wheel, a right-click its details.
class _WheelCard extends StatelessWidget {
  const _WheelCard({
    super.key,
    required this.card,
    required this.valueLabel,
    required this.valueColor,
    required this.enabled,
    required this.onPress,
    required this.onMove,
    required this.onRelease,
    required this.onCancel,
    required this.onDetails,
  });

  final CardData card;
  final String? valueLabel;
  final Color? valueColor;
  final bool enabled;
  final void Function(Offset at) onPress;
  final void Function(Offset at) onMove;
  final VoidCallback onRelease;
  final VoidCallback onCancel;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = valueColor;
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => Listener(
              // The card under it takes no pointer: the whole box is the target.
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) {
                if (event.buttons == kSecondaryButton) {
                  onDetails();
                  return;
                }
                if (!enabled) return;
                // The middle of the card: the inner half each way.
                final box = constraints.biggest;
                final dx = (event.localPosition.dx - box.width / 2).abs();
                final dy = (event.localPosition.dy - box.height / 2).abs();
                if (dx <= box.width / 4 && dy <= box.height / 4) onPress(event.position);
              },
              onPointerMove: (event) => onMove(event.position),
              onPointerUp: (_) => onRelease(),
              onPointerCancel: (_) => onCancel(),
              child: IgnorePointer(child: CardTile(card: card, hideRarity: true)),
            ),
          ),
        ),
        SizedBox(
          height: 22,
          child: color == null
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.25),
                    border: Border.all(color: color),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Center(
                    child: Text(
                      valueLabel!,
                      key: ValueKey('wheelValue-${card.id}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// The wheel: one part per value around the middle, the one under the
/// pointer lit up, the card's current value outlined, the middle telling
/// what releasing there does.
class _WheelPainter extends CustomPainter {
  const _WheelPainter({
    required this.labels,
    required this.colors,
    required this.highlighted,
    required this.currentParts,
    required this.radius,
    required this.deadzone,
    required this.centerLabel,
    required this.textStyle,
    required this.onSurface,
    required this.surface,
  });

  final List<String> labels;
  final List<Color> colors;
  final int? highlighted;
  final Set<int> currentParts;
  final double radius;
  final double deadzone;
  final String? centerLabel;
  final TextStyle textStyle;
  final Color onSurface;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final count = labels.length;
    final sweep = 2 * math.pi / count;
    canvas.drawCircle(center, radius + 6, Paint()..color = Colors.black.withValues(alpha: 0.35));
    for (var i = 0; i < count; i++) {
      final lit = i == highlighted;
      // Parts centered on their angle, the first at the top.
      final start = -math.pi / 2 + i * sweep - sweep / 2;
      final outer = lit ? radius + 10 : radius;
      final path = Path()
        ..addArc(Rect.fromCircle(center: center, radius: outer), start, sweep)
        ..arcTo(Rect.fromCircle(center: center, radius: deadzone), start + sweep, -sweep, false)
        ..close();
      canvas.drawPath(path, Paint()..color = lit ? colors[i] : const Color(0xE62B2B36));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = currentParts.contains(i) ? 3 : 1
          ..color = currentParts.contains(i) ? colors[i] : const Color(0x66FFFFFF),
      );
      final angle = -math.pi / 2 + i * sweep;
      final at = center + Offset(math.cos(angle), math.sin(angle)) * ((outer + deadzone) / 2);
      _label(canvas, labels[i], at, lit ? textStyle.copyWith(fontWeight: FontWeight.bold) : textStyle,
          maxWidth: outer - deadzone + 10);
    }
    // The middle: no value, a cross, lit when the pointer is there.
    final none = highlighted == null;
    canvas.drawCircle(center, deadzone - 3, Paint()..color = none ? const Color(0xFF3A3A48) : const Color(0xE6202029));
    canvas.drawCircle(
      center,
      deadzone - 3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x66FFFFFF),
    );
    _label(canvas, centerLabel ?? '✕', center, textStyle.copyWith(color: Colors.white, fontSize: 18), maxWidth: deadzone * 2 - 8);
  }

  void _label(Canvas canvas, String text, Offset at, TextStyle style, {required double maxWidth}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(
          color: style.color ?? Colors.white,
          shadows: const [Shadow(color: Colors.black87, blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.highlighted != highlighted || old.labels != labels || old.currentParts != currentParts;
}
