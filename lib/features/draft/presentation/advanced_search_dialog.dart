import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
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

/// A query field by its real name, as Scryfall names it for Magic
/// ("Mana value", "Loyalty"), the game's words elsewhere.
String queryFieldLabel(AppLocalizations l10n, String field) => switch (field) {
      'mv' => l10n.facetManaValue,
      'power' => l10n.sortPower,
      'toughness' => l10n.sortToughness,
      'loyalty' => l10n.fieldLoyalty,
      'atk' => l10n.facetAtk,
      'def' => l10n.facetDef,
      'level' => l10n.facetLevel,
      'link' => l10n.facetLinkRating,
      'cost' => l10n.facetCost,
      'counter' => l10n.facetCounter,
      'life' => l10n.metricLife,
      _ => field,
    };

const _operators = ['=', '!=', '>', '>=', '<', '<='];

/// A condition under edit: a field, an operator, a number typed.
class _Condition {
  _Condition(this.field, this.op, [String value = '']) : value = TextEditingController(text: value);

  String field;
  String op;
  final TextEditingController value;
}

/// Builds a search from parts, words and conditions on the numbers of
/// the card, starting from [initial]: returns the query text, null when
/// cancelled.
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
  late final List<String> _fields = queryFields(widget.game);
  late final TextEditingController _words;
  late final List<_Condition> _conditions;

  @override
  void initState() {
    super.initState();
    final query = CardQuery.parse(widget.initial);
    _words = TextEditingController(text: query.words.join(' '));
    _conditions = [
      for (final c in query.comparisons) _Condition(_nameOf(c.field), c.op, c.value.toString()),
    ];
  }

  /// The query name of a field as the dialog lists it.
  String _nameOf(String field) => _fields.firstWhere((f) => CardQuery.fieldOf(f) == field, orElse: () => _fields.first);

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
        for (final c in _conditions)
          if (int.tryParse(c.value.text.trim()) != null) '${c.field}${c.op}${c.value.text.trim()}',
      ].where((part) => part.isNotEmpty).join(' ');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.advancedSearch),
      content: SizedBox(
        width: 480,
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
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('conditionField-$i'),
                          initialValue: c.field,
                          isDense: true,
                          items: [
                            for (final f in _fields) DropdownMenuItem(value: f, child: Text(queryFieldLabel(l10n, f), overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (f) => setState(() => c.field = f ?? c.field),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 72,
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('conditionOp-$i'),
                          initialValue: c.op,
                          isDense: true,
                          items: [for (final o in _operators) DropdownMenuItem(value: o, child: Text(o))],
                          onChanged: (o) => setState(() => c.op = o ?? c.op),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 80,
                        child: TextField(
                          key: ValueKey('conditionValue-$i'),
                          controller: c.value,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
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
}
