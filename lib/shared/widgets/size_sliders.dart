import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// A slider between two icons, [width] wide (or stretching without).
class _IconSlider extends StatelessWidget {
  const _IconSlider({
    required this.sliderKey,
    required this.leading,
    required this.trailing,
    required this.min,
    required this.max,
    required this.value,
    required this.label,
    required this.onChanged,
    this.width,
  });

  final Key? sliderKey;
  final IconData leading;
  final IconData trailing;
  final double min;
  final double max;
  final double value;
  final String label;
  final ValueChanged<double>? onChanged;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Icon(leading, size: 18),
        Expanded(
          child: Slider(
            key: sliderKey,
            min: min,
            max: max,
            value: value.clamp(min, max),
            label: label,
            onChanged: onChanged,
          ),
        ),
        Icon(trailing, size: 18),
      ],
    );
    return width == null ? row : SizedBox(width: width, child: row);
  }
}

/// The slider of a card width, between a small and a large picture icon.
class CardSizeSlider extends StatelessWidget {
  const CardSizeSlider({
    super.key,
    this.sliderKey,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    this.width,
  });

  /// The key of the slider itself (tests reach it).
  final Key? sliderKey;
  final double min;
  final double max;
  final double value;

  /// Null leaves the slider disabled.
  final ValueChanged<double>? onChanged;
  final double? width;

  @override
  Widget build(BuildContext context) => _IconSlider(
        sliderKey: sliderKey,
        leading: Icons.photo_size_select_small,
        trailing: Icons.photo_size_select_large,
        min: min,
        max: max,
        value: value,
        label: AppLocalizations.of(context).cardSize,
        onChanged: onChanged,
        width: width,
      );
}

/// The slider of a gap between cards, negative to overlap them: zero is
/// magnetic, the thumb snapping to it from [snap] on either side.
class CardSpacingSlider extends StatelessWidget {
  const CardSpacingSlider({
    super.key,
    this.sliderKey,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    this.width,
    this.snap = 4,
  });

  /// The key of the slider itself (tests reach it).
  final Key? sliderKey;
  final double min;
  final double max;
  final double value;
  final ValueChanged<double>? onChanged;
  final double? width;

  /// How far from zero the thumb still snaps to it.
  final double snap;

  /// [value] pulled to zero when within [snap] of it.
  double magnetic(double value) => value.abs() <= snap ? 0 : value;

  @override
  Widget build(BuildContext context) => _IconSlider(
        sliderKey: sliderKey,
        leading: Icons.layers,
        trailing: Icons.space_bar,
        min: min,
        max: max,
        value: value,
        label: AppLocalizations.of(context).cardSpacing,
        onChanged: onChanged == null ? null : (v) => onChanged!(magnetic(v)),
        width: width,
      );
}
