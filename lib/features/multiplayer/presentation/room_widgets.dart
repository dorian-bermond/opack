import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/card_languages.dart';
import '../../../l10n/app_localizations.dart';
import '../../card_info/domain/card_info.dart';
import '../../card_info/presentation/labels.dart';
import '../../card_text/presentation/card_details_sheet.dart';
import '../../catalog/domain/models.dart';
import '../domain/bot_picker.dart';
import '../domain/protocol.dart';

/// The people and bots seated in a room, [self] marked; given [onTune],
/// each bot offers to set what it leans towards, the [biased] ones shown
/// as leaning already.
class PlayersList extends StatelessWidget {
  const PlayersList({
    super.key,
    required this.players,
    this.self,
    this.onTune,
    this.biased = const {},
    this.leanings = const {},
    this.canTune = true,
  });

  final List<RoomPlayer> players;
  final int? self;
  final void Function(int seat)? onTune;
  final Set<int> biased;

  /// What each bot leans towards, in a line under its name.
  final Map<int, String> leanings;

  /// Whether the bots may be tuned now (not before a pool is chosen).
  final bool canTune;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.players, style: theme.textTheme.labelLarge),
        for (final p in players)
          ListTile(
            key: ValueKey('player-${p.seat}'),
            dense: true,
            leading: CircleAvatar(
              radius: 14,
              backgroundColor: Color(p.color),
              child: Icon(p.bot ? Icons.smart_toy_outlined : Icons.person_outline, size: 16, color: Colors.black87),
            ),
            title: Text(p.name + (p.seat == self ? ' (${l10n.you})' : '')),
            subtitle: p.bot
                ? Text(leanings[p.seat] ?? l10n.bot, key: ValueKey('leaning-${p.seat}'))
                : p.connected
                ? null
                : Text(l10n.disconnected, style: TextStyle(color: theme.colorScheme.error)),
            // Who said they are ready for the host to start; a bot, how it
            // leans.
            trailing: p.bot
                ? (onTune == null
                      ? null
                      : IconButton(
                          key: ValueKey('tuneBot-${p.seat}'),
                          tooltip: l10n.botBias,
                          icon: Icon(
                            biased.contains(p.seat) ? Icons.tune : Icons.tune_outlined,
                            color: biased.contains(p.seat) ? theme.colorScheme.primary : null,
                          ),
                          onPressed: canTune ? () => onTune!(p.seat) : null,
                        ))
                : p.ready
                ? Icon(
                    Icons.check_circle,
                    key: ValueKey('ready-${p.seat}'),
                    color: theme.colorScheme.primary,
                    semanticLabel: l10n.ready,
                  )
                : Icon(
                    Icons.hourglass_empty,
                    key: ValueKey('notReady-${p.seat}'),
                    color: theme.colorScheme.outline,
                    semanticLabel: l10n.notReady,
                  ),
          ),
      ],
    );
  }
}

/// The table: every seat around a circle in seat order, the way the
/// packs pass on the first round drawn in the middle; each seat holds a
/// person (a bust) or a bot (a robot) in its color, named below. A tap
/// on a seat, [onSeatTap], and a long press, [onSeatHold], are the
/// host's to swap seats and pick colors.
class SeatTable extends StatelessWidget {
  const SeatTable({
    super.key,
    required this.players,
    this.self,
    this.selected,
    this.onSeatTap,
    this.onSeatHold,
    this.size = 300,
    this.ticked = const {},
  });

  final List<RoomPlayer> players;
  final int? self;

  /// The seat picked first for a swap, ringed until the second is tapped.
  final int? selected;

