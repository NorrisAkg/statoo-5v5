import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/app_database.dart';
import '../../ranking/application/ranking_providers.dart';
import '../../shared/application/shared_providers.dart';
import '../../stats/application/stats_providers.dart';
import '../../team/application/team_provider.dart';
import '../data/player_chemistry_repository.dart';
import '../data/players_repository.dart';
import '../domain/player.dart';
import '../domain/player_chemistry.dart';
import '../domain/player_detail_data.dart';

final Provider<PlayersRepository> playersRepositoryProvider =
    Provider<PlayersRepository>((ref) {
      return SqlitePlayersRepository(AppDatabase.instance);
    });

final Provider<PlayerChemistryRepository> playerChemistryRepositoryProvider =
    Provider<PlayerChemistryRepository>((ref) {
      return PlayerChemistryRepository(AppDatabase.instance);
    });

class PlayersNotifier extends AsyncNotifier<List<Player>> {
  @override
  Future<List<Player>> build() {
    final activeTeamId = ref.watch(activeTeamIdProvider);
    if (activeTeamId == null) return Future.value(const []);
    return ref
        .watch(playersRepositoryProvider)
        .getPlayers(teamId: activeTeamId);
  }

  Object get _creationScope {
    final service = ref.read(sharedServiceProvider);
    return (
      ref.read(activeTeamIdProvider),
      ref.read(playersRepositoryProvider),
      service,
      service.identity,
      service.groupId,
      service.accountId,
      service.token,
      service.baseUrl,
    );
  }

  Future<Player> addPlayer({
    required String name,
    String? nickname,
    String? avatarUrl,
  }) async {
    final teamId = ref.read(activeTeamIdProvider);
    if (teamId == null) throw StateError('No active team selected');
    final scope = _creationScope;
    final service = ref.read(sharedServiceProvider);
    final repository = ref.read(playersRepositoryProvider);
    await service.requireWrite(teamId, 'members');
    if (!ref.mounted ||
        _creationScope != scope ||
        !service.canWrite(teamId, 'members')) {
      throw StateError(
        'Le groupe ou vos droits ont changé. Rouvrez le formulaire.',
      );
    }
    final player = await repository.createPlayer(
      name: name,
      nickname: nickname,
      avatarUrl: avatarUrl,
      teamId: teamId,
    );
    if (!ref.mounted) return player;
    // A completed write remains in its original tenant, even after navigation.
    if (_creationScope == scope) {
      final current = state.value;
      if (current != null && current.every((p) => p.teamId == teamId)) {
        state = AsyncData([...current, player]);
      }
    }
    _invalidateAll(player.id);
    ref.invalidate(teamCountsProvider(teamId));
    return player;
  }

  String _requireTeamId() {
    final teamId = ref.read(activeTeamIdProvider);
    if (teamId == null) throw StateError('No active team selected');
    return teamId;
  }

  Future<void> updatePlayer({
    required String id,
    required String name,
    String? nickname,
  }) async {
    await ref
        .read(sharedServiceProvider)
        .requireWrite(_requireTeamId(), 'members');
    await ref
        .read(playersRepositoryProvider)
        .updatePlayer(
          id: id,
          teamId: _requireTeamId(),
          name: name,
          nickname: nickname,
        );
    final currentList = state.value;
    if (currentList != null) {
      state = AsyncData(
        currentList.map((p) {
          if (p.id == id) {
            return p.copyWith(
              name: name.trim(),
              nickname: (nickname != null && nickname.trim().isNotEmpty)
                  ? nickname.trim()
                  : null,
              updatedAt: DateTime.now(),
            );
          }
          return p;
        }).toList(),
      );
    }
    _invalidateAll(id);
  }

  Future<void> togglePlayerActive({
    required String id,
    required bool isActive,
  }) async {
    await ref
        .read(sharedServiceProvider)
        .requireWrite(_requireTeamId(), 'members');
    await ref
        .read(playersRepositoryProvider)
        .togglePlayerActive(
          id: id,
          teamId: _requireTeamId(),
          isActive: isActive,
        );
    final currentList = state.value;
    if (currentList != null) {
      state = AsyncData(
        currentList.map((p) {
          if (p.id == id) {
            return p.copyWith(isActive: isActive, updatedAt: DateTime.now());
          }
          return p;
        }).toList(),
      );
    }
    _invalidateAll(id);
  }

  Future<bool> removePlayer(String id) async {
    final teamId = _requireTeamId();
    await ref.read(sharedServiceProvider).requireWrite(teamId, 'members');
    final canDelete = await ref
        .read(playersRepositoryProvider)
        .canDeletePlayer(id, teamId: teamId);
    if (!canDelete) return false;
    await ref.read(playersRepositoryProvider).deletePlayer(id, teamId: teamId);
    final currentList = state.value;
    if (currentList != null) {
      state = AsyncData(currentList.where((p) => p.id != id).toList());
    }
    _invalidateAll(id);
    return true;
  }

