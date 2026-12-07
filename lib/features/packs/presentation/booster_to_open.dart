import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/saved_setting.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/booster_cover.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../catalog/domain/models.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/domain/pool.dart';
import 'sealed_pack.dart';

/// Whether the boosters of a sealed deal and of a draft are opened by hand,
/// one by one, as a loose pack is (the default), saved across launches;
/// off, their cards show at once.
final openBoostersProvider = NotifierProvider<SavedBool, bool>(() => SavedBool('openBoosters'));

/// Whether a sealed deal opened booster by booster waits, each booster
/// seen, for the player to call the next one; off (the default), the next
/// comes by itself once every card of the one in hand shows.
final stopAfterBoosterProvider =
    NotifierProvider<SavedBool, bool>(() => SavedBool('stopAfterBooster', fallback: false));

/// A sealed booster filling the room it is given, opened by a tap or by a
/// slash started anywhere around it: the pool's own pack picture when
/// [play] is known, else a plain pack showing [label].
class BoosterToOpen extends ConsumerStatefulWidget {
  const BoosterToOpen({
    super.key,
    required this.label,
    required this.game,
    required this.onOpen,
    this.play,
    this.onTear,
    this.packKey,
    this.enabled = true,
    this.above = const [],
    this.below = const [],
  });

  final String label;
  final Game game;

  /// The pool the booster is dealt from, for its picture.
  final PlayPool? play;

  /// Fires once the pack is fully open.
  final VoidCallback onOpen;

  /// Fires as the pack tears, answering what shows inside (see [SealedPack.onTear]).
  final Widget? Function()? onTear;

  /// Tells one booster from the next: a new key brings a new sealed pack.
  final Key? packKey;
  final bool enabled;

  /// What stands above the pack, and below the hint under it.
  final List<Widget> above;
  final List<Widget> below;

  @override
  ConsumerState<BoosterToOpen> createState() => _BoosterToOpenState();
}

class _BoosterToOpenState extends ConsumerState<BoosterToOpen> {
  /// Relays a slash started anywhere around to the pack.
  final _slash = SlashController();

  @override
  void dispose() {
    _slash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pool = widget.play;
    final booster = switch (pool?.pool.layout) {
      BoosterLayout(:final booster) => booster,
      _ => null,
    };
    // The pack takes the shape of its picture, so the cards inside match it.
    final cover = coverPicture(ref, context,
        set: pool?.layoutSet, booster: booster, custom: pool?.pool.cover, printed: pool?.pool.coverPrinted ?? false);
    final aspect = packAspectOf(ref, cover);
    return LayoutBuilder(builder: (context, constraints) {
      // The pack takes the height left by the texts around it.
      final packHeight = (constraints.maxHeight - 190).clamp(120.0, 720.0);
      final packWidth = (packHeight * aspect).clamp(80.0, (constraints.maxWidth - 32).clamp(80.0, double.infinity));
      // A slash may start anywhere: the whole area relays it.
      return GestureDetector(
        key: const Key('slashArea'),
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) => _slash.start(d.globalPosition),
        onPanUpdate: (d) => _slash.move(d.globalPosition),
        onPanEnd: (_) => _slash.end(),
        child: Center(
          // Never scrolled: only spared an overflow where the room is short.
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...widget.above,
                SealedPack(
                  key: widget.packKey,
                  width: packWidth,
                  height: packWidth / aspect,
                  cardAspect: gameCardAspect(widget.game),
                  enabled: widget.enabled,
                  onOpen: widget.onOpen,
                  controller: _slash,
                  onTear: widget.onTear,
                  child: BoosterCover(
                    set: pool?.layoutSet,
                    label: widget.label,
                    booster: booster,
                    custom: pool?.pool.cover,
                    printed: pool?.pool.coverPrinted ?? false,
                    width: packWidth,
                    height: packWidth / aspect,
                  ),
                ),
                const SizedBox(height: 16),
                Text(l10n.tapToOpen, textAlign: TextAlign.center),
                ...widget.below,
              ],
            ),
          ),
        ),
      );
    });
  }
}
