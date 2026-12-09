import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../l10n/app_localizations.dart';
import '../../pools/domain/pool.dart';
import '../domain/play_setup.dart';

/// Who plays: alone against bots, several at this device in turn, or a
/// room others join.
enum PlayWho { solo, hotseat, online }

/// The Play page: who plays, then on to a room, where the game itself
/// (draft or sealed, from where) is set; others may join whoever plays.
class PlayScreen extends StatefulWidget {
  const PlayScreen({super.key});

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  PlayWho _who = PlayWho.solo;
  int _players = 2;

  void _start(BuildContext context) {
    final setup = PlaySetup(kind: FormatKind.draft, players: _who == PlayWho.hotseat ? _players : 1);
    context.go(Uri(path: '$playPath/room', queryParameters: setup.toQuery()).toString());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.play)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.playWho, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<PlayWho>(
            key: const Key('playWho'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: PlayWho.solo, icon: const Icon(Icons.person), label: Text(l10n.playSolo)),
              ButtonSegment(value: PlayWho.hotseat, icon: const Icon(Icons.group), label: Text(l10n.playHotseat)),
              ButtonSegment(value: PlayWho.online, icon: const Icon(Icons.wifi_tethering), label: Text(l10n.playOnline)),
            ],
            selected: {_who},
            onSelectionChanged: (s) => setState(() => _who = s.single),
          ),
          const SizedBox(height: 4),
          Text(
            switch (_who) {
              PlayWho.solo => l10n.playSoloHint,
              PlayWho.hotseat => l10n.playHotseatHint,
              PlayWho.online => l10n.playOnlineHint,
            },
            style: theme.textTheme.bodySmall,
          ),
          if (_who == PlayWho.hotseat) ...[
            const SizedBox(height: 12),
            Row(
              key: const Key('playPlayers'),
              children: [
                Expanded(child: Text(l10n.players)),
                IconButton(
                  key: const Key('playPlayers-less'),
                  icon: const Icon(Icons.remove),
                  onPressed: _players > 2 ? () => setState(() => _players--) : null,
                ),
                Text('$_players', key: const Key('playPlayers-value')),
                IconButton(
                  key: const Key('playPlayers-more'),
                  icon: const Icon(Icons.add),
                  onPressed: _players < 8 ? () => setState(() => _players++) : null,
                ),
              ],
            ),
          ],
          if (_who == PlayWho.online)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('playJoin'),
                icon: const Icon(Icons.login),
                label: Text(l10n.joinRoom),
                onPressed: () => context.go(joinPath),
              ),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            key: const Key('playStart'),
            icon: const Icon(Icons.play_arrow),
            label: Text(l10n.startPlaying),
            onPressed: () => _start(context),
          ),
        ],
      ),
    );
  }
}
