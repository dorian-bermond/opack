import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings/card_languages.dart';
import '../../features/card_render/generated_card.dart';
import '../../features/card_text/presentation/card_details_sheet.dart';
import '../../features/card_text/data/card_text_repository.dart';
import '../../features/catalog/domain/models.dart';
import '../../features/pools/presentation/pool_loader.dart';
import '../../l10n/app_localizations.dart';
import '../images/card_image_cache.dart';

/// The colors chosen for rarities, over the defaults; saved across
/// launches. [RarityPresentation.color] reads them.
final rarityColorsProvider = NotifierProvider<RarityColorsSetting, Map<Rarity, Color>>(RarityColorsSetting.new);

class RarityColorsSetting extends Notifier<Map<Rarity, Color>> {
  static String _key(Rarity rarity) => 'rarityColor:${rarity.name}';

  @override
  Map<Rarity, Color> build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final colors = {
      for (final rarity in Rarity.values)
        if (prefs.getInt(_key(rarity)) case final argb?) rarity: Color(argb),
    };
    RarityPresentation._chosen = colors;
    return colors;
  }

  /// Colors [rarity], or restores its default with `null`.
  void set(Rarity rarity, Color? color) {
    final prefs = ref.read(sharedPreferencesProvider);
    if (color == null) {
      prefs.remove(_key(rarity));
    } else {
      prefs.setInt(_key(rarity), color.toARGB32());
    }
    final colors = {for (final MapEntry(:key, :value) in state.entries) if (key != rarity) key: value, rarity: ?color};
    RarityPresentation._chosen = colors;
    state = colors;
  }
}

extension RarityPresentation on Rarity {
  /// The chosen colors, kept here so [color] stays a plain getter.
  static Map<Rarity, Color> _chosen = const {};

  String label(AppLocalizations l10n) => switch (this) {
        Rarity.common => l10n.rarityCommon,
        Rarity.uncommon => l10n.rarityUncommon,
        Rarity.rare => l10n.rarityRare,
        Rarity.mythic => l10n.rarityMythic,
        Rarity.superRare => l10n.raritySuperRare,
        Rarity.ultraRare => l10n.rarityUltraRare,
        Rarity.special => l10n.raritySpecial,
        Rarity.secretRare => l10n.raritySecretRare,
        Rarity.leader => l10n.rarityLeader,
        Rarity.parallel => l10n.rarityParallel,
        Rarity.manga => l10n.rarityManga,
        Rarity.treasure => l10n.rarityTreasure,
      };

  Color get color => _chosen[this] ?? defaultColor;

  Color get defaultColor => switch (this) {
        Rarity.common => Colors.blueGrey,
        Rarity.uncommon => Colors.teal,
        Rarity.rare => Colors.amber.shade700,
        Rarity.superRare => Colors.lightBlue,
        Rarity.ultraRare => Colors.purple,
        Rarity.mythic => Colors.deepOrange,
        Rarity.special => Colors.indigo,
        Rarity.secretRare => Colors.pink,
        Rarity.leader => Colors.cyan.shade700,
        Rarity.parallel => Colors.lime.shade700,
        Rarity.manga => Colors.red.shade900,
        Rarity.treasure => Colors.yellow.shade600,
      };
}

extension BoosterTypePresentation on BoosterType {
  String label(AppLocalizations l10n) => switch (this) {
        BoosterType.play => l10n.boosterPlay,
        BoosterType.draft => l10n.boosterDraft,
        BoosterType.standard => l10n.boosterStandard,
        BoosterType.set => l10n.boosterSet,
        BoosterType.collector => l10n.boosterCollector,
      };
}

/// How a revealed card shows its rarity: not at all (the default), a
/// colored border around it, or a small colored dot at its bottom center.
enum RarityMarker { none, border, dot }

/// The chosen [RarityMarker], saved across launches.
final rarityMarkerProvider = NotifierProvider<RarityMarkerSetting, RarityMarker>(RarityMarkerSetting.new);

class RarityMarkerSetting extends Notifier<RarityMarker> {
  static const _key = 'rarityMarker';

  @override
  RarityMarker build() =>
      RarityMarker.values.asNameMap()[ref.read(sharedPreferencesProvider).getString(_key)] ?? RarityMarker.none;

  void select(RarityMarker marker) {
    ref.read(sharedPreferencesProvider).setString(_key, marker.name);
    state = marker;
  }
}

