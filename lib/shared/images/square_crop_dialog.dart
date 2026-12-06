import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Lets the user frame a square of the picture in [bytes]: the picture
/// fills a square window, to pan and zoom; what the window shows is the
/// crop. Answers the crop as PNG bytes, `null` when given up.
Future<Uint8List?> cropSquareDialog(BuildContext context, Uint8List bytes, {int size = 1024}) async {
  final image = await decodeImageFromList(bytes);
  if (!context.mounted) return null;
  return showDialog<Uint8List>(
    context: context,
    builder: (context) => _SquareCropDialog(bytes: bytes, image: image, size: size),
  );
}

/// The part of a picture of [imageSize] shown by a square window of
/// [viewport] side, the picture filling the window (cover) and then moved
/// and scaled by [transform] (an InteractiveViewer's): a rect in the
/// picture's pixels.
Rect visibleSourceRect(Matrix4 transform, double viewport, Size imageSize) {
  // The window's corners in the picture-fitted-to-window coordinates.
  final inverse = Matrix4.inverted(transform);
  final topLeft = MatrixUtils.transformPoint(inverse, Offset.zero);
  final bottomRight = MatrixUtils.transformPoint(inverse, Offset(viewport, viewport));
  // Cover: the picture's shorter side spans the window, its top-left at
  // the window's; the transform alone moves it.
  final cover = viewport / (imageSize.width < imageSize.height ? imageSize.width : imageSize.height);
  return Rect.fromLTRB(topLeft.dx / cover, topLeft.dy / cover, bottomRight.dx / cover, bottomRight.dy / cover);
}

/// [source] of [image] drawn as a square of [size] pixels, as PNG.
Future<Uint8List> cropImageToSquare(ui.Image image, Rect source, {int size = 1024}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawImageRect(
    image,
    source,
    Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    Paint()..filterQuality = FilterQuality.high,
  );
  final cropped = await recorder.endRecording().toImage(size, size);
  try {
    final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    cropped.dispose();
  }
}

class _SquareCropDialog extends StatefulWidget {
  const _SquareCropDialog({required this.bytes, required this.image, required this.size});

  final Uint8List bytes;
  final ui.Image image;
  final int size;

  @override
  State<_SquareCropDialog> createState() => _SquareCropDialogState();
}

class _SquareCropDialogState extends State<_SquareCropDialog> {
  static const _viewport = 360.0;

  final _transform = TransformationController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // The middle of the picture to begin with.
    final imageSize = Size(widget.image.width.toDouble(), widget.image.height.toDouble());
    final cover = _viewport / (imageSize.width < imageSize.height ? imageSize.width : imageSize.height);
    _transform.value = Matrix4.translationValues(
      -(imageSize.width * cover - _viewport) / 2,
      -(imageSize.height * cover - _viewport) / 2,
      0,
    );
  }

  @override
  void dispose() {
    _transform.dispose();
    widget.image.dispose();
    super.dispose();
  }

  Future<void> _done() async {
    setState(() => _busy = true);
    final imageSize = Size(widget.image.width.toDouble(), widget.image.height.toDouble());
    final source = visibleSourceRect(_transform.value, _viewport, imageSize);
    final bytes = await cropImageToSquare(widget.image, source, size: widget.size);
    if (mounted) Navigator.pop(context, bytes);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final imageSize = Size(widget.image.width.toDouble(), widget.image.height.toDouble());
    final cover = _viewport / (imageSize.width < imageSize.height ? imageSize.width : imageSize.height);
    return AlertDialog(
      key: const Key('cropDialog'),
      title: Text(l10n.cropArtworkTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.cropArtworkHint, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          SizedBox(
            width: _viewport,
            height: _viewport,
            child: ClipRect(
              child: InteractiveViewer(
                key: const Key('cropViewer'),
                transformationController: _transform,
                // The picture never leaves the window uncovered.
                constrained: false,
                minScale: 1,
                maxScale: 8,
                boundaryMargin: EdgeInsets.zero,
                child: SizedBox(
                  width: imageSize.width * cover,
                  height: imageSize.height * cover,
                  child: Image.memory(widget.bytes, fit: BoxFit.fill, gaplessPlayback: true),
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(key: const Key('cropDone'), onPressed: _busy ? null : _done, child: Text(l10n.apply)),
      ],
    );
  }
}
