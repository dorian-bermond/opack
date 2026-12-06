import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Says what leaving a game in progress loses ([message]) and asks;
/// answers whether to leave.
Future<bool> confirmExit(BuildContext context, String message) async {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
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
  return sure ?? false;
}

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
    return IconButton(
      key: const Key('exitGame'),
      tooltip: l10n.exitGame,
      icon: const Icon(Icons.logout),
      color: Theme.of(context).colorScheme.error,
      onPressed: () async {
        if (!await confirmExit(context, message) || !context.mounted) return;
        if (onExit case final onExit?) {
          onExit();
        } else {
          // Asked already: past the [ExitGuard], which would ask again.
          Navigator.of(context).pop();
        }
      },
    );
  }
}

/// Makes every other way back out of a game in progress (the system's back
/// button or gesture, a mouse's back button, a shortcut) ask as the
/// [ExitButton] does, with the same [message], instead of leaving at once.
class ExitGuard extends StatefulWidget {
  const ExitGuard({super.key, required this.message, required this.child});

  final String message;
  final Widget child;

  @override
  State<ExitGuard> createState() => _ExitGuardState();
}

class _ExitGuardState extends State<ExitGuard> {
  /// Whether the question is on screen: a second back press does not ask twice.
  bool _asking = false;

  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    final leave = await confirmExit(context, widget.message);
    _asking = false;
    if (leave && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _ask();
        },
        child: widget.child,
      );
}
