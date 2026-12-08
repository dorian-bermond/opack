import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/protocol.dart';

/// The people and bots seated in a room, [self] marked.
class PlayersList extends StatelessWidget {
  const PlayersList({super.key, required this.players, this.self});

  final List<RoomPlayer> players;
  final int? self;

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
                ? Text(l10n.bot)
                : p.connected
                    ? null
                    : Text(l10n.disconnected, style: TextStyle(color: theme.colorScheme.error)),
            // Who said they are ready for the host to start.
            trailing: p.bot
                ? null
                : p.ready
                    ? Icon(Icons.check_circle,
                        key: ValueKey('ready-${p.seat}'), color: theme.colorScheme.primary, semanticLabel: l10n.ready)
                    : Icon(Icons.hourglass_empty,
                        key: ValueKey('notReady-${p.seat}'),
                        color: theme.colorScheme.outline,
                        semanticLabel: l10n.notReady),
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
  });

  final List<RoomPlayer> players;
  final int? self;

  /// The seat picked first for a swap, ringed until the second is tapped.
  final int? selected;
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
                      child: Icon(
                        p.bot ? Icons.smart_toy : Icons.person,
                        key: ValueKey('seatIcon-${p.seat}-${p.bot ? 'bot' : 'person'}'),
                        color: Colors.black87,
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
                    border: Border.all(color: color == current ? Colors.black : Colors.black26, width: color == current ? 3 : 1),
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
