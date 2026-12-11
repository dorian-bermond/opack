import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../card_info/presentation/labels.dart';
import '../../catalog/domain/models.dart';
import '../domain/card_query.dart';

/// The numbers a card of [game] can be searched by, as the query names
/// them; every game's when [game] is null.
List<String> queryFields(Game? game) => switch (game) {
      Game.mtg => const ['mv', 'power', 'toughness', 'loyalty'],
      Game.ygo => const ['atk', 'def', 'level', 'link'],
      Game.opc => const ['cost', 'power', 'counter', 'life'],
      null => const ['mv', 'power', 'toughness', 'loyalty', 'atk', 'def', 'level', 'link', 'cost', 'counter', 'life'],
    };

/// What a card of [game] can be searched for being, as the query names
/// it: Magic's colors, types and keywords, every game's rarity.
List<String> queryTerms(Game? game) => switch (game) {
      Game.ygo || Game.opc => const ['r'],
      _ => const ['c', 't', 'r', 'kw'],
    };

/// A query field or term by its real name, as Scryfall names it for
/// Magic ("Mana value", "Loyalty"), the game's words elsewhere.
String queryFieldLabel(AppLocalizations l10n, String field, {Game? game}) => switch (field) {
      'mv' => l10n.facetManaValue,
      'power' => l10n.sortPower,
      'toughness' => l10n.sortToughness,
      'loyalty' => l10n.fieldLoyalty,
      'def' => l10n.facetDef,
      'atk' => l10n.facetAtk,
      'level' => l10n.facetLevel,
      'link' => l10n.facetLinkRating,
      'cost' => l10n.facetCost,
      'counter' => l10n.facetCounter,
      'life' => l10n.metricLife,
      'c' => l10n.facetColor,
      't' => l10n.facetType,
      'r' => l10n.facetRarity,
      'kw' => l10n.facetKeyword,
      _ => field,
    };

const _numberOps = ['=', '!=', '>', '>=', '<', '<='];

/// The types a card is looked for by, as the type line names them.
const mtgTypes = [
  'creature',
  'instant',
  'sorcery',
  'artifact',
  'enchantment',
  'planeswalker',
  'battle',
  'land',
  'legendary',
  'basic',
  'token',
];

/// The ways a term holds: `:` and `-:` for every term, `=` and `<=` for
/// colors.
List<String> _termOps(String field) => field == 'c' ? const [':', '-:', '=', '<='] : const [':', '-:'];

String _termOpLabel(AppLocalizations l10n, String field, String op) => switch ((field, op)) {
      ('c', ':') || ('kw', ':') => l10n.termHas,
      ('c', '-:') || ('kw', '-:') => l10n.termHasNot,
      ('c', '=') => l10n.termExactly,
      ('c', '<=') => l10n.termWithin,
      (_, '-:') => l10n.termIsNot,
      _ => l10n.termIs,
    };

/// A condition under edit: a field (a number's or a term's query name),
/// an operator, a value typed or picked.
class _Condition {
  _Condition(this.field, this.op, [String value = '']) : value = TextEditingController(text: value);

  String field;
  String op;
  final TextEditingController value;

  bool get isTerm => CardQuery.termOf(field) != null;

  /// The condition as the query writes it, or null when unfinished.
  String? get token {
    final text = value.text.trim().toLowerCase().replaceAll(' ', '-');
    if (text.isEmpty) return null;
    if (!isTerm) return int.tryParse(text) == null ? null : '$field$op$text';
    return op == '-:' ? '-$field:$text' : '$field$op$text';
  }
}

/// Builds a search from parts, words and conditions on the numbers and
/// the nature of the card, starting from [initial]: returns the query
/// text, null when cancelled.
Future<String?> showAdvancedSearch(BuildContext context, {required String initial, Game? game}) =>
    showDialog<String>(
      context: context,
      builder: (context) => _AdvancedSearchDialog(initial: initial, game: game),
    );

class _AdvancedSearchDialog extends StatefulWidget {
  const _AdvancedSearchDialog({required this.initial, required this.game});

  final String initial;
  final Game? game;

  @override
  State<_AdvancedSearchDialog> createState() => _AdvancedSearchDialogState();
}

class _AdvancedSearchDialogState extends State<_AdvancedSearchDialog> {
  late final List<String> _fields = [...queryFields(widget.game), ...queryTerms(widget.game)];
  late final TextEditingController _words;
  late final List<_Condition> _conditions;

  @override
  void initState() {
    super.initState();
    final query = CardQuery.parse(widget.initial);
    _words = TextEditingController(text: query.words.join(' '));
    _conditions = [
      for (final c in query.comparisons) _Condition(_nameOf(c.field), c.op, c.value.toString()),
      for (final t in query.terms)
        _Condition(_termNameOf(t.kind), t.denied ? '-:' : t.op, t.value.replaceAll('-', ' ')),
    ];
  }

  /// The query name of a field as the dialog lists it.
  String _nameOf(String field) => _fields.firstWhere((f) => CardQuery.fieldOf(f) == field, orElse: () => _fields.first);

  String _termNameOf(String kind) =>
      _fields.firstWhere((f) => CardQuery.termOf(f) == kind, orElse: () => _fields.first);

  @override
  void dispose() {
    _words.dispose();
    for (final c in _conditions) {
      c.value.dispose();
    }
    super.dispose();
  }

