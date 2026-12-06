# Opack cleanup audit (5 December 2026, at 1.7.0)

What a full read of the code turned up, apart from what was fixed on the spot.
Items come from four read-only review passes; the ones marked **(verified)**
were re-checked by hand, the rest are reported with their location and should
be confirmed before acting. Paths are relative to the repository root.

**Fixed since this list was written** (still described below): the multiplayer
draft's start check and its wait on a player who left, the cover file shared by
duplicated pools and lost on a cancelled pick, the sealed-order setting
(removed), the missing HTTP timeouts, the system back skipping the exit
question in draft and sealed, and an in-app licences and credits page. Still
open from those: rejoining a room, a `LICENSE` file for the app's own code.

## 1. Bugs and inconsistencies still open

### Data loss or wrong results

- **Duplicated pools share one cover file.** `pool_list.dart:187` copies the pool
  with its cover path; picking or clearing a cover on either deletes the file
  the other still points to (`pool_actions.dart:65`, `:188`).
- **Cancelling the "odd picture" dialog can delete the current cover.**
  `pool_actions.dart:59-76` writes the new picture before asking; with the same
  extension it has already overwritten the cover, and cancel then deletes it.
- **`fetchMissing` can lose card details.** It merges into a snapshot taken
  before the download (`card_info_repository.dart:239-249`), so details added
  meanwhile (`:256`) are overwritten in memory and on disk.
- **Saves are not atomic.** Pools, cubes and card details are written in place
  (`pool_repository.dart:38`, `cube_repository.dart:41`,
  `card_info_repository.dart:44`); a crash mid-write truncates the file. Write
  to a temporary file and rename.
- **The version picker can stick or overwrite.** `version_picker.dart:62-82` has
  no try/finally (a failed save leaves it busy with Cancel disabled) and saves
  a snapshot through `save` rather than `change`.
- **Batch import ignores the copy count** it parses (`batch_import.dart:128`),
  while the card-list export says it produces what batch import reads.
- **Starting a multiplayer draft can crash** when more people joined than the
  seats checked: `canStart` tests `_seats` (`room_screen.dart:190`) but the
  draft runs with `max(seats, humans)` (`room_host.dart:197`), and an exhausted
  pool throws uncaught (`pool_dealer.dart:96`).

### Settings and gestures that disagree

- **The "sealed order" setting does nothing.** Settings write it
  (`settings_screen.dart:211`); `sealed_screen.dart:398` always uses
  `byBooster`. Remove the setting or honour it.
- **Right-click means three things.** On a revealed sealed card it toggles the
  sideboard (so its text cannot be opened there); in draft and pack opening it
  opens details; Shift+right-click edits the saved pool's sideboard from any
  play screen (`card_tile.dart:239`, `pool_loader.dart:42`).
- **Solo and multiplayer draft are different products**: preselect-then-pick,
  reorder, pool panel, sizes and exit confirmation exist solo only
  (`draft_screen.dart:287` vs `draft_table_view.dart:56`). One tap commits a
  pick in multiplayer.
- **Multiplayer sealed never passes the game** (`room_screen.dart:103`,
  `join_screen.dart:81`), so a Magic or One Piece pool gets Yu-Gi-Oh! card
  shape and menus, and no filter.
- **Two timers drive auto-reveal** in sealed swipe mode
  (`sealed_screen.dart:286`, `pack_stack.dart:68`), in different orders.
- **Pack opening: only the first pack shows the tear.** `_pack` is never reset
  (`pack_opening_screen.dart:71`), so "open another" skips the sealed pack and
  the booster-kind choice.
- **Fold icons mean opposite states** in sealed (`sealed_screen.dart:615`) and
  the editor (`pool_editor_screen.dart:1342`).
- **Long-press and touch** behave differently per view: details in the list,
  nothing in the spoiler, the selection menu in gallery and stacks; list and
  spoiler rows cannot be selected on touch at all (`pool_view.dart:593-611`,
  `:1037`).
- **The editor's selection goes stale**: cards hidden by a search or filter, or
  removed, stay selected and are acted on (`pool_editor_screen.dart:345`,
  `:638`).
- **The card editor mixes immediate and deferred saves**: the artwork is saved
  at once, the fields on Apply; Cancel keeps the artwork
  (`card_edit_sheet.dart:300`, `:1437`). Its "nothing changed" guard compares
  map identity and so always saves (`:967`).
