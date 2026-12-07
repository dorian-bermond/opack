import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../cube/data/cube_repository.dart';
import '../../cube/domain/cube.dart';
import '../../catalog/domain/models.dart';
import '../data/pool_repository.dart';
import '../domain/play_pool.dart';
import '../domain/pool.dart';
import 'pool_widgets.dart';

/// The pool a screen belongs to, for actions on a card that edit the pool
/// (choosing its artwork). `null` outside of a pool screen.
/// Under this, a card's fields may be edited (the pool editor): the
/// details sheet and the rows offer the editor; nowhere else.
class CardEditing extends InheritedWidget {
  const CardEditing({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<CardEditing>() != null;

  @override
  bool updateShouldNotify(CardEditing oldWidget) => false;
}

class PoolScope extends InheritedWidget {
  const PoolScope({super.key, required this.poolId, required this.pool, this.play, required super.child});

  final String poolId;
  final Pool pool;

  /// The pool as resolved, when the scope comes from a [PoolLoader].
  final PlayPool? play;

  static PlayPool? playOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PoolScope>()?.play;

  static Pool? poolOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PoolScope>()?.pool;

  /// Moves [card] to the pool's sideboard, or back to its mainboard;
  /// nothing (false) outside a pool.
  static bool toggleSideboard(BuildContext context, WidgetRef ref, CardData card) {
    final scope = context.dependOnInheritedWidgetOfExactType<PoolScope>();
    if (scope == null) return false;
    ref.read(poolsProvider.notifier).change(
        scope.poolId, (p) => p.withSideboard([card.id], aside: !p.isSideboard(card.id)));
    return true;
  }

  static String? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PoolScope>()?.poolId;

  /// The color the pool gives [card]'s marker, `null` to leave it to the
  /// rarity (no pool around, or the rarity chosen).
  static Color? markerColorOf(BuildContext context, CardData card) {
    final pool = context.dependOnInheritedWidgetOfExactType<PoolScope>()?.pool;
    return pool?.markerColorOf(card.id, (tag) => valueColor(pool, tag));
  }

  @override
  bool updateShouldNotify(PoolScope oldWidget) => oldWidget.poolId != poolId || oldWidget.pool != pool;
}

/// Finds the saved pool [poolId] and loads its sets and cubes, then builds
/// [builder] with it ready to deal, under a [PoolScope].
class PoolLoader extends ConsumerWidget {
  const PoolLoader({super.key, required this.poolId, required this.builder});

  final String poolId;
  final Widget Function(BuildContext context, PlayPool pool) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cubes = ref.watch(cubesProvider);
    final pools = ref.watch(poolsProvider);
    // While a save reloads the pools, keep showing the last data so screens
    // keep their state instead of flashing a spinner.
    if (!cubes.hasValue || !pools.hasValue) {
      if (cubes.error ?? pools.error case final error?) return _Failed('$error');
      return const _Loading();
    }

    final Pool? pool = pools.value!.where((p) => p.id == poolId).firstOrNull;
    if (pool == null) return const _Failed(null);

    return ref.watch(poolSetsProvider(poolSetsKey(pool))).when(
          loading: () => const _Loading(),
          error: (error, _) => _Failed('$error'),
          data: (sets) {
            final play = PlayPool.resolve(pool, sets: sets, cubes: {
              for (final Cube cube in cubes.value!) cube.id: cube,
            });
            return PoolScope(
              poolId: pool.id,
              pool: pool,
              play: play,
              child: Builder(builder: (context) => builder(context, play)),
            );
          },
        );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _Failed extends StatelessWidget {
  const _Failed(this.message);

  final String? message;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: message == null ? const Icon(Icons.error_outline) : Text(message!),
        ),
      );
}

/// Shown when a pool cannot deal enough packs for the mode.
class PoolTooSmall extends StatelessWidget {
  const PoolTooSmall({super.key, required this.pool, required this.neededPacks});

  final PlayPool pool;

  /// Packs the mode needs: one to open, the sealed pack count, or two draft
  /// seats.
  final int neededPacks;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(pool.name)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            pool.entries.isEmpty
                ? l10n.poolEmptyHint
                : l10n.poolTooSmall(pool.packCount ?? 0, pool.packSize, neededPacks),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

/// Finds the saved pools [poolIds] (in that order) and loads their sets
/// and cubes, then builds [builder] with them ready to deal: a chaos
/// game draws its boosters from several pools at once.
class PoolsLoader extends ConsumerWidget {
  const PoolsLoader({super.key, required this.poolIds, required this.builder});

  final List<String> poolIds;
  final Widget Function(BuildContext context, List<PlayPool> pools) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cubes = ref.watch(cubesProvider);
    final pools = ref.watch(poolsProvider);
    if (!cubes.hasValue || !pools.hasValue) {
      if (cubes.error ?? pools.error case final error?) return _Failed('$error');
      return const _Loading();
    }
    final saved = {
      for (final id in poolIds)
        for (final pool in pools.value!.where((p) => p.id == id)) id: pool,
    };
    if (saved.isEmpty) return const _Failed(null);
    final cubesById = {for (final Cube cube in cubes.value!) cube.id: cube};
    final plays = <String, PlayPool>{};
    for (final MapEntry(key: id, value: pool) in saved.entries) {
      final sets = ref.watch(poolSetsProvider(poolSetsKey(pool)));
      if (sets.hasError) return _Failed('${sets.error}');
      if (!sets.hasValue) return const _Loading();
      plays[id] = PlayPool.resolve(pool, sets: sets.value!, cubes: cubesById);
    }
    // In the order asked, a pool as often as it is listed.
    return builder(context, [for (final id in poolIds) ?plays[id]]);
  }
}