  /// Seats shown with a green tick: the people done with their pick.
  final Set<int> ticked;
  final void Function(int seat)? onSeatTap;
  final void Function(int seat)? onSeatHold;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final seats = [...players]..sort((a, b) => a.seat - b.seat);
    final radius = size / 2 - 36;
    return SizedBox(
      key: const Key('seatTable'),
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The table top, and the way the packs go on round one: to the
          // next seat, clockwise here.
          Container(
            width: radius * 2 - 40,
            height: radius * 2 - 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: theme.colorScheme.surfaceContainerHighest),
          ),
          Tooltip(
            message: l10n.passDirection,
            child: Icon(Icons.rotate_right, size: 40, color: theme.colorScheme.outline),
          ),
          for (final (i, p) in seats.indexed)
            Positioned(
              left: size / 2 + radius * cos(-pi / 2 + 2 * pi * i / seats.length) - 32,
              top: size / 2 + radius * sin(-pi / 2 + 2 * pi * i / seats.length) - 32,
              width: 64,
              height: 72,
              child: GestureDetector(
                key: ValueKey('seat-${p.seat}'),
                onTap: onSeatTap == null ? null : () => onSeatTap!(p.seat),
                onLongPress: onSeatHold == null ? null : () => onSeatHold!(p.seat),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(p.color),
                        border: Border.all(
                          color: p.seat == selected ? theme.colorScheme.primary : theme.colorScheme.outline,
                          width: p.seat == selected ? 4 : 1,
                        ),
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Center(
                            child: Icon(
                              p.bot ? Icons.smart_toy : Icons.person,
                              key: ValueKey('seatIcon-${p.seat}-${p.bot ? 'bot' : 'person'}'),
                              color: Colors.black87,
                            ),
                          ),
                          if (ticked.contains(p.seat))
                            Positioned(
                              right: -6,
                              bottom: -6,
                              child: CircleAvatar(
                                key: ValueKey('seatTick-${p.seat}'),
                                radius: 10,
                                backgroundColor: Colors.green,
                                child: const Icon(Icons.check, size: 14, color: Colors.white),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      p.seat == self ? l10n.you : p.name,
                      style: theme.textTheme.labelSmall,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Asks for a color of the palette not held by another seat ([taken]);
/// null when dismissed.
Future<int?> pickSeatColor(BuildContext context, {required Set<int> taken, int? current}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<int>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.pickColor),
      content: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final color in seatPalette)
            InkWell(
              key: ValueKey('color-$color'),
              onTap: taken.contains(color) && color != current ? null : () => Navigator.pop(context, color),
              customBorder: const CircleBorder(),
              child: Opacity(
                opacity: taken.contains(color) && color != current ? 0.25 : 1,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(color),
                    border: Border.all(
                      color: color == current ? Colors.black : Colors.black26,
                      width: color == current ? 3 : 1,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel))],
    ),
  );
}

/// Asks what a bot leans towards: the colors it favors, how strongly, and
/// cards it forces, found by name among [cards]; null when dismissed.
Future<BotBias?> botBiasDialog(
  BuildContext context, {
  required BotBias current,
  required List<CardData> cards,
  List<String> tags = const [],
  Game? game,
  MtgCardInfo? Function(CardData card)? infoOf,
}) => showDialog<BotBias>(
  context: context,
  builder: (context) => _BotBiasDialog(current: current, cards: cards, tags: tags, game: game, infoOf: infoOf),
);

class _BotBiasDialog extends ConsumerStatefulWidget {
  const _BotBiasDialog({required this.current, required this.cards, this.tags = const [], this.game, this.infoOf});

  final BotBias current;
  final List<CardData> cards;

  /// The pools' tags the bot may favor.
  final List<String> tags;
  final Game? game;
  final MtgCardInfo? Function(CardData card)? infoOf;

  @override
  ConsumerState<_BotBiasDialog> createState() => _BotBiasDialogState();
}

class _BotBiasDialogState extends ConsumerState<_BotBiasDialog> {
  late var _bias = widget.current;
  String _search = '';

  /// The bot's name: made up from its leaning until the host writes one.
  late final _name = TextEditingController(text: widget.current.name ?? '');
  late bool _nameEdited = widget.current.name != null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// A change of leaning: the name follows unless the host wrote it.
  void _lean(BotBias next) => setState(() {
    _bias = next;
    if (!_nameEdited) {
      _name.text = botAutoName(AppLocalizations.of(context), next, nameOf: _cardName) ?? '';
    }
  });

  String _cardName(String id) {
    final card = widget.cards.where((c) => c.id == id).firstOrNull;
    return card == null ? id : shownName(ref, card, dataLanguage(ref, context));
  }

