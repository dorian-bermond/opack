import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/charts.dart';
import '../../catalog/domain/models.dart';
import '../domain/card_filter.dart';
import '../domain/pool_metrics.dart';
import 'labels.dart';

/// The colours of the charts, in turn, for values without one of their own.
const chartPalette = [
  Color(0xFF67A6D3),
  Color(0xFF6AB572),
  Color(0xFFDBC467),
  Color(0xFFD85F69),
  Color(0xFF9B59B6),
  Color(0xFFE8883A),
  Color(0xFF8B7355),
  Color(0xFFADADAD),
  Color(0xFF8C7A91),
  Color(0xFF5DAE68),
];

/// The colour a value is charted in: its own when it has one (a Magic
/// colour, an attribute, a One Piece colour), else the palette's at [index].
Color chartColor(String value, int index) =>
    _ownColors[value] ?? _ownColors[value.toLowerCase()] ?? chartPalette[index % chartPalette.length];

const _ownColors = {
  // Magic colours and what stands beside them.
  'W': Color(0xFFD8CEAB),
  'U': Color(0xFF67A6D3),
  'B': Color(0xFF8C7A91),
  'R': Color(0xFFD85F69),
  'G': Color(0xFF6AB572),
  'C': Color(0xFFADADAD),
  'multi': Color(0xFFDBC467),
  'mono': Color(0xFF67A6D3),
  'colorless': Color(0xFFADADAD),
  // Yu-Gi-Oh! attributes.
  'DARK': Color(0xFF8C7A91),
  'LIGHT': Color(0xFFDBC467),
  'FIRE': Color(0xFFD85F69),
  'WATER': Color(0xFF67A6D3),
  'EARTH': Color(0xFF8B7355),
  'WIND': Color(0xFF6AB572),
  'DIVINE': Color(0xFFE8883A),
  // One Piece colours.
  'red': Color(0xFFD85F69),
  'green': Color(0xFF6AB572),
  'blue': Color(0xFF67A6D3),
  'purple': Color(0xFF9B59B6),
  'black': Color(0xFF555555),
  'yellow': Color(0xFFDBC467),
};

/// A number as the statistics show it: whole when it is, else two decimals.
String statNumber(num value) =>
    value is int || value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(2);

/// How a metric is drawn: the shares of a whole as a ring, a curve as
/// columns, a long list as bars.
enum _Shape { ring, columns, bars }

_Shape _shapeOf(MetricSection section) => switch (section.metric) {
      Metric.manaCurve ||
      Metric.costCurve ||
      Metric.levels ||
      Metric.ranks ||
      Metric.linkRatings ||
      Metric.atk ||
      Metric.def ||
      Metric.power ||
      Metric.counters =>
        _Shape.columns,
      Metric.colors ||
      Metric.colorIdentity ||
      Metric.colorCount ||
      Metric.types ||
      Metric.rarity ||
      Metric.foil ||
      Metric.kind ||
      Metric.attributes ||
      Metric.life when section.rows.length <= 10 =>
        _Shape.ring,
      _ => _Shape.bars,
    };

/// A pool's cards at a glance: the key numbers and the averages, then
/// every breakdown, the curves as columns (split by colour where it
/// tells), the shares of a whole as rings, the long lists as bars.
class MetricsView extends StatelessWidget {
  const MetricsView({super.key, required this.game, required this.items});