- **The copies and wheel screens ignore what the editor respects**: saved
  gallery size, search over every language and the card text, name sorting
  (`copies_screen.dart:59`, `:116`; `tag_wheel_screen.dart:278`).
- **Stacks view**: grouping is forced to the frame (`pool_editor_screen.dart:829`),
  which leaves the "no grouping" branches at `:1062-1074` dead, and the
  sideboard stacks still split by sort key (`:1135`).
- **"Kind", "race" and "set" mean different things** in the filter, the sort
  and the statistics (`card_filter.dart:70`, `:76`, `:223`;
  `pool_metrics.dart:131`, `:149`, `:216`).
- **The draft search knows four rarities** (`card_query.dart:148`), so
  Yu-Gi-Oh! and One Piece rarities cannot be searched, and "mythic" is offered
  for every game (`advanced_search_dialog.dart:252`).
- **The three list parsers disagree** on `Name x3`, comment lines, names that
  start with a number and the highest count (`batch_import.dart:20`,
  `cube_repository.dart:137`, `cube_parsers.dart:83`).
- **Passcode leading zeros** are stripped three different ways and not at all
  for the printings cache (`card_text_repository.dart:12`,
  `cube_parsers.dart:64`, `card_info_repository.dart:117`, `:157`).
- **Card-list export names differ**: sealed uses the shown name, the pool
  export the card's own (`sealed_screen.dart:336`, `pool_transfer.dart:31`).
- **The MtG booster-art fallback** shows differently on first and later
  launches, because the "this is card art" test reads the file name
  (`booster_cover.dart:40`) and a 404 copies the fallback under the primary
  name (`card_image_cache.dart:409`).
- **`valueLabel` in statistics** hides `rarity:` tags but not `printedRarity:`
  ones (`pool_metrics.dart:233`), and `metrics_sheet.dart:62` does not pass the
  game, so Yu-Gi-Oh! words stay in English there.

### Dead or vestigial code (not removed: each touches behaviour or a test)

- `Facet.set` and `Facet.category` are in no game's list (`card_filter.dart:19`, `:21`).
- Used by tests only: `PlayPool.seatsFor`, `samePrefill`, `Pool.copyWith(slots:)`,
  `DotggOnePiece.setName`, `PackStack.revealAll`, `CardSpacingSlider.snap`,
  the `bySlot`/`byQuality` sealed orders.
- No caller: `PackGenerator.openPacks`, `DotggOnePiece.image`, `TrimmedImage.fit`,
  `ListLine.count`.
- Parameters never used: `cards` in `_play`/`_togglePlay`/`_faster` and `nameOf`
  in `_stacksOf` (`sealed_screen.dart`), `game` in `queryFieldLabel`
  (`advanced_search_dialog.dart:27`), `field` in `_prefill`/`showPrefillDialog`,
  the position in `MarqueeSelection._allows`, `ref` in `exportPool`.
- `_WheelPainter.centerLabel` is always null (`tag_wheel_screen.dart:260`).
- `protocolVersion` is sent both ways and never compared; `poolFileVersion` is
  written and never checked.
- Bundled and never loaded: `assets/ygo_template/layout.json` and the eight
  `link-*-active.png` (the app paints the lit arrow itself).
- The picture-language regions for de/it/es/pt (`card_image_cache.dart:315`)
  cannot be reached while only en and fr can be chosen.

### Comments and labels that no longer match

- Doc comments stranded above the wrong declaration: `pool_editor_screen.dart:1311`,
  `pool_view.dart:145` (two on one class), `card_edit_sheet.dart:129`, `:691`,
  `tierlist_screen.dart:25`, `:739`, `pool_loader.dart:13`,
  `pool_composition_screen.dart:38`, `card_filter.dart:198`, `test/widget_test.dart:73`.
- Stale content: `pool_editor_screen.dart:34` (what the editor edits), `:1294`,
  `pool_view.dart:22`, `:716`, `:755`, `room_host.dart:254`, `game_icon.dart:11`,
  the docs that leave One Piece out (`card_info.dart:2`, `card_search.dart:160`…).
