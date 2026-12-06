import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// One share of a [DonutChart].
typedef ChartSlice = ({String label, double value, Color color});

/// One series of a [ColumnChart]: a value per column, stacked on the
/// series before it.
typedef ChartSeries = ({String label, Color color, List<double> values});

/// A number as a chart writes it: whole when it is, else two decimals.
String chartNumber(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(2);

/// Shares of a whole as a ring, its legend beside it: each share's colour,
/// name, value and percentage. Shares of nothing are left out.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.slices, this.size = 132});

  final List<ChartSlice> slices;

  /// The ring's diameter.
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = [for (final s in slices) if (s.value > 0) s];
    final total = shown.fold(0.0, (sum, s) => sum + s.value);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DonutPainter(shown, total, theme.colorScheme.surface),
            child: Center(child: Text(chartNumber(total), style: theme.textTheme.titleMedium)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final s in shown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1.5),
                  child: Row(
                    children: [
                      _Dot(s.color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(s.label, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                      ),
                      Text(
                        '${chartNumber(s.value)} · ${(100 * s.value / total).round()}%',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant, width: 0.5),
        ),
      );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices, this.total, this.gap);

  final List<ChartSlice> slices;
  final double total;

  /// The colour between two shares.
  final Color gap;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final radius = size.shortestSide / 2;
    // The hole takes 55% of the ring's width, as the charts this follows.
    final stroke = radius * 0.45;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: radius - stroke / 2);
    var start = -pi / 2;
    for (final slice in slices) {
      final sweep = 2 * pi * slice.value / total;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = slice.color,
      );
      start += sweep;
    }
    if (slices.length < 2) return;
    start = -pi / 2;
    final center = size.center(Offset.zero);
    for (final slice in slices) {
      canvas.drawLine(
        center + Offset(cos(start), sin(start)) * (radius - stroke),
        center + Offset(cos(start), sin(start)) * radius,
        Paint()
          ..color = gap
          ..strokeWidth = 1.5,
      );
      start += 2 * pi * slice.value / total;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.slices != slices || old.gap != gap;
}

/// Values as columns, one per label, its total above it; several
/// [series] stack in a column, named in a legend above the chart.
class ColumnChart extends StatelessWidget {
  const ColumnChart({super.key, required this.labels, required this.series, this.height = 170});

  final List<String> labels;
  final List<ChartSeries> series;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = [
      for (var i = 0; i < labels.length; i++) series.fold(0.0, (sum, s) => sum + s.values[i]),
    ];
    final top = totals.fold(0.0, max);
    final small = theme.textTheme.labelSmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (series.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 2,
              children: [
                for (final s in series)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [_Dot(s.color), const SizedBox(width: 4), Text(s.label, style: small)],
                  ),
              ],
            ),
          ),
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(totals[i] == 0 ? '' : chartNumber(totals[i]), style: small, maxLines: 1),
                        const SizedBox(height: 2),
                        // The column, its series stacked from the bottom up.
                        Flexible(
                          child: FractionallySizedBox(
                            heightFactor: top == 0 ? 0 : totals[i] / top,
                            alignment: Alignment.bottomCenter,
                            child: ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                              child: Column(
                                children: [
                                  for (final s in series.reversed)
                                    if (s.values[i] > 0)
                                      Expanded(
                                        flex: (s.values[i] * 1000).round().clamp(1, 1 << 30),
                                        child: Container(color: s.color),
                                      ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Container(height: 1, color: theme.colorScheme.outlineVariant),
                        const SizedBox(height: 2),
                        Text(labels[i], style: small, maxLines: 1, overflow: TextOverflow.clip, softWrap: false),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
