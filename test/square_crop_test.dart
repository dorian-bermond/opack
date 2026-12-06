import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/shared/images/card_image_cache.dart';
import 'package:opack/shared/images/square_crop_dialog.dart';

void main() {
  test('the square window shows the middle of a wide picture at first, then what the transform says', () {
    // A 400 × 200 picture covering a 100 px window: shown 200 × 100, the
    // window over its middle 100 px when moved there.
    const image = Size(400, 200);
    final centered = Matrix4.translationValues(-50, 0, 0);
    expect(visibleSourceRect(centered, 100, image), const Rect.fromLTRB(100, 0, 300, 200));
    // Not moved: the left part.
    expect(visibleSourceRect(Matrix4.identity(), 100, image), const Rect.fromLTRB(0, 0, 200, 200));
    // Zoomed twice on the left part: half as much of the picture.
    final zoomed = Matrix4.identity()..scaleByDouble(2, 2, 1, 1);
    expect(visibleSourceRect(zoomed, 100, image), const Rect.fromLTRB(0, 0, 100, 100));
    // A tall picture: the window spans its width.
    expect(visibleSourceRect(Matrix4.identity(), 100, const Size(100, 300)), const Rect.fromLTRB(0, 0, 100, 100));
  });

  testWidgets('a part of a picture is cropped to a square PNG', (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..drawRect(const Rect.fromLTWH(0, 0, 40, 20), Paint()..color = const Color(0xFFFF0000))
        ..drawRect(const Rect.fromLTWH(20, 0, 20, 20), Paint()..color = const Color(0xFF0000FF));
      final image = await recorder.endRecording().toImage(40, 20);
      final png = await cropImageToSquare(image, const Rect.fromLTWH(20, 0, 20, 20), size: 8);
      final cropped = await decodeImageFromList(png);
      expect(cropped.width, 8);
      expect(cropped.height, 8);
      final pixels = (await cropped.toByteData())!;
      // The right half was blue: every pixel of the crop is.
      expect(pixels.getUint8(0), 0, reason: 'red');
      expect(pixels.getUint8(2), 255, reason: 'blue');
      expect(pixels.getUint8(pixels.lengthInBytes - 4), 0, reason: 'red, last pixel');
      expect(pixels.getUint8(pixels.lengthInBytes - 2), 255, reason: 'blue, last pixel');
    });
  });

  test('a custom artwork is drawn on the card, the card keeping its own picture', () {
    expect(customArtwork('art-p-X'), 'art:art-p-X');
    expect(customArtworkKey('art:art-p-X'), 'art-p-X');
    expect(customArtworkKey('12345'), isNull);
    const card = CardData(id: 'X-1', names: {'en': 'X'}, rarity: Rarity.common, passcode: '92826944', artwork: 'art:art-p-X');
    expect(ygoArtworkSource(card)!.key, 'art-p-X');
    expect(ygoArtworkSource(card)!.extension, 'png');
    expect(cardImageSource(card)!.key, 'ygo-92826944', reason: 'the scan, not the artwork');
  });
}
