import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/card_languages.dart';
import '../../../l10n/app_localizations.dart';
import '../../card_info/data/card_info_repository.dart';
import '../../card_info/domain/card_filter.dart';
import '../../card_info/domain/pool_metrics.dart';
import '../../card_info/presentation/filter_sheet.dart';
import '../../card_info/presentation/metrics_view.dart';
import '../../card_render/generated_card.dart';
import '../../card_text/presentation/card_details_sheet.dart';
import '../../packs/domain/asfan.dart';
import '../../../shared/widgets/charts.dart';
import '../domain/play_pool.dart';
import 'pool_loader.dart';
import 'pool_view.dart';

/// What a cell of the cross table is a share of.
enum PercentOf { total, row, column, none }

/// A pool's statistics, a page of its own: the breakdowns at a glance,
/// the averages of a characteristic by group, and the cards counted along
/// two groupings at once; over the mainboard, narrowed by the filters.
class PoolStatsScreen extends StatelessWidget {
  const PoolStatsScreen({super.key, required this.poolId, this.filter});

  final String poolId;

  /// The filters to start with (the editor's), none without.
  final CardFilter? filter;

  @override
  Widget build(BuildContext context) => PoolLoader(
        poolId: poolId,
        builder: (context, pool) => _Stats(play: pool, filter: filter ?? const CardFilter()),
      );
}

class _Stats extends ConsumerStatefulWidget {
  const _Stats({required this.play, required this.filter});

  final PlayPool play;
  final CardFilter filter;

  @override
  ConsumerState<_Stats> createState() => _StatsState();
}

class _StatsState extends ConsumerState<_Stats> {
  late CardFilter _filter = widget.filter;

  // The averages: of what, by what.
  Characteristic? _characteristic;
  GroupBy? _averageBy;

  // The table: its rows, its columns, what a cell is a share of.
  GroupBy? _rows;
  GroupBy? _columns;
  PercentOf _percentOf = PercentOf.total;

  // The asfans: of what is opened (`b:` a booster, `f:` a format), by what.
  String? _asfanFor;
  GroupBy? _asfanBy;