- `pool_formats_screen.dart:78` uses the slot tooltip for a format.
- `room_host.dart:116`, `:151`, `:235`: "Player n" and "Bot n" are English only.
- `cardInfoLine` hard-codes "Cost", "Life", "Power", "Counter" (`labels.dart:116`).
- `README.md` is still the Flutter template and, like `pubspec.yaml:2`, names two
  games out of three; the importers in `tool/` and the release steps are not
  documented.
- `tool/trace_horus.js` has personal absolute paths; `tool/.gitignore` ignores
  `package.json`, so the JS tools' dependencies are unpinned.
- Possibly untranslated French: `raritySecretRare`, `raritySuperRare`,
  `rarityUltraRare`, `rarityTreasure` read the same in both languages.

## 2. Factoring left to do

Ordered by value. "Mechanical" means it should not change behaviour.

1. **`DraftSession` and `MultiDraft` are one engine** (`draft_session.dart:72`,
   `multi_draft.dart:60`): make the solo session a facade over the other. About
   50 lines; medium risk (the round end differs).
2. **Stacks, group bucketing and the foldable header exist twice**: sealed
   (`sealed_screen.dart:189-257`, `:419`, `:606`) and the editor
   (`pool_view.dart:791-863`, `pool_editor_screen.dart:1296`, `:1324`). One
   `CardStacks` widget, one `groupCards`, one header. About 100 lines.
3. **Test scaffolding**: the `ProviderScope` + `MaterialApp` block (about 18
   times), the prefs mock (19), the window size triple (17), and three fake
   stores that live in `widget_test.dart` and are imported by six other test
   files. A `test/support/` harness would remove 200 lines or more.
4. **Single-choice bottom sheets, six copies** (`pool_editor_screen.dart:78`,
   `tierlist_screen.dart:195`, `:226`, `tag_wheel_screen.dart:140`,
   `pool_list.dart:133`, `pool_view.dart:476`). About 80 lines.
5. **Undo stack and Ctrl+Z, three copies** (editor, tierlist, wheel). About 35 lines.
6. **Bottom zone chrome** shared by the draft pool panel and the tierlist feed
   (`draft_pool_panel.dart:168`, `tierlist_screen.dart:838`), and the
   wheel-to-horizontal-scroll handler. About 60 lines.
7. **Size-options dialog** (`sealed_screen.dart:157`, `pool_editor_screen.dart:597`,
   `draft_screen.dart:163`). About 50 lines.
8. **Card-list export plumbing** (`sealed_screen.dart:329`, `pool_actions.dart:124`,
   `pool_transfer.dart:13`). About 35 lines; settles the name source too.
9. **HTTP JSON helper and one User-Agent**: the same get, status check and
   decode at seven sites, and four different User-Agent strings
   (`'Opack'`, `'Opack/1.0'`, a Mozilla one, none). The natural home for a
   timeout.
10. **Three JSON file stores** with the same list, decode, save and delete
    (`pool_repository.dart`, `cube_repository.dart`, `card_info_repository.dart`).
11. **Hand-written copy constructors**: `TagDef` (four methods, eight fields each)
    and `CardData` (three, eleven fields each).
12. **Text-version selection, three copies** (`card_details_sheet.dart:34`, `:49`,
    `card_info_repository.dart:273`) and the localized-info pair
    (`generated_card.dart:47`, `:58`).
13. **Yu-Gi-Oh! frame and word tables** kept in several files
    (`card_info.dart:375`, `ygo_card_face.dart:117-151`, `card_customs.dart:239`).
14. **Constants written out**: the `'rarity'` quality and prefix (ten sites),
    `'ø'`, WUBRG (six), the eight-seat limit, the card ratios `59 / 86` and
    `63 / 88` (ten sites next to two helper functions).
15. **Remaining saved settings** not yet on the shared classes: the three
    gallery families in `pool_view.dart:44-106`, the two language settings, the
    hover size (it migrates an old key), the Yu-Gi-Oh! split (side effect), the
    player name read by hand in two screens.
16. **Repeats inside `card_edit_sheet.dart`** (set code into its two controllers,
    the timestamped image key, save-artwork-then-rebuild, the base card and
    language lookups). About 30 lines.
17. **The two GitHub workflows** repeat the same setup steps five times.
18. **App and tool both parse onepiece.gg** (`dotgg_one_piece.dart`,
    `tool/import_opc.dart`, `tool/src/opc.dart`), already with one difference.
