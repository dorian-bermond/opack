import '../../card_info/domain/card_info.dart';
import '../../card_info/domain/ygo_words.dart';
import '../../card_text/domain/card_text.dart';
import 'card_customs.dart';

/// [info] reading [text]: the card's wording in the data language, from
/// the texts the app carries, where YGOPRODeck only had the English one.
YgoCardInfo ygoInfoWithText(YgoCardInfo info, String text) {
  final json = info.toJson();
  json['text'] = text;
  return YgoCardInfo.fromJson(json);
}

/// The details of a card YGOPRODeck does not know, from the wording the
/// app carries: a blank card with that text, its kind, type and
/// categories told from the type line when the wording records one
/// (`[Zombie / Effet]`, `[Carte Magie]`), in any language.
YgoCardInfo ygoInfoFromText(TextVersion version, {String language = 'en', String name = ''}) {
  final json = blankYgoInfo(name: version.name ?? name).toJson();
  json['text'] = version.text;
  final line = version.typeLine;
  if (line != null) {
    final words = [
      for (final w in line.replaceAll(RegExp(r'[\[\]]|\d+px'), '').split('/'))
        if (w.trim().isNotEmpty) ygoCanonical(language, w.trim().replaceAll(RegExp(r'\s*Card$|^Carte\s*'), '')),
    ];
    final kind = words.map(YgoKind.fromLabel).whereType<YgoKind>().where((k) => k != YgoKind.monster).firstOrNull;
    if (kind != null) {
      json['kind'] = kind.name;
      json['type'] = '${kind.label} Card';
      json['categories'] = const <String>[];
      json['frameType'] = kind.name;
      final property = words.where(ygoSpellTrapKinds.contains).firstOrNull;
      if (property != null) json['race'] = property;
    } else {
      final race = words.where(ygoMonsterTypes.contains).firstOrNull;
      final categories = [for (final c in ygoCategories) if (words.contains(c)) c];
      if (race != null) json['race'] = race;
      if (categories.isNotEmpty) {
        json['categories'] = categories;
        json['type'] = '${categories.join(' ')} Monster';
        json['frameType'] = ygoFrameFromCategories(categories) ?? 'effect';
      }
    }
  }
  return YgoCardInfo.fromJson(json);
}