  final Game game;
  final List<CardWithInfo> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sections = poolMetrics(game, items);
    if (sections.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.noCardText)));
    }
    final columns = [for (final s in sections) if (_shapeOf(s) == _Shape.columns) s];
    final rings = [for (final s in sections) if (_shapeOf(s) == _Shape.ring) s];
    final bars = [for (final s in sections) if (_shapeOf(s) == _Shape.bars) s];
    return LayoutBuilder(builder: (context, constraints) {
      const gap = 12.0;
      final width = constraints.maxWidth - 2 * gap;
      // As many tiles a row as the width takes, of one width.
      double tile(int most, double least) {
        final n = ((width + gap) / (least + gap)).floor().clamp(1, most);
        return (width - gap * (n - 1)) / n;
      }

      Widget row(double tileWidth, List<Widget> tiles) => Padding(
            padding: const EdgeInsets.only(bottom: gap),
            child: Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [for (final t in tiles) SizedBox(width: tileWidth, child: t)],
            ),
          );

      return SingleChildScrollView(
        padding: const EdgeInsets.all(gap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            row(tile(2, 320), [_keyNumbers(context, sections), _summary(context)]),
            if (columns.isNotEmpty) row(tile(2, 420), [for (final s in columns) _Tile.of(context, s)]),
            if (rings.isNotEmpty) row(tile(4, 300), [for (final s in rings) _Tile.of(context, s)]),
            if (bars.isNotEmpty) row(tile(3, 320), [for (final s in bars) _Tile.of(context, s)]),
          ],
        ),
      );
    });
  }

  /// How many cards, and the share of each of their main kinds.
  Widget _keyNumbers(BuildContext context, List<MetricSection> sections) {
    final l10n = AppLocalizations.of(context);
    final total = items.length;
    final kinds = sections.where((s) => s.metric == (game == Game.ygo ? Metric.kind : Metric.types)).firstOrNull;
    final foils = items.where((c) => c.card.foil).length;
    String share(int count) => total == 0 ? '$count' : '${(100 * count / total).toStringAsFixed(1)}% ($count)';
    return _Tile(
      tileKey: const Key('statsKeyNumbers'),
      title: l10n.statsKeyNumbers,
      child: _StatRows([
        (l10n.statsCards, '$total'),
        (l10n.statsWithDetails, share(items.where((c) => c.info != null).length)),
        for (final (label, count) in kinds?.rows.take(6) ?? const <(String, int)>[])
          (valueLabel(l10n, label, game: game), share(count)),
        if (foils > 0) (valueLabel(l10n, 'foil', game: game), share(foils)),
      ]),
    );
  }

  /// The mean and the median of every number the game's cards have.
  Widget _summary(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = <(String, String)>[];
    for (final characteristic in Characteristic.forGame(game, items)) {
      final stats = valueStats([for (final c in items) ?characteristic.of(c)]);
      if (stats == null) continue;
      final name = characteristicLabel(l10n, characteristic);
      rows
        ..add((l10n.statsAverageOf(name), statNumber(stats.mean)))
        ..add((l10n.statsMedianOf(name), statNumber(stats.median)));
    }
    return _Tile(
      tileKey: const Key('statsSummary'),
      title: l10n.statsSummary,
      child: rows.isEmpty ? Text(l10n.noCardText) : _StatRows(rows),
    );
  }
}

/// The name of a [Characteristic].
String characteristicLabel(AppLocalizations l10n, Characteristic c) => switch (c) {
      Characteristic.manaValue => l10n.sortManaValue,
      Characteristic.power => l10n.sortPower,
      Characteristic.toughness => l10n.sortToughness,
      Characteristic.level => l10n.sortLevel,
      Characteristic.atk => l10n.sortAtk,
      Characteristic.def => l10n.sortDef,
      Characteristic.cost => l10n.facetCost,
      Characteristic.opcPower => l10n.metricPower,
      Characteristic.counter => l10n.facetCounter,
      Characteristic.score => l10n.statsScore,
    };

/// A titled panel of the page.
class _Tile extends StatelessWidget {
  const _Tile({required this.title, required this.child, this.subtitle, this.tileKey});

  /// The panel of a metric, drawn as its kind asks.
  factory _Tile.of(BuildContext context, MetricSection section) {
    final l10n = AppLocalizations.of(context);
    String label(String value) => valueLabel(l10n, value);
    final stacks = section.stacks;
    return _Tile(
      tileKey: ValueKey('metric-${section.metric.name}'),
      title: metricLabel(l10n, section.metric),
      subtitle: section.average == null && section.max == null && section.known == null
          ? null
          : [
              if (section.average case final avg?) l10n.averageValue(statNumber(avg)),
              if (section.max case final max?) l10n.highestValue(statNumber(max)),
              if (section.known case final known?) l10n.knownOf(known),
            ].join(' · '),
      child: switch (_shapeOf(section)) {
        _Shape.ring => DonutChart(
            slices: [
              for (final (i, (value, count)) in section.rows.indexed)
                (label: label(value), value: count.toDouble(), color: chartColor(value, i)),
            ],
          ),
        _Shape.columns => ColumnChart(
            labels: [for (final (value, _) in section.rows) label(value)],
            series: stacks != null && stacks.length > 1
                ? [
                    for (final (i, MapEntry(key: trait, value: counts)) in stacks.entries.indexed)
                      (label: label(trait), color: chartColor(trait, i), values: [for (final n in counts) n.toDouble()]),
                  ]
                : [
                    (
                      label: '',
                      color: chartPalette[section.metric.index % chartPalette.length],
                      values: [for (final (_, count) in section.rows) count.toDouble()],
                    ),
                  ],
          ),
        _Shape.bars => _Bars(rows: section.rows, labels: label),
      },
    );
  }

  final String title;
  final String? subtitle;
  final Widget child;
  final Key? tileKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: tileKey,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall),
            if (subtitle case final subtitle?) Text(subtitle, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

/// Name and value lines, ruled apart.
class _StatRows extends StatelessWidget {
  const _StatRows(this.rows);

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final (name, value) in rows)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant, width: 0.5))),
            child: Row(
              children: [
                Expanded(
                  child: Text(name,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ),
                Text(value, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.rows, required this.labels});

  final List<(String, int)> rows;
  final String Function(String) labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = rows.fold(0, (m, r) => r.$2 > m ? r.$2 : m);
    return Column(
      children: [
        for (final (label, count) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: Text(labels(label), overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: top == 0 ? 0 : count / top,
                      minHeight: 10,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text('$count', textAlign: TextAlign.end, style: theme.textTheme.bodySmall),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