/// Width over height of a card: Yu-Gi-Oh! cards are 59 × 86 mm, MtG and
/// One Piece ones 63 × 88 mm.
double cardAspectRatio(CardData card) =>
    card.passcode != null || card.id.startsWith('YGO-') ? 59 / 86 : 63 / 88;

/// Under this, the cards of the pool's sideboard are drawn in black and
/// white (the tierlist showing them beside the mainboard).
class SideboardGrey extends InheritedWidget {
  const SideboardGrey({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SideboardGrey>() != null;

  @override
  bool updateShouldNotify(SideboardGrey oldWidget) => false;
}

/// Black and white: the look of a card set aside.
const greyscaleFilter = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
]);

/// Width over height of [game]'s cards (see [cardAspectRatio]).
double gameCardAspect(Game game) => game == Game.ygo ? 59 / 86 : 63 / 88;

/// A card face (its picture once downloaded, else name and rarity), or its
/// back while [revealed] is false. Long-press or right-click a revealed card
/// for its text and text versions, or for [onMenu] when given.
class CardTile extends ConsumerWidget {
  static bool get _shiftHeld => HardwareKeyboard.instance.isShiftPressed;

  /// [child] in black and white when [greyed].
  static Widget _greyed(bool greyed, Widget child) =>
      greyed ? ColorFiltered(colorFilter: greyscaleFilter, child: child) : child;

  bool _toggleSideboard(BuildContext context, WidgetRef ref) => PoolScope.toggleSideboard(context, ref, card);

  const CardTile({
    super.key,
    required this.card,
    this.revealed = true,
    this.onTap,
    this.onMenu,
    this.hideRarity = false,
  });

  final CardData card;
  final bool revealed;
  final VoidCallback? onTap;

  /// Replaces the card's details on a right-click (at the pointer) or a
  /// long-press (at the card's center): opens a menu at that global position.
  final void Function(Offset position)? onMenu;

  /// Leaves the rarity marker out (in a tierlist, the tier says it all).
  final bool hideRarity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = dataLanguage(ref, context);
    final name = shownName(ref, card, language);
    void details() => showCardDetails(context, card,
        poolId: PoolScope.of(context), play: PoolScope.playOf(context), editable: CardEditing.of(context));
    final source = cardImageSource(card, language: pictureLanguage(ref, context));
    final image = revealed && source != null ? ref.watch(cardImageProvider(source)).value : null;

    // A card edited for its pool is drawn from its details, not scanned.
    final drawn = revealed ? generatedYgoInfo(ref, PoolScope.playOf(context), card) : null;
    final face = drawn == null ? null : GeneratedYgoCard(card: card, info: drawn);

    final previewSize = ref.watch(cardHoverPreviewSizeProvider);
    final preview = revealed &&
        (image != null || face != null) &&
        previewSize != HoverPreviewSize.none &&
        !ref.watch(hoverPreviewSuppressedProvider);
    final marker = hideRarity ? null : ref.watch(rarityMarkerProvider);
    ref.watch(rarityColorsProvider); // rebuilds when a rarity color changes
    final dot = revealed && marker == RarityMarker.dot;
    // The pool may color the marker by another quality than the rarity.
    final markerColor = PoolScope.markerColorOf(context, card) ?? card.rarity.color;

