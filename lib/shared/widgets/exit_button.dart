import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// A red way out of a game in progress (a sealed pool, a draft), top right
/// in place of the back button: it says what is lost and asks before
/// leaving. [onExit] leaves; the route is popped without it.
class ExitButton extends StatelessWidget {
  const ExitButton({super.key, required this.message, this.onExit});

  final String message;
  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return IconButton(
      key: const Key('exitGame'),
      tooltip: l10n.exitGame,
      icon: const Icon(Icons.logout),
      color: theme.colorScheme.error,
      onPressed: () async {
        final sure = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            key: const Key('exitConfirm'),
            icon: Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
            title: Text(l10n.exitTitle),
            content: Text(message),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
              FilledButton(
                key: const Key('exitConfirmed'),
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                  foregroundColor: theme.colorScheme.onError,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.exitGame),
              ),
            ],
          ),
        );
        if (sure != true || !context.mounted) return;
        if (onExit case final onExit?) {
          onExit();
        } else {
          Navigator.of(context).maybePop();
        }
      },
    );
  }
}