  String get _query => [
        _words.text.trim(),
        for (final c in _conditions) ?c.token,
      ].where((part) => part.isNotEmpty).join(' ');

  /// A condition's field changed: its operator and value start over
  /// when the kind of field changes.
  void _setField(_Condition c, String field) => setState(() {
        final wasTerm = c.isTerm;
        final wasColor = c.field == 'c';
        c.field = field;
        if (wasTerm != c.isTerm || wasColor != (field == 'c')) {
          c.op = c.isTerm ? ':' : '=';
          c.value.text = '';
        } else if (c.isTerm && !_termOps(field).contains(c.op)) {
          c.op = ':';
        }
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.advancedSearch),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('advancedWords'),
                controller: _words,
                decoration: InputDecoration(labelText: l10n.searchWords, border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              for (final (i, c) in _conditions.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 150,
                        child: DropdownButtonFormField<String>(
                          // Rebuilt when the field changes, so the list
                          // and the value agree.
                          key: ValueKey('conditionField-$i-${c.field}'),
                          initialValue: c.field,
                          isDense: true,
                          isExpanded: true,
                          items: [
                            for (final f in _fields)
                              DropdownMenuItem(
                                value: f,
                                child: Text(queryFieldLabel(l10n, f, game: widget.game), overflow: TextOverflow.ellipsis),
                              ),
                          ],
                          onChanged: (f) {
                            if (f != null) _setField(c, f);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: c.isTerm ? 120 : 72,
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('conditionOp-$i-${c.field}'),
                          initialValue: c.op,
                          isDense: true,
                          isExpanded: true,
                          items: [
                            for (final o in c.isTerm ? _termOps(c.field) : _numberOps)
                              DropdownMenuItem(value: o, child: Text(c.isTerm ? _termOpLabel(l10n, c.field, o) : o)),
                          ],
                          onChanged: (o) => setState(() => c.op = o ?? c.op),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: _valueEditor(l10n, i, c)),
                      IconButton(
                        key: ValueKey('conditionRemove-$i'),
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() => _conditions.removeAt(i).value.dispose()),
                      ),
                    ],
                  ),
                ),
              TextButton.icon(
                key: const Key('addCondition'),
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.addCondition),
                onPressed: () => setState(() => _conditions.add(_Condition(_fields.first, '='))),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          key: const Key('advancedApply'),
          onPressed: () => Navigator.pop(context, _query),
          child: Text(l10n.apply),
        ),
      ],
    );
  }

  /// The value of condition [i]: a number typed, a rarity picked, the
  /// colors toggled, or a type or keyword typed.
  Widget _valueEditor(AppLocalizations l10n, int i, _Condition c) => switch (c.field) {
        'c' => _ColorPicker(key: ValueKey('conditionValue-$i'), controller: c.value, l10n: l10n),
        't' => DropdownButtonFormField<String>(
            key: ValueKey('conditionValue-$i'),
            initialValue: mtgTypes.contains(c.value.text) ? c.value.text : null,
            isDense: true,
            isExpanded: true,
            items: [
              for (final type in mtgTypes)
                DropdownMenuItem(value: type, child: Text(type[0].toUpperCase() + type.substring(1))),
            ],
            onChanged: (v) => setState(() => c.value.text = v ?? ''),
          ),
        'r' => DropdownButtonFormField<String>(
            key: ValueKey('conditionValue-$i'),
            initialValue: CardTerm.rarities.containsKey(c.value.text) ? c.value.text : null,
            isDense: true,
            isExpanded: true,
            items: [
              for (final name in const ['common', 'uncommon', 'rare', 'mythic'])
                DropdownMenuItem(value: name, child: Text(CardTerm.rarities[name]!.label(l10n))),
            ],
            onChanged: (v) => setState(() => c.value.text = v ?? ''),
          ),
        _ => TextField(
            key: ValueKey('conditionValue-$i'),
            controller: c.value,
            keyboardType: c.isTerm ? TextInputType.text : TextInputType.number,
            decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
          ),
      };
}

/// The colors of a term as chips: the five to combine, colorless and
/// multicolored each alone; written as letters into [controller].
class _ColorPicker extends StatelessWidget {
  const _ColorPicker({super.key, required this.controller, required this.l10n});

  final TextEditingController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final current = value.text;
          final chosen = {for (final c in current.split('')) if (CardTerm.colors.contains(c)) c};
          final alone = current == 'c' || current == 'm' ? current : null;
          return Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final c in CardTerm.colors)
                FilterChip(
                  key: ValueKey('color-$c'),
                  label: Text(valueLabel(l10n, c.toUpperCase(), game: Game.mtg)),
                  selected: chosen.contains(c),
                  visualDensity: VisualDensity.compact,
                  onSelected: (on) {
                    // Read afresh: two taps may land before a rebuild.
                    final next = {for (final k in controller.text.split('')) if (CardTerm.colors.contains(k)) k};
                    on ? next.add(c) : next.remove(c);
                    controller.text = [for (final k in CardTerm.colors) if (next.contains(k)) k].join();
                  },
                ),
              for (final (letter, label) in [('c', l10n.colorless), ('m', l10n.multiColored)])
                FilterChip(
                  key: ValueKey('color-$letter'),
                  label: Text(label),
                  selected: alone == letter,
                  visualDensity: VisualDensity.compact,
                  onSelected: (on) => controller.text = on ? letter : '',
                ),
            ],
          );
        },
      );
}