    final greyed = SideboardGrey.of(context) && (PoolScope.poolOf(context)?.isSideboard(card.id) ?? false);
    return AspectRatio(
      aspectRatio: cardAspectRatio(card),
      child: _greyed(greyed, HoverPreview(
        enabled: preview,
        size: previewSize,
        image: image,
        face: face,
        ratio: cardAspectRatio(card),
        child: _RarityGlow(
        enabled: !revealed,
        color: markerColor,
        child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: revealed && marker == RarityMarker.border ? markerColor : theme.colorScheme.outline,
            width: marker == RarityMarker.border ? 3 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          onLongPress: !revealed
              ? null
              : switch (onMenu) {
                  null => details,
                  final menu => () {
                      final box = context.findRenderObject()! as RenderBox;
                      menu(box.localToGlobal(box.size.center(Offset.zero)));
                    },
                },
          onSecondaryTap: revealed && onMenu == null && !_shiftHeld ? details : null,
          onSecondaryTapUp: !revealed
              ? null
              : (tap) {
                  // Shift held: the card crosses to the sideboard, or back.
                  if (_shiftHeld && _toggleSideboard(context, ref)) return;
                  if (onMenu != null) onMenu!(tap.globalPosition);
                },
          child: Stack(
            fit: StackFit.expand,
            children: [
          // The front (the picture, the drawn card or the name) under the
          // back, which fades out once the card is revealed.
          image != null || face != null
                    ? Stack(
                        key: const ValueKey('picture'),
                        fit: StackFit.expand,
                        children: [
                          if (face != null)
                            FittedBox(key: ValueKey('drawn-${card.id}'), fit: BoxFit.cover, child: face)
                          else
                            Image.file(image!, fit: BoxFit.cover),
                          if (card.foil)
                            Positioned(
                              top: 4,
                              right: 4,
                              child: Icon(Icons.auto_awesome,
                                  size: 16, color: theme.colorScheme.tertiary),
                            ),
                        ],
                      )
                    : Padding(
                        key: const ValueKey('front'),
                        padding: const EdgeInsets.all(8),
                        // A small tile has room for the name alone; a larger one
                        // adds the rarity and the code at the bottom.
                        child: LayoutBuilder(
                          builder: (context, constraints) => constraints.maxHeight < 110 || constraints.maxWidth < 70
                              ? Text(
                                  name,
                                  style: theme.textTheme.labelSmall,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        name,
                                        style: theme.textTheme.titleSmall,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (card.foil)
                                      Row(
                                        children: [
                                          Icon(Icons.auto_awesome, size: 14, color: theme.colorScheme.tertiary),
                                          const SizedBox(width: 4),
                                          Text(l10n.foil, style: theme.textTheme.labelSmall),
                                        ],
                                      ),
                                    Text(
                                      card.rarity.label(l10n),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall?.copyWith(color: markerColor),
                                    ),
                                    Text(card.id, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall),
                                  ],
                                ),
                        ),
                      ),
          IgnorePointer(
            ignoring: revealed,
            child: AnimatedOpacity(
              opacity: revealed ? 0 : 1,
              duration: const Duration(milliseconds: 250),
              child: ColoredBox(
                    key: const ValueKey('back'),
                    color: theme.colorScheme.primaryContainer,
                    child: Center(
                      child: Icon(
                        Icons.style,
                        size: 32,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
            ),
          ),
              if (dot)
                Positioned(
                  bottom: 5,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      key: const Key('rarityDot'),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: markerColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 2)],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
      )),
    );
  }
}

/// Shows [image] (or [face]) large, next to the pointer, once it has
/// hovered [child] for a moment, until it leaves, at the chosen [size]: a
/// card, or any picture ([ratio] its width over height). Nothing on touch
/// screens, where there is no hover.
class HoverPreview extends StatefulWidget {
  /// Whether a right button is held down somewhere in the app: no preview
  /// shows meanwhile, and one showing goes (see [AppShortcuts]).
  static final secondaryHeld = ValueNotifier<bool>(false);

  const HoverPreview({
    super.key,
    required this.enabled,
    required this.size,
    required this.image,
    this.face,
    required this.ratio,
    required this.child,
  });

  final bool enabled;
  final HoverPreviewSize size;
  final File? image;

  /// The card drawn rather than scanned, shown in place of [image].
  final Widget? face;

  /// Width over height of the card, so the preview has no bars.
  final double ratio;
  final Widget child;

  /// How long the pointer rests on the card before the preview shows.
  static const delay = Duration(milliseconds: 450);

  /// The preview's width; the card's text reads at this size.
  static const width = 360.0;

  /// The width of the large preview.
  static const largeWidth = 540.0;

  /// The room kept around a preview at the window's edges.
  static const margin = 8.0;

  @override
  State<HoverPreview> createState() => _HoverPreviewState();
}

class _HoverPreviewState extends State<HoverPreview> {
  Timer? _timer;
  OverlayEntry? _entry;
  Offset _pointer = Offset.zero;

  @override
  void didUpdateWidget(HoverPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || widget.image != oldWidget.image || widget.size != oldWidget.size) _hide();
  }

  @override
  void dispose() {
    HoverPreview.secondaryHeld.removeListener(_onSecondary);
    _hide();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    HoverPreview.secondaryHeld.addListener(_onSecondary);
  }

  /// A right button pressed: whatever shows goes, nothing shows until it
  /// is let go.
  void _onSecondary() {
    if (HoverPreview.secondaryHeld.value) _hide();
  }

  void _enter(PointerEnterEvent event) {
    if (!widget.enabled || HoverPreview.secondaryHeld.value) return;
    _pointer = event.position;
    _timer?.cancel();
    _timer = Timer(HoverPreview.delay, _show);
  }

  void _move(PointerHoverEvent event) {
    _pointer = event.position;
    _entry?.markNeedsBuild();
  }

  void _hide() {
    _timer?.cancel();
    _timer = null;
    final entry = _entry;
    _entry = null;
    if (entry == null) return;
    // The card may go while the tree is being built (the last card of a
    // stack flying out under the pointer): the overlay is cleaned up
    // once the frame is done, not in the middle of it.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        entry.remove();
        entry.dispose();
      });
    } else {
      entry.remove();
      entry.dispose();
    }
  }

  void _show() {
    final image = widget.image;
    if (!mounted || (image == null && widget.face == null) || _entry != null) return;
    if (HoverPreview.secondaryHeld.value) return;
    final overlay = Overlay.of(context);
    _entry = OverlayEntry(builder: (context) {
      final size = MediaQuery.sizeOf(context);
      const margin = HoverPreview.margin;
      // The largest card the window holds.
      final roomHeight = (size.height - 2 * margin).clamp(1.0, double.infinity);
      final roomWidth = (size.width - 2 * margin).clamp(1.0, double.infinity);
      final fitWidth = roomHeight * widget.ratio < roomWidth ? roomHeight * widget.ratio : roomWidth;
      Widget picture(double width) => Material(
            key: const Key('cardPreview'),
            elevation: 12,
            borderRadius: BorderRadius.circular(width / 22),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: width,
              height: width / widget.ratio,
              child: switch (widget.face) {
                final face? => FittedBox(fit: BoxFit.cover, child: face),
                null => Image.file(image!, fit: BoxFit.cover),
              },
            ),
          );
      if (widget.size == HoverPreviewSize.fullscreen) {
        // Alone in the middle, the rest of the window dimmed.
        return Positioned.fill(
          child: IgnorePointer(
            child: ColoredBox(
              key: const Key('cardPreviewScrim'),
              color: Colors.black.withValues(alpha: 0.6),
              child: Center(child: picture(fitWidth)),
            ),
          ),
        );
      }
      // The large one never taller than the window.
      final width = widget.size == HoverPreviewSize.large
          ? (HoverPreview.largeWidth < fitWidth ? HoverPreview.largeWidth : fitWidth)
          : HoverPreview.width;
      final height = width / widget.ratio;
      // Beside the pointer, flipped to the left or clamped when short on room.
      var left = _pointer.dx + 24;
      if (left + width > size.width) left = _pointer.dx - 24 - width;
      final top =
          (_pointer.dy - height / 2).clamp(margin, (size.height - height - margin).clamp(margin, double.infinity));
      return Positioned(
        left: left.clamp(margin, (size.width - width - margin).clamp(margin, double.infinity)),
        top: top,
        child: IgnorePointer(child: picture(width)),
      );
    });
    overlay.insert(_entry!);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: _enter,
        onHover: _move,
        onExit: (_) => _hide(),
        child: widget.child,
      );
}

