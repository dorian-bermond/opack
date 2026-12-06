import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/card_languages.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/images/card_image_cache.dart';
import '../../card_info/data/card_info_repository.dart';
import '../../card_info/domain/card_info.dart';
import '../../card_render/card_renderer.dart';
import '../../catalog/domain/models.dart';
import '../../pools/data/pool_repository.dart';
import '../../pools/domain/play_pool.dart';
import '../data/card_text_repository.dart';
import '../domain/card_text.dart';

/// Lets the user pick a printing of [card] (its set code, as YGOPRODeck
/// lists them): the card takes that set code, the wording printed on that
/// printing in the data language when the texts know it, and is drawn
/// anew as its picture. Answers whether the pool changed.
Future<bool> pickCardVersion(BuildContext context, {required PlayPool play, required CardData card}) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (context) => _VersionPicker(play: play, card: card),
  );
  return changed ?? false;
}

/// The index of the version of [versions] printed on [code], `null` when
/// none records it (today's text then).
int? versionPrintedOn(List<TextVersion> versions, String code) {
  final at = versions.indexWhere((v) => v.printings.contains(code));
  return at < 0 ? null : at;
}

class _VersionPicker extends ConsumerStatefulWidget {
  const _VersionPicker({required this.play, required this.card});

  final PlayPool play;
  final CardData card;

  @override
  ConsumerState<_VersionPicker> createState() => _VersionPickerState();
}

class _VersionPickerState extends ConsumerState<_VersionPicker> {
  bool _busy = false;

  String get _passcode => widget.card.passcode!;

  /// The set code the card reads now: its custom one, its details', else
  /// its own print code.
  String get _current {
    final custom = widget.play.pool.customsOf(widget.card.id)['setCode'];
    if (custom is String && custom.isNotEmpty) return custom;
    final infos = ref.read(poolCardInfoProvider(widget.play.pool.id)).value?.infos;
    return switch (infos?[widget.card.id]) {
      YgoCardInfo(:final setCode?) => setCode,
      _ => widget.card.id,
    };
  }

  Future<void> _choose(CardPrinting printing) async {
    setState(() => _busy = true);
    final language = dataLanguage(ref, context);
    final pools = ref.read(poolsProvider.notifier);
    // The set code, and the wording printed on it in the data language.
    var pool = widget.play.pool.withCustom(widget.card.id, 'setCode', printing.code);
    final versions = ref.read(cardTextsProvider).value?[textKey(_passcode)]?[language];
    if (versions != null && versions.isNotEmpty) {
      ref.read(textPreferencesProvider.notifier).choose(_passcode, language, versionPrintedOn(versions, printing.code));
    }
    await pools.save(pool);
    if (!mounted) return;
    // Drawn anew, as its picture.
    final play = PlayPool.resolve(pool, sets: widget.play.sets, cubes: const {});
    final key = await renderCardPicture(context, ref, play: play, card: widget.card);
    if (key != null) {
      pool = pool.withArtwork(widget.card.id, renderedArtwork(key));
      await pools.save(pool);
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final found = ref.watch(ygoPrintingsProvider(_passcode));
    final printings = found.value ?? const <CardPrinting>[];
    final current = _current;
    return AlertDialog(
      key: const Key('versionPicker'),
      title: Text(l10n.swapArtwork),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.versionHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            if (found.isLoading || _busy) const LinearProgressIndicator(),
            if (_busy) Padding(padding: const EdgeInsets.only(top: 8), child: Text(l10n.rendering)),
            if (found.hasError)
              Text(l10n.versionsFailed, style: TextStyle(color: theme.colorScheme.error))
            else if (printings.isEmpty && !found.isLoading)
              Text(l10n.noVersionFound, style: theme.textTheme.bodySmall),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final printing in printings)
                    ListTile(
                      key: ValueKey('version-${printing.code}'),
                      dense: true,
                      enabled: !_busy,
                      selected: printing.code == current,
                      leading: Icon(printing.code == current ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                      title: Text(printing.code),
                      subtitle: Text([printing.setName, printing.rarity].where((s) => s.isNotEmpty).join(' · ')),
                      onTap: () => _choose(printing),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(l10n.cancel))],
    );
  }
}