  void _invalidateAll(String id) {
    ref
      ..invalidateSelf()
      ..invalidate(playerDetailProvider(id))
      ..invalidate(playerStatsProvider(id))
      ..invalidate(playerMatchHistoryProvider(id))
      ..invalidate(playerChemistryProvider(id))
      ..invalidate(canDeletePlayerProvider(id))
      ..invalidate(deletablePlayerIdsProvider)
      ..invalidate(standingsProvider)
      ..invalidate(standingsPerMatchProvider)
      ..invalidate(topScorersProvider)
      ..invalidate(topAssistsProvider)
      ..invalidate(topCardsProvider)
      ..invalidate(groupTotalsProvider);
  }

  /// Checks whether a player with the given [name] already exists in the
  /// active team. Pass [excludePlayerId] to ignore a specific player (for edits).
  Future<bool> isNameTaken(String name, {String? excludePlayerId}) async {
    final activeTeamId = ref.read(activeTeamIdProvider);
    if (activeTeamId == null) return false;
    return await ref
        .read(playersRepositoryProvider)
        .isNameTaken(
          name: name,
          teamId: activeTeamId,
          excludePlayerId: excludePlayerId,
        );
  }
}

final AsyncNotifierProvider<PlayersNotifier, List<Player>> playersListProvider =
    AsyncNotifierProvider<PlayersNotifier, List<Player>>(PlayersNotifier.new);

// Inferred Riverpod provider family type.
// ignore: specify_nonobvious_property_types
final playerDetailProvider = FutureProvider.autoDispose.family<Player?, String>(
  (ref, playerId) async {
    final teamId = ref.watch(activeTeamIdProvider);
    if (teamId == null) return null;
    final playersAsync = ref.watch(playersListProvider);
    final inMemory = playersAsync.value
        ?.where((p) => p.id == playerId && p.teamId == teamId)
        .firstOrNull;
    if (inMemory != null) return inMemory;
    return await ref
        .watch(playersRepositoryProvider)
        .getPlayer(playerId, teamId: teamId);
  },
);

// Inferred Riverpod provider family type.
// ignore: specify_nonobvious_property_types
final playerStatsProvider = FutureProvider.autoDispose
    .family<PlayerDetailStats, String>((ref, playerId) {
      final teamId = ref.watch(activeTeamIdProvider);
      if (teamId == null) return const PlayerDetailStats.empty();
      return ref
          .watch(playersRepositoryProvider)
          .getPlayerStats(playerId, teamId: teamId);
    });

// Inferred Riverpod provider family type.
// ignore: specify_nonobvious_property_types
final playerMatchHistoryProvider = FutureProvider.autoDispose
    .family<List<PlayerMatchHistoryItem>, String>((ref, playerId) {
      final teamId = ref.watch(activeTeamIdProvider);
      if (teamId == null) return const <PlayerMatchHistoryItem>[];
      return ref
          .watch(playersRepositoryProvider)
          .getPlayerMatchHistory(playerId, teamId: teamId);
    });

// Inferred Riverpod provider family type.
// ignore: specify_nonobvious_property_types
final canDeletePlayerProvider = FutureProvider.autoDispose.family<bool, String>(
  (ref, playerId) {
    final teamId = ref.watch(activeTeamIdProvider);
    if (teamId == null) return false;
    return ref
        .watch(playersRepositoryProvider)
        .canDeletePlayer(playerId, teamId: teamId);
  },
);

final FutureProvider<Set<String>> deletablePlayerIdsProvider =
    FutureProvider<Set<String>>((ref) {
      final teamId = ref.watch(activeTeamIdProvider);
      if (teamId == null) return const <String>{};
      return ref
          .watch(playersRepositoryProvider)
          .getDeletablePlayerIds(teamId: teamId);
    });

// Inferred Riverpod provider family type.
// ignore: specify_nonobvious_property_types
final playerChemistryProvider = FutureProvider.autoDispose
    .family<PlayerChemistry, String>((ref, playerId) async {
      final teamId = ref.watch(activeTeamIdProvider);
      if (teamId == null) return PlayerChemistry.empty;
      final history = await ref.watch(
        playerMatchHistoryProvider(playerId).future,
      );
      final closedRanked = history
          .where((m) => m.isClosed && m.isRanked)
          .length;
      if (closedRanked < PlayerChemistry.minSharedMatches) {
        return PlayerChemistry.empty;
      }
      return await ref
          .watch(playerChemistryRepositoryProvider)
          .getPlayerChemistry(playerId, teamId: teamId);
    });