  /// The expected number of cards, group by group, that a player opens:
  /// in one booster of a kind, or over the boosters of a format.
  Widget _asfans(BuildContext context, List<CardWithInfo> items, String language) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final play = widget.play;
    final game = play.pool.game;
    final perPack = <String, Map<String, double>>{};
    Map<String, double> packOf(String booster) => perPack[booster] ??= switch (play.boosterPlay(booster)?.formula) {
          final formula? => packAsfans(formula),
          null => const {},
        };
    final choices = <(String, String)>[
      for (final kind in play.pool.boosters)
        if (play.boosterPlay(kind.name)?.formula != null) ('b:${kind.name}', l10n.asfanBooster(kind.name)),
      for (final format in play.pool.playFormats)
        if (format.rounds.every((r) => play.boosterPlay(r.booster)?.formula != null))
          ('f:${format.id}', '${format.name} · ${l10n.packsCount(format.rounds.length)}'),
    ];
    if (choices.isEmpty) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.asfanNone)));
    final chosen = choices.any((c) => c.$1 == _asfanFor) ? _asfanFor! : choices.first.$1;
    final asfans = chosen.startsWith('b:')
        ? packOf(chosen.substring(2))
        : sumAsfans([
            for (final round in play.pool.playFormats.firstWhere((f) => 'f:${f.id}' == chosen).rounds)
              packOf(round.booster),
          ]);
    final by = _asfanBy ?? (_groupings.contains(GroupBy.color) ? GroupBy.color : GroupBy.rarity);
    double of(List<CardWithInfo> cards) => cards.fold(0.0, (sum, c) => sum + (asfans[c.card.id] ?? 0));
    final total = of(items);
    final rows = [
      for (final (label, cards) in _grouped(items, by, language))
        (raw: label, label: groupHeader(l10n, by, label, game: game), asfan: of(cards)),
    ];
    String share(double value) => total == 0 ? '' : '${(100 * value / total).toStringAsFixed(1)}%';
    final table = DataTable(
      key: const Key('statsAsfansTable'),
      columns: [
        DataColumn(label: Text(groupLabel(l10n, by, game: game))),
        DataColumn(label: Text(l10n.asfanColumn), numeric: true),
        DataColumn(label: Text(l10n.statsShare), numeric: true),
      ],
      rows: [
        for (final row in rows)
          DataRow(cells: [
            DataCell(Text(row.label)),
            DataCell(Text(row.asfan.toStringAsFixed(2))),
            DataCell(Text(share(row.asfan))),
          ]),
        DataRow(
          color: WidgetStatePropertyAll(theme.colorScheme.surfaceContainerHighest),
          cells: [
            DataCell(Text(l10n.statsAllCards, style: const TextStyle(fontWeight: FontWeight.bold))),
            DataCell(Text(total.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
            const DataCell(Text('')),
          ],
        ),
      ],
    );
    // The same shares as a ring, while they are few enough to read.
    final ring = rows.length > 12 || total == 0
        ? null
        : SizedBox(
            width: 380,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: DonutChart(
                  key: const Key('statsAsfansChart'),
                  slices: [
                    for (final (i, row) in rows.indexed)
                      (label: row.label, value: row.asfan, color: chartColor(row.raw, i)),
                  ],
                ),
              ),
            ),
          );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(l10n.statsAsfansHint),
        const SizedBox(height: 8),
        Wrap(
          spacing: 24,
          runSpacing: 4,
          children: [
            _choice(l10n.asfanFor, const Key('statsAsfanFor'), chosen, choices, (c) => setState(() => _asfanFor = c)),
            _choice(
              l10n.groupBy,
              const Key('statsAsfanBy'),
              by,
              [for (final g in _groupings) (g, groupLabel(l10n, g, game: game))],
              (g) => setState(() => _asfanBy = g),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 24,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SingleChildScrollView(scrollDirection: Axis.horizontal, child: table),
            ?ring,
          ],
        ),
      ],
    );
  }

  /// The groupings a table or an average makes sense along: not one card
  /// per group.
  List<GroupBy> get _groupings => [
        for (final group in GroupBy.forGame(widget.play.pool.game))
          if (group != GroupBy.none && group != GroupBy.collector) group,
      ];

  /// [items] by the groups of [by], in the grouping's order.
  List<(String, List<CardWithInfo>)> _grouped(List<CardWithInfo> items, GroupBy by, String language) {
    final groups = <String, List<CardWithInfo>>{};
    for (final item in items) {
      for (final label in by.labelsOf(item, language)) {
        (groups[label] ??= []).add(item);
      }
    }
    return [for (final MapEntry(:key, :value) in groups.entries) (key, value)]
      ..sort((a, b) => compareGroups(by, widget.play.pool, language, a: a, b: b));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final play = widget.play;
    final pool = play.pool;
    final game = pool.game;
    final language = dataLanguage(ref, context);
    final infos = ref.watch(poolCardInfoProvider(pool.id)).value?.infos ?? const {};
    final all = <CardWithInfo>[
      for (final e in play.entries)
        if (!pool.isSideboard(e.card.id))
          (
            card: e.card,
            info: play.customizedInfo(e.card.id, localizedYgoInfo(ref, e.card, infos[e.card.id])),
            tags: play.tagsOfCard(e.card.id),
          ),
    ];
    final items = all.where(_filter.matches).toList();

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${l10n.poolStats} · ${pool.name}'),
          actions: [
            Center(
              child: Text(l10n.cardsShown(items.length, all.length),
                  key: const Key('statsShown'), style: theme.textTheme.labelLarge),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: OutlinedButton.icon(
                key: const Key('statsFilters'),
                icon: Badge(
                  isLabelVisible: !_filter.isEmpty,
                  label: Text('${_filter.activeCount}'),
                  child: const Icon(Icons.filter_list),
                ),
                label: Text(l10n.filters),
                onPressed: () => showFilterSheet(
                  context,
                  game: game,
                  items: all,
                  filter: _filter,
                  onChanged: (filter) => setState(() => _filter = filter),
                ),
              ),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(key: const Key('statsOverviewTab'), text: l10n.statsOverview),
              Tab(key: const Key('statsAveragesTab'), text: l10n.statsAverages),
              Tab(key: const Key('statsTableTab'), text: l10n.statsTable),
              Tab(key: const Key('statsAsfansTab'), text: l10n.statsAsfans),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            MetricsView(game: game, items: items),
            _averages(context, items, language),
            _table(context, items, language),
            _asfans(context, items, language),
          ],
        ),
      ),
    );
  }

  /// A labelled choice among [values].
  Widget _choice<T>(String label, Key key, T value, List<(T, String)> values, ValueChanged<T> onChanged) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label  '),
          DropdownButton<T>(
            key: key,
            value: value,
            items: [for (final (v, text) in values) DropdownMenuItem(value: v, child: Text(text))],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ],
      );

  /// The mean, median, deviation, count and sum of a characteristic, for
  /// each group of a grouping and for all the cards.
  Widget _averages(BuildContext context, List<CardWithInfo> items, String language) {
    final l10n = AppLocalizations.of(context);
    final game = widget.play.pool.game;
    final characteristics = Characteristic.forGame(game, items);
    final characteristic =
        characteristics.contains(_characteristic) ? _characteristic! : characteristics.first;
    final by = _averageBy ?? (_groupings.contains(GroupBy.color) ? GroupBy.color : GroupBy.type);
    final rows = [
      for (final (label, cards) in _grouped(items, by, language))
        (groupHeader(l10n, by, label, game: game), valueStats([for (final c in cards) ?characteristic.of(c)])),
      (l10n.statsAllCards, valueStats([for (final c in items) ?characteristic.of(c)])),
    ];
    DataCell number(double? value) => DataCell(Text(value == null ? '' : statNumber(value)));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(l10n.statsAveragesHint),
        const SizedBox(height: 8),
        Wrap(
          spacing: 24,
          runSpacing: 4,
          children: [
            _choice(
              l10n.statsCharacteristic,
              const Key('statsCharacteristic'),
              characteristic,
              [for (final c in characteristics) (c, characteristicLabel(l10n, c))],
              (c) => setState(() => _characteristic = c),
            ),
            _choice(
              l10n.groupBy,
              const Key('statsAverageBy'),
              by,
              [for (final g in _groupings) (g, groupLabel(l10n, g, game: game))],
              (g) => setState(() => _averageBy = g),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            key: const Key('statsAveragesTable'),
            columns: [
              DataColumn(label: Text(groupLabel(l10n, by, game: game))),
              DataColumn(label: Text(l10n.statMean), numeric: true),
              DataColumn(label: Text(l10n.statMedian), numeric: true),
              DataColumn(label: Text(l10n.statDeviation), numeric: true),
              DataColumn(label: Text(l10n.statCount), numeric: true),
              DataColumn(label: Text(l10n.statSum), numeric: true),
            ],
            rows: [
              for (final (i, (label, stats)) in rows.indexed)
                DataRow(
                  // The last line sums up all the cards.
                  color: i == rows.length - 1
                      ? WidgetStatePropertyAll(Theme.of(context).colorScheme.surfaceContainerHighest)
                      : null,
                  cells: [
                    DataCell(Text(label)),
                    number(stats?.mean),
                    number(stats?.median),
                    number(stats?.deviation),
                    DataCell(Text('${stats?.count ?? 0}')),
                    number(stats?.sum),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// The cards of a cell, by name.
  void _showCards(String title, List<CardWithInfo> cards, String language) {
    final names = [for (final c in cards) shownName(ref, c.card, language)]
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$title · ${names.length}'),
        content: SizedBox(
          width: 360,
          child: ListView(
            shrinkWrap: true,
            children: [for (final name in names) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(name))],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(AppLocalizations.of(context).close))],
      ),
    );
  }

  /// The cards counted along two groupings at once, each cell with its
  /// share; a click on a cell lists its cards.
  Widget _table(BuildContext context, List<CardWithInfo> items, String language) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final game = widget.play.pool.game;
    final groupings = _groupings;
    final rowsBy = _rows ?? GroupBy.type;
    final columnsBy = _columns ?? (groupings.contains(GroupBy.color) ? GroupBy.color : GroupBy.rarity);
    final rowGroups = _grouped(items, rowsBy, language);
    final columnGroups = _grouped(items, columnsBy, language);
    final cells = crossTable(
      items,
      rowsOf: (item) => rowsBy.labelsOf(item, language),
      columnsOf: (item) => columnsBy.labelsOf(item, language),
    );
    final total = items.length;

    Widget cell(String title, List<CardWithInfo> cards, int rowTotal, int columnTotal, {bool strong = false}) {
      final of = switch (_percentOf) {
        PercentOf.total => total,
        PercentOf.row => rowTotal,
        PercentOf.column => columnTotal,
        PercentOf.none => 0,
      };
      final text = cards.isEmpty
          ? ''
          : of == 0
              ? '${cards.length}'
              : '${cards.length} (${(100 * cards.length / of).toStringAsFixed(1)}%)';
      return InkWell(
        onTap: cards.isEmpty ? null : () => _showCards(title, cards, language),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Text(text, style: strong ? const TextStyle(fontWeight: FontWeight.bold) : null),
        ),
      );
    }

    String rowName(String label) => groupHeader(l10n, rowsBy, label, game: game);
    String columnName(String label) => groupHeader(l10n, columnsBy, label, game: game);
    final groupChoices = [for (final g in groupings) (g, groupLabel(l10n, g, game: game))];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(l10n.statsTableHint),
        const SizedBox(height: 8),
        Wrap(
          spacing: 24,
          runSpacing: 4,
          children: [
            _choice(l10n.statsColumns, const Key('statsColumns'), columnsBy, groupChoices,
                (g) => setState(() => _columns = g)),
            _choice(l10n.statsRows, const Key('statsRows'), rowsBy, groupChoices, (g) => setState(() => _rows = g)),
            _choice(
              l10n.statsPercentOf,
              const Key('statsPercentOf'),
              _percentOf,
              [
                (PercentOf.total, l10n.percentTotal),
                (PercentOf.row, l10n.percentRow),
                (PercentOf.column, l10n.percentColumn),
                (PercentOf.none, l10n.percentNone),
              ],
              (p) => setState(() => _percentOf = p),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            key: const Key('statsCrossTable'),
            columnSpacing: 20,
            columns: [
              DataColumn(label: Text(groupLabel(l10n, rowsBy, game: game))),
              for (final (label, _) in columnGroups) DataColumn(label: Text(columnName(label)), numeric: true),
              DataColumn(label: Text(l10n.percentTotal), numeric: true),
            ],
            rows: [
              for (final (row, rowCards) in rowGroups)
                DataRow(cells: [
                  DataCell(Text(rowName(row))),
                  for (final (column, columnCards) in columnGroups)
                    DataCell(cell(
                      '${rowName(row)} · ${columnName(column)}',
                      cells[row]?[column] ?? const [],
                      rowCards.length,
                      columnCards.length,
                    )),
                  DataCell(cell(rowName(row), rowCards, rowCards.length, total, strong: true)),
                ]),
              DataRow(
                color: WidgetStatePropertyAll(theme.colorScheme.surfaceContainerHighest),
                cells: [
                  DataCell(Text(l10n.percentTotal, style: const TextStyle(fontWeight: FontWeight.bold))),
                  for (final (column, columnCards) in columnGroups)
                    DataCell(cell(columnName(column), columnCards, total, columnCards.length, strong: true)),
                  DataCell(cell(l10n.statsAllCards, items, total, total, strong: true)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