19. Settings providers live in widget and cache files; `SettingsScreen` sits in
    `shared` but imports eight features; `LanguageFlag` and `languageName` live
    in the artwork picker.

## 3. Enhancements to decide on

### Robustness

- **No HTTP call has a timeout** (card data, search, images, cube import, the
  update check). A stalled request leaves a spinner for good; the image cache
  loses one of its four slots.
- **The image cache never shrinks** and has no "clear" in the settings; a
  failure, "offline" included, is remembered until restart; a truncated or HTML
  answer is kept as a picture.
- **Imported pools are not validated** (slots naming missing tags, rounds naming
  missing boosters, any version number).
- **`customizeInfo` fails silently**: one ill-typed custom value drops all of a
  card's edits (`card_customs.dart:126`).
- **Errors swallowed or shown raw**: loading a set in `addPoolSource` and
  `createPool`, file writes in `pickPoolCover`, `_saveRender`, the pool list's
  `'$error'`, CubeCobra answers.
- **Silent no-ops**: a duplicate tag, value, quality or booster name just
  closes the dialog.

### Play modes

- **The system back button skips the exit confirmation** in draft and sealed
  (no `PopScope` anywhere); the multiplayer draft and the host lobby have none,
  and the host leaving ends the room for everyone. "Restart" and "Deal again"
  do not ask either.
- **A multiplayer draft waits forever on a disconnected player**: no timeout,
  bot takeover, host skip or rejoin; a player who drops in the lobby keeps the
  seat.
- **A finished draft cannot be exported or sorted**; the drafter's piles are
  thrown away.
- **Joining**: no timeout waiting for the welcome, no protocol version check,
  raw exception text, names not trimmed or limited.
- Draft pool piles have no labels; sealed has no text search and no main and
  sideboard counts; the draft's query syntax exists nowhere else.

### Editor

- **The editor recomputes the whole pool on every rebuild**, including each
  selection click, group fold and splitter drag (`pool_editor_screen.dart:799`);
  stacks and tiers build every card eagerly. The card editor does a JSON
  round-trip twice per keystroke (`card_edit_sheet.dart:1326`, `:1450`).
- **Undo restores a whole pool snapshot**, silently reverting anything saved
  since that did not push an entry; no redo, no limit.
- **Destructive actions confirm inconsistently**: deleting a pool, a source, a
  slot, a booster or a format does not ask; deleting a quality does. Deleting a
  pool leaves its cover and drawn pictures on disk.
- **Unsaved card edits are lost** on a drag-down or a tap outside the sheet.
- Sort, grouping and filter are not remembered between visits (view and sizes are).
- Wheel mode lags the tierlist (fixed card size, no filter, no remembered quality).
- Basket mode tags only the dragged card when several are selected.
- Rarity can no longer be edited per card anywhere.

### Release and project

- **Licensing**: no LICENSE file and no credits page. Bundled without a recorded
  origin or licence: six card fonts, the frame pictures cut from a template,
  Master Duel type icons, a traced emblem. The wiki text (CC BY-SA) is
  attributed only on the pack-opening screen.
- **The release workflow has no test gate**, does not check that the tag equals
  the version in `pubspec.yaml`, ships debug-signed Android builds silently if
  the secrets are missing, and publishes no checksums.
- **The updater is never tested in CI** (its tests run on Windows only; the test
  job is Linux). Its file-swap test also failed once here when run with the
  whole suite and passed twice alone: a timing margin worth widening.
- **Updater edge cases**: no integrity check, no cancel during the download,
  files a new version dropped are kept, a partial copy restarts anyway, the
  script and log stay in the temp folder.
- **Flutter version**: CI pins 3.47.8, the project pins none, and on 3.50.1 the
  analyzer reports 76 deprecation notices (`material.dart` moving to
  `material_ui`). Raising the CI version turns it red until that migration.
- CI does five release builds on every push with no cancel of superseded runs;
  nothing checks that the generated translation files match the `.arb` files.
- Tests missing for: booster covers, the app shortcuts, the install dialog, the
  join and room screens, the CubeCobra import, the Yu-Gi-Oh! and MtG importers.
- Global mutable state makes tests order-dependent: the top-level router,
  `YgoKinds.splitNormalEffect`, the rarity colours, two static caches.
