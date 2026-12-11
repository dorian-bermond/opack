import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../card_text/data/card_text_repository.dart';
import '../../sealed/presentation/sealed_screen.dart';
import '../../draft/presentation/draft_pool_panel.dart';
import '../data/room_client.dart';
import 'draft_table_view.dart';
import 'room_widgets.dart';

/// Joins a room hosted on the local network: one's name, the host's
/// address and the room code, then the lobby and the game as the host
/// runs it.
class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({super.key});

  @override
  ConsumerState<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends ConsumerState<JoinScreen> {
  /// The piles as sorted, the same from the first pick to the draft complete.
  final _draftLayout = DraftPoolLayout();

  static const _nameKey = 'playerName';

  late final _name = TextEditingController(text: ref.read(sharedPreferencesProvider).getString(_nameKey) ?? '');
  final _address = TextEditingController();
  final _code = TextEditingController();
  RoomClient? _client;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _code.dispose();
    _client?.close();
    super.dispose();
  }

  Future<void> _connect() async {
    final name = _name.text.trim();
    final address = _address.text.trim();
    final code = _code.text.trim().toUpperCase();
    if (name.isEmpty || address.isEmpty || code.isEmpty) return;
    await ref.read(sharedPreferencesProvider).setString(_nameKey, name);
    final client = RoomClient();
    setState(() => _client = client);
    await client.connect(address, name: name, code: code);
  }

  void _leave() {
    _client?.close();
    setState(() => _client = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final client = _client;
    if (client == null) return _form(context, l10n);
    return ValueListenableBuilder<ClientState>(
      valueListenable: client.state,
      builder: (context, state, _) => switch (state.status) {
        ClientStatus.connecting => Scaffold(
          appBar: AppBar(title: Text(l10n.joinRoom)),
          body: const Center(child: CircularProgressIndicator()),
        ),
        ClientStatus.lobby => Scaffold(
          appBar: AppBar(title: Text(state.poolName ?? l10n.joinRoom)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(l10n.waitingForHost, key: const Key('waitingForHost')),
              const SizedBox(height: 12),
              Center(
                child: SeatTable(
                  players: state.players,
                  self: state.seat,
                  onSeatHold: (seat) async {
                    // One's own color only.
                    if (seat != state.seat) return;
                    final color = await pickSeatColor(
                      context,
                      taken: {
                        for (final p in state.players)
                          if (p.seat != seat) p.color,
                      },
                      current: state.players.where((p) => p.seat == seat).firstOrNull?.color,
                    );
                    if (color != null) client.setColor(color);
                  },
                ),
              ),
              Text(l10n.seatColorHint, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              PlayersList(players: state.players, self: state.seat),
              const SizedBox(height: 16),
              // Tells the host one is set: the game starts once everyone is.
              Builder(
                builder: (context) {
                  final ready = state.players.where((p) => p.seat == state.seat).firstOrNull?.ready ?? false;
                  return FilledButton.tonalIcon(
                    key: const Key('readyToggle'),
                    icon: Icon(ready ? Icons.check_circle : Icons.radio_button_unchecked),
                    label: Text(ready ? l10n.ready : l10n.readyAsk),
                    onPressed: () => client.setReady(!ready),
                  );
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: _leave, child: Text(l10n.leaveRoom)),
            ],
          ),
        ),
        ClientStatus.sealed => SealedView(
          title: state.poolName ?? l10n.sealedPool,
          subtitle: l10n.packsCount(state.packs!.length),
          deal: () => state.packs!,
          canRedeal: false,
          overview: state.sealedOverview,
        ),
        ClientStatus.draft => DraftTableView(
          seat: state.draft,
          onPick: client.pick,
          label: state.poolName ?? '',
          layout: _draftLayout,
          players: state.players,
          onUndo: client.undo,
        ),
        ClientStatus.error || ClientStatus.closed => Scaffold(
          appBar: AppBar(title: Text(l10n.joinRoom)),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  state.status == ClientStatus.closed
                      ? l10n.roomClosed
                      : l10n.connectionFailed(_reason(l10n, state.error)),
                  key: const Key('joinError'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _leave, child: Text(l10n.joinAgain)),
              ],
            ),
          ),
        ),
      },
    );
  }

  String _reason(AppLocalizations l10n, String? error) => switch (error) {
    'code' => l10n.wrongRoomCode,
    'started' => l10n.roomStarted,
    final e? => e,
    null => '',
  };

  Widget _form(BuildContext context, AppLocalizations l10n) => Scaffold(
    appBar: AppBar(title: Text(l10n.joinRoom)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(l10n.joinRoomHint),
        const SizedBox(height: 16),
        TextField(
          key: const Key('joinName'),
          controller: _name,
          decoration: InputDecoration(labelText: l10n.yourName, border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('joinAddress'),
          controller: _address,
          decoration: InputDecoration(
            labelText: l10n.roomAddress,
            hintText: '192.168.1.10:51234',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('joinCode'),
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(labelText: l10n.roomCode, border: const OutlineInputBorder()),
          onSubmitted: (_) => _connect(),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('joinConnect'),
          icon: const Icon(Icons.login),
          label: Text(l10n.joinRoom),
          onPressed: _connect,
        ),
      ],
    ),
  );
}
