import 'package:flutter/foundation.dart';

/// Where what the app carries or downloads comes from, and whose it is:
/// shown with the packages' licences on the licences page.
///
/// Opack is an unofficial fan tool. The games, their card frames, symbols,
/// fonts and artworks belong to their publishers; nothing here grants a
/// licence on them.
const credits = <(String, String)>[
  (
    'Opack',
    'Opack is an unofficial fan-made tool. It is not affiliated with, endorsed, sponsored or approved by '
        'Wizards of the Coast, Konami, Bandai or any other publisher. The games, their names, card frames, '
        'symbols and artworks are the property of their respective owners.',
  ),
  (
    'Magic: The Gathering card data',
    'Card data: MTGJSON (MIT licence, https://mtgjson.com) and Scryfall (https://scryfall.com), which also '
        'serves the card pictures.\n\nMagic: The Gathering is © Wizards of the Coast.',
  ),
  (
    'Yu-Gi-Oh! card data and texts',
    'Set lists and card texts: Yu-Gi-Oh! Wiki (Fandom, https://yugioh.fandom.com) and Yugipedia '
        '(https://yugipedia.com), licensed CC BY-SA 3.0 '
        '(https://creativecommons.org/licenses/by-sa/3.0/). Card details and pictures: YGOPRODeck '
        '(https://ygoprodeck.com).\n\nYu-Gi-Oh! is © Kazuki Takahashi / Konami.',
  ),
  (
    'One Piece Card Game data',
    'Card data and pictures from onepiece.gg and the official card list.\n\n'
        'ONE PIECE CARD GAME is © Eiichiro Oda / Shueisha, Bandai.',
  ),
  (
    'Yu-Gi-Oh! card frames, symbols and fonts',
    'The pictures cards are drawn from (frames, attribute symbols, level stars, spell and trap icons, link '
        'arrows) come from a fan-made card template; the monster type icons are those of Yu-Gi-Oh! Master Duel, '
        'taken from Yugipedia; the card fonts are the Matrix and ITC Stone Serif families as fan card makers '
        'use them.\n\nThese designs, symbols and typefaces belong to Konami and to the typefaces\' owners. They '
        'are included to draw cards for personal, non-commercial use, without any licence from their owners.',
  ),
];

bool _registered = false;

/// Adds [credits] to the licences Flutter lists; once.
void registerCredits() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    for (final (title, text) in credits) {
      yield LicenseEntryWithLineBreaks([title], text);
    }
  });
}