/// A rarity-colored glow around a face-down card while the pointer hovers
/// or presses it: a hint of what is about to be revealed.
class _RarityGlow extends StatefulWidget {
  const _RarityGlow({required this.enabled, required this.color, required this.child});

  final bool enabled;
  final Color color;
  final Widget child;

  @override
  State<_RarityGlow> createState() => _RarityGlowState();
}

class _RarityGlowState extends State<_RarityGlow> {
  bool _hovered = false;

  // The exit callback also fires while this widget is being removed (the
  // pointer is still over it), in the middle of a frame when a rebuild is
  // not allowed: apply it after the frame, and only if still mounted.
  void _hover(bool hovered) {
    if (!mounted || hovered == _hovered) return;
    _hovered = hovered;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      setState(() {});
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final glowing = widget.enabled && _hovered;
    return MouseRegion(
      onEnter: (_) => _hover(true),
      onExit: (_) => _hover(false),
      child: Listener(
        onPointerDown: (_) => _hover(true),
        onPointerUp: (_) => _hover(false),
        onPointerCancel: (_) => _hover(false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            boxShadow: glowing
                ? [BoxShadow(color: widget.color.withValues(alpha: 0.8), blurRadius: 18, spreadRadius: 3)]
                : const [],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Responsive grid of card tiles.
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.itemCount, required this.itemBuilder});

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        childAspectRatio: 63 / 88,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: itemCount,
      itemBuilder: itemBuilder,
    );
  }
}
