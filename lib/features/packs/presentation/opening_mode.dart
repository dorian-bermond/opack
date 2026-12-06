import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../core/settings/saved_setting.dart';

/// How a loose pack is revealed: every card face down in a grid, tapped one
/// by one; or a stack where swiping the top card away uncovers the next.
enum OpeningMode { grid, swipe }

/// The chosen [OpeningMode], saved across launches.
final openingModeProvider = NotifierProvider<SavedChoice<OpeningMode>, OpeningMode>(
  () => SavedChoice('openingMode', OpeningMode.values, OpeningMode.grid),
);

/// The order the cards of a sealed deal are revealed in: pack after pack,
/// slot after slot (the first card of every pack, then the second…), or
/// the best cards first.
enum SealedOrder { byBooster, bySlot, byQuality }

/// How fast the cards of a sealed deal turn on their own.
enum SealedPace { slow, steady, fast }

extension SealedPaceLabel on SealedPace {
  String label(AppLocalizations l10n) => switch (this) {
        SealedPace.slow => l10n.paceSlow,
        SealedPace.steady => l10n.paceSteady,
        SealedPace.fast => l10n.paceFast,
      };

  /// The time between two cards turned.
  Duration get every => switch (this) {
        SealedPace.slow => const Duration(milliseconds: 1500),
        SealedPace.steady => const Duration(milliseconds: 700),
        SealedPace.fast => const Duration(milliseconds: 250),
      };
}

