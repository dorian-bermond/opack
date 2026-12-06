import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/images/card_image_cache.dart';
import '../card_info/data/card_info_repository.dart';
import '../card_info/domain/card_info.dart';
import '../catalog/domain/models.dart';
import '../pools/domain/play_pool.dart';
import 'generated_card.dart';
import 'ygo_card_face.dart';

/// Draws [card] of [play] from its details, as the app shows it in the
/// data language, at the template's size, and keeps the picture in the
/// image cache: the key to show the card as (see [renderedArtwork]).
/// The card is drawn off screen for a few frames, its artwork fetched
/// first when it can be. `null` without details or a cache.
Future<String?> renderCardPicture(BuildContext context, WidgetRef ref, {required PlayPool play, required CardData card}) async {
  final cache = ref.read(cardImageCacheProvider);
  if (cache == null) return null;
  final infos = ref.read(poolCardInfoProvider(play.pool.id)).value?.infos;
  final info = play.customizedInfo(card.id, readLocalizedYgoInfo(ref, card, infos?[card.id]));
  if (info is! YgoCardInfo) return null;
  // The artwork first, so the picture has it.
  final source = ygoArtworkSource(card);
  if (source != null) {
    try {
      await ref.read(cardImageProvider(source).future).timeout(const Duration(seconds: 8));
    } on Object {
      // Drawn without it.
    }
  }
  if (!context.mounted) return null;
  final key = GlobalKey();
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      // Out of sight, drawn all the same.
      left: -YgoCardFace.width - 100,
      top: 0,
      width: YgoCardFace.width,
      height: YgoCardFace.height,
      child: RepaintBoundary(
        key: key,
        child: GeneratedYgoCard(
          card: card,
          info: info,
          code: info.setCode ?? card.id,
          sharp: true,
        ),
      ),
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
  try {
    // Two frames: the first lays it out, the second paints its picture.
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    final boundary = key.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) return null;
    final name = 'render-${play.pool.id}-${card.id}-${DateTime.now().millisecondsSinceEpoch}'
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    await cache.store(name, bytes.buffer.asUint8List());
    return name;
  } finally {
    entry.remove();
    entry.dispose();
  }
}
