import 'package:go_router/go_router.dart';

import '../features/catalog/domain/models.dart';
import '../features/cube/presentation/cube_list.dart';
import '../features/draft/presentation/draft_screen.dart';
import '../features/packs/presentation/pack_opening_screen.dart';
import '../features/multiplayer/presentation/join_screen.dart';
import '../features/multiplayer/presentation/room_screen.dart';
import '../features/play/presentation/play_draft_screen.dart';
import '../features/play/presentation/play_screen.dart';
import '../features/play/presentation/play_sealed_screen.dart';
import '../features/pools/presentation/copies_screen.dart';
import '../features/pools/presentation/pool_composition_screen.dart';
import '../features/pools/presentation/pool_details_screen.dart';
import '../features/pools/presentation/pool_editor_screen.dart';
import '../features/pools/presentation/pool_formats_screen.dart';
import '../features/pools/presentation/pool_stats_screen.dart';
import '../features/card_info/domain/card_filter.dart';
import '../features/pools/presentation/pools_screen.dart';
import '../features/pools/presentation/tag_wheel_screen.dart';
import '../features/pools/presentation/tierlist_screen.dart';
import '../shared/widgets/settings_screen.dart';
import '../features/sealed/presentation/sealed_screen.dart';

/// `/`: every pool of every game, the app's main screen.
const poolsPath = '/';

/// `/cubes`: the imported cubes of every game, to manage them.
const cubesPath = '/cubes';

/// `/settings`: the settings page.
const settingsPath = '/settings';

/// `/game/<game>/pool/<id>/<mode>`, mode being one of the pool's pages
/// routed below (`open`, `sealed`, `draft`, `edit`, `details`…). The game
/// segment keeps pool ids unique per game.
String poolModePath(Game game, String poolId, String mode) =>
    '/game/${game.name}/pool/${Uri.encodeComponent(poolId)}/$mode';

/// Joining a room others host on the local network.
const joinPath = '/join';

/// `/play`: who plays, what, from which pools; `/play/sealed` and
/// `/play/draft` run the hot-seat and chaos games it starts.
const playPath = '/play';

final router = GoRouter(
  routes: [
    GoRoute(
      path: poolsPath,
      builder: (context, state) => const PoolsScreen(),
      routes: [
        GoRoute(
          path: 'cubes',
          builder: (context, state) => const CubesScreen(),
        ),
        GoRoute(
          path: 'settings',
          builder: (context, state) => const SettingsScreen(),
        ),
        GoRoute(
          path: 'join',
          builder: (context, state) => const JoinScreen(),
        ),
        GoRoute(
          path: 'play',
          builder: (context, state) => const PlayScreen(),
          routes: [
            GoRoute(
              path: 'sealed',
              builder: (context, state) => PlaySealedScreen(
                poolId: state.uri.queryParameters['pool'],
                formatId: state.uri.queryParameters['format'],
                poolIds: _ids(state.uri.queryParameters['pools']),
                ordered: state.uri.queryParameters['ordered'] == '1',
                packs: int.tryParse(state.uri.queryParameters['packs'] ?? '') ?? 6,
                players: int.tryParse(state.uri.queryParameters['players'] ?? '') ?? 1,
              ),
            ),
            GoRoute(
              path: 'draft',
              builder: (context, state) => PlayDraftScreen(
                poolId: state.uri.queryParameters['pool'],
                formatId: state.uri.queryParameters['format'],
                poolIds: _ids(state.uri.queryParameters['pools']),
                ordered: state.uri.queryParameters['ordered'] == '1',
                rounds: int.tryParse(state.uri.queryParameters['rounds'] ?? '') ?? 3,
                seats: int.tryParse(state.uri.queryParameters['seats'] ?? '') ?? 8,
                players: int.tryParse(state.uri.queryParameters['players'] ?? '') ?? 1,
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'game/:game',
          // The game is no longer chosen up front: its pools live on the root.
          redirect: (context, state) =>
              state.fullPath == '/game/:game' ? poolsPath : null,
          builder: (context, state) => const PoolsScreen(),
          routes: [
            GoRoute(
              path: 'pool/:pool/open',
              builder: (context, state) =>
                  PackOpeningScreen(game: _game(state), poolId: _pool(state)),
            ),
            GoRoute(
              path: 'pool/:pool/sealed',
              builder: (context, state) => SealedScreen(
                  game: _game(state), poolId: _pool(state), formatId: state.uri.queryParameters['format']),
            ),
            GoRoute(
              path: 'pool/:pool/draft',
              builder: (context, state) => DraftScreen(
                  game: _game(state), poolId: _pool(state), formatId: state.uri.queryParameters['format']),
            ),
            GoRoute(
              path: 'pool/:pool/formats',
              builder: (context, state) => PoolFormatsScreen(poolId: _pool(state)),
            ),
            GoRoute(
              path: 'pool/:pool/edit',
              builder: (context, state) =>
                  PoolEditorScreen(poolId: _pool(state), taggingTag: state.uri.queryParameters['tag']),
            ),
            GoRoute(
              path: 'pool/:pool/tierlist',
              builder: (context, state) => TierlistScreen(
                poolId: _pool(state),
                quality: state.uri.queryParameters['quality'],
                tag: state.uri.queryParameters['tag'],
              ),
            ),
            GoRoute(
              path: 'pool/:pool/details',
              builder: (context, state) => PoolDetailsScreen(poolId: _pool(state)),
            ),
            GoRoute(
              path: 'pool/:pool/room',
              builder: (context, state) =>
                  RoomScreen(poolId: _pool(state), formatId: state.uri.queryParameters['format']),
            ),
            GoRoute(
              path: 'pool/:pool/wheel',
              builder: (context, state) => TagWheelScreen(poolId: _pool(state), quality: state.uri.queryParameters['quality']),
            ),
            GoRoute(
              path: 'pool/:pool/copies',
              builder: (context, state) => CopiesScreen(poolId: _pool(state)),
            ),
            GoRoute(
              path: 'pool/:pool/stats',
              // The editor hands over its filters, to start with the same cards.
              builder: (context, state) => PoolStatsScreen(
                poolId: _pool(state),
                filter: switch (state.extra) { final CardFilter filter => filter, _ => null },
              ),
            ),
            GoRoute(
              path: 'pool/:pool/composition',
              builder: (context, state) => PoolCompositionScreen(poolId: _pool(state)),
            ),
          ],
        ),
      ],
    ),
  ],
);

Game _game(GoRouterState state) => Game.values.byName(state.pathParameters['game']!);

String _pool(GoRouterState state) => state.pathParameters['pool']!;

/// Pool ids listed with commas in a query, none for nothing.
List<String> _ids(String? listed) => [for (final id in (listed ?? '').split(',')) if (id.isNotEmpty) id];
