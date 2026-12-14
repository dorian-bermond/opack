import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/saved_setting.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/folding_card.dart';
import '../domain/draft_options.dart';

/// Each option of a draft, saved across launches: what was chosen for one
/// draft holds for the next.
final draftHistoryOptionProvider = NotifierProvider<SavedBool, bool>(() => SavedBool('draftOptionHistory'));
final draftWheelOptionProvider = NotifierProvider<SavedBool, bool>(() => SavedBool('draftOptionWheel'));
final draftOverviewOptionProvider = NotifierProvider<SavedBool, bool>(() => SavedBool('draftOptionOverview'));
final draftSynchronousOptionProvider = NotifierProvider<SavedBool, bool>(() => SavedBool('draftOptionSynchronous'));
final draftUndoOptionProvider = NotifierProvider<SavedBool, bool>(() => SavedBool('draftOptionUndo'));

/// The options as saved, together.
final draftOptionsProvider = Provider<DraftOptions>(
  (ref) => DraftOptions(
    history: ref.watch(draftHistoryOptionProvider),
    wheel: ref.watch(draftWheelOptionProvider),
    overview: ref.watch(draftOverviewOptionProvider),
    synchronous: ref.watch(draftSynchronousOptionProvider),
    undo: ref.watch(draftUndoOptionProvider),
  ),
);

/// The lobby's advanced settings: a switch per option of the draft, the
/// choices kept for the next one.
class DraftOptionsCard extends ConsumerWidget {
  const DraftOptionsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    Widget option(String key, String title, String hint, NotifierProvider<SavedBool, bool> provider) => SwitchListTile(
      key: Key('option-$key'),
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(hint),
      value: ref.watch(provider),
      onChanged: ref.read(provider.notifier).set,
    );
    return FoldingCard(
      key: const Key('advancedSection'),
      title: l10n.advancedSettings,
      initiallyExpanded: false,
      children: [
        option('history', l10n.draftHistory, l10n.draftHistoryHint, draftHistoryOptionProvider),
        option('wheel', l10n.draftWheelTitle, l10n.draftWheelHint, draftWheelOptionProvider),
        option('overview', l10n.poolsOverview, l10n.poolsOverviewHint, draftOverviewOptionProvider),
        option('synchronous', l10n.synchronousDraft, l10n.synchronousDraftHint, draftSynchronousOptionProvider),
        option('undo', l10n.undoPickTitle, l10n.undoPickHint, draftUndoOptionProvider),
      ],
    );
  }
}