  /// What the dialog answers: the leaning, named as the field reads.
  BotBias get _result {
    final name = _name.text.trim();
    return name.isEmpty ? _bias.unnamed() : _bias.copyWith(name: name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = dataLanguage(ref, context);
    String nameOf(CardData c) => shownName(ref, c, language);
    final byId = {for (final c in widget.cards) c.id: c};
    final query = _search.trim().toLowerCase();
    final found = query.length < 2
        ? const <CardData>[]
        : widget.cards
              .where((c) => !_bias.cards.contains(c.id) && nameOf(c).toLowerCase().contains(query))
              .take(8)
              .toList();
    return AlertDialog(
      title: Text(l10n.botBias),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('biasName'),
                controller: _name,
                decoration: InputDecoration(
                  isDense: true,
                  labelText: l10n.botName,
                  hintText: l10n.botNameHint,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => _nameEdited = true,
              ),
              const SizedBox(height: 12),
              // Colors are Magic's; the pool's tags serve every game.
              if (widget.game == null || widget.game == Game.mtg) ...[
                Text(l10n.botColors, style: theme.textTheme.labelLarge),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  children: [
                    for (final c in const ['W', 'U', 'B', 'R', 'G'])
                      FilterChip(
                        key: ValueKey('biasColor-$c'),
                        label: Text(valueLabel(l10n, c, game: Game.mtg)),
                        selected: _bias.colors.contains(c),
                        onSelected: (on) {
                          final next = {..._bias.colors};
                          on ? next.add(c) : next.remove(c);
                          _lean(_bias.copyWith(colors: next));
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              if (widget.tags.isNotEmpty) ...[
                Text(l10n.botTags, style: theme.textTheme.labelLarge),
                Text(l10n.botTagsHint, style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final tag in widget.tags)
                      FilterChip(
                        key: ValueKey('biasTag-$tag'),
                        label: Text(tagLabel(l10n, tag)),
                        selected: _bias.tags.contains(tag),
                        onSelected: (on) {
                          final next = {..._bias.tags};
                          on ? next.add(tag) : next.remove(tag);
                          _lean(_bias.copyWith(tags: next));
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Text(l10n.botStrength, style: theme.textTheme.labelLarge),
              Slider(
                key: const Key('biasStrength'),
                min: 0.1,
                max: 1,
                value: _bias.strength.clamp(0.1, 1.0),
                onChanged: (v) => _lean(_bias.copyWith(strength: v)),
              ),
              Text(l10n.botForced, style: theme.textTheme.labelLarge),
              Text(l10n.botForcedHint, style: theme.textTheme.bodySmall),
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final id in _bias.cards)
                    if (byId[id] case final card?)
                      InputChip(
                        key: ValueKey('biasCard-$id'),
                        label: Text(nameOf(card)),
                        onDeleted: () => _lean(_bias.copyWith(cards: {..._bias.cards}..remove(id))),
                      ),
                ],
              ),
              TextField(
                key: const Key('biasSearch'),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  hintText: l10n.botSearchCards,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (text) => setState(() => _search = text),
              ),
              for (final card in found)
                ListTile(
                  key: ValueKey('biasFound-${card.id}'),
                  dense: true,
                  title: Text(nameOf(card)),
                  subtitle: Text(cardInfoLine(widget.infoOf?.call(card)) ?? ''),
                  onTap: () {
                    _search = '';
                    _lean(_bias.copyWith(cards: {..._bias.cards, card.id}));
                  },
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('biasClear'),
          onPressed: () => Navigator.pop(context, const BotBias()),
          child: Text(l10n.botNoBias),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          key: const Key('biasApply'),
          onPressed: () => Navigator.pop(context, _result),
          child: Text(l10n.apply),
        ),
      ],
    );
  }
}

/// What a leaning goes by: the first of its colors, tags or forced cards
/// (the first of them named by [nameOf]), the thing it leans towards.
String? _leaningThing(AppLocalizations l10n, BotBias bias, {required String Function(String id) nameOf}) {
  if (bias.colors.isNotEmpty) {
    return [
      for (final c in const ['W', 'U', 'B', 'R', 'G'])
        if (bias.colors.contains(c)) valueLabel(l10n, c, game: Game.mtg),
    ].join('-');
  }
  if (bias.tags.isNotEmpty) return tagLabel(l10n, bias.tags.first);
  if (bias.cards.isNotEmpty) return nameOf(bias.cards.first);
  return null;
}

/// A name made up from a leaning, by how strong it is: "White-obsessed",
/// "Rare fan", "Bolt-curious"; null when it leans nowhere.
String? botAutoName(AppLocalizations l10n, BotBias bias, {required String Function(String id) nameOf}) {
  final thing = _leaningThing(l10n, bias, nameOf: nameOf);
  if (thing == null) return null;
  return switch (bias.degree) {
    0 => l10n.botNameSlight(thing),
    1 => l10n.botNamePlain(thing),
    _ => l10n.botNameStrong(thing),
  };
}

/// A leaning in a line: how strongly, what colors, what tags, what cards.
String? botLeaningLine(AppLocalizations l10n, BotBias bias, {required String Function(String id) nameOf}) {
  if (bias.colors.isEmpty && bias.tags.isEmpty && bias.cards.isEmpty) return null;
  final how = switch (bias.degree) {
    0 => l10n.leansSlightly,
    1 => l10n.leansPlainly,
    _ => l10n.leansStrongly,
  };
  final parts = [
    if (bias.colors.isNotEmpty)
      [
        for (final c in const ['W', 'U', 'B', 'R', 'G'])
          if (bias.colors.contains(c)) valueLabel(l10n, c, game: Game.mtg),
      ].join(', '),
    if (bias.tags.isNotEmpty) bias.tags.map((t) => tagLabel(l10n, t)).join(', '),
    if (bias.cards.isNotEmpty) l10n.forcesCards(bias.cards.map(nameOf).join(', ')),
  ];
  return '$how ${parts.join(' · ')}';
}
