import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/exit_button.dart';

/// Between two players sharing a device: a screen hiding what the last
/// one saw, until the next takes the device and asks to be shown.
class HotseatCover extends StatelessWidget {
  const HotseatCover({
    super.key,
    required this.player,
    required this.players,
    required this.onShow,
    this.exitMessage,
    this.detail,
  });

  /// The player up next, from 1, of [players].
  final int player;
  final int players;
  final VoidCallback onShow;
  final String? exitMessage;

  /// A line under the name: what awaits them.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l10n.playerTurn(player, players)),
        actions: [if (exitMessage case final message?) ExitButton(message: message)],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.visibility_off_outlined, size: 48),
              const SizedBox(height: 16),
              Text(l10n.playerTurn(player, players), style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(l10n.takeDevice, textAlign: TextAlign.center),
              if (detail case final line?) ...[
                const SizedBox(height: 8),
                Text(line, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                key: const Key('hotseatShow'),
                icon: const Icon(Icons.visibility),
                label: Text(l10n.showMe),
                onPressed: onShow,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
