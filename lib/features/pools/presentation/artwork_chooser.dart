import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/images/artwork_search.dart';
import '../../../shared/images/card_image_cache.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../catalog/domain/models.dart';

/// The answer of [chooseYgoArtwork] when the user wants a picture of their own.
const uploadArtworkChoice = '\u0000upload';

/// Lets the user pick the artwork a drawn Yu-Gi-Oh! card shows: one of the
/// card's artworks YGOPRODeck knows (its alternate arts), shown square
/// as on the card, the [current] one marked, or a picture of their own.
/// Answers the artwork key picked, [uploadArtworkChoice] for one of the
/// user's own, `null` when nothing is picked.
Future<String?> chooseYgoArtwork(BuildContext context, {required CardData card, required String? current}) =>
    showDialog<String>(
      context: context,
      builder: (context) => _ArtworkChooser(card: card, current: current),
    );

class _ArtworkChooser extends ConsumerWidget {
  const _ArtworkChooser({required this.card, required this.current});

  final CardData card;
  final String? current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // The artworks YGOPRODeck draws the card with: numbered, one per art.
    final passcode = card.passcode;
    final found = passcode == null
        ? const AsyncValue<List<Artwork>>.data([])
        : ref.watch(ygoArtworksProvider(passcode));
    final artworks = [
      for (final artwork in found.value ?? const <Artwork>[])
        if (int.tryParse(artwork.key) != null) artwork.key,
    ];
    final shown = current ?? card.passcode;
    return AlertDialog(
      key: const Key('artworkChooser'),
      title: Text(l10n.chooseArtwork),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (found.isLoading) const LinearProgressIndicator(),
            if (found.hasError)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(l10n.artworksFailed, style: TextStyle(color: theme.colorScheme.error)),
                    ),
                    TextButton(
                      onPressed: passcode == null ? null : () => ref.invalidate(ygoArtworksProvider(passcode)),
                      child: Text(l10n.joinAgain),
                    ),
                  ],
                ),
              )
            else if (artworks.isEmpty && !found.isLoading)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(l10n.noArtworkFound, style: theme.textTheme.bodySmall),
              ),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 110,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: artworks.length + 1,
                itemBuilder: (context, i) {
                  if (i == artworks.length) {
                    // A picture of one's own, last.
                    return _Tile(
                      key: const Key('uploadArtworkTile'),
                      chosen: customArtworkKey(current) != null,
                      onTap: () => Navigator.pop(context, uploadArtworkChoice),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.add_photo_alternate_outlined),
                          const SizedBox(height: 4),
                          Text(l10n.uploadArtwork, textAlign: TextAlign.center, style: theme.textTheme.labelSmall),
                        ],
                      ),
                    );
                  }
                  final key = artworks[i];
                  final source = ygoArtworkSource(card.withArtwork(key))!;
                  final file = ref.watch(cardImageProvider(source)).value;
                  final previewSize = ref.watch(cardHoverPreviewSizeProvider);
                  // Hovered, the artwork shows large, as a card does.
                  return HoverPreview(
                    enabled: file != null && previewSize != HoverPreviewSize.none,
                    size: previewSize,
                    image: file,
                    ratio: 1,
                    child: _Tile(
                      key: ValueKey('artwork-$key'),
                      chosen: key == shown,
                      onTap: () => Navigator.pop(context, key),
                      child: file == null
                          ? const Center(child: Icon(Icons.image_outlined))
                          : Image.file(file, fit: BoxFit.cover),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel))],
    );
  }
}

/// A square to pick, outlined when it is the one shown.
class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.chosen, required this.onTap, required this.child});

  final bool chosen;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: chosen ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
            width: chosen ? 3 : 1,
          ),
        ),
        child: ClipRRect(borderRadius: BorderRadius.circular(6), child: child),
      ),
    );
  }
}
