import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/app_database.dart';
import '../../team/application/team_provider.dart';
import '../data/group_records_repository.dart';
import '../data/group_stats_repository.dart';
import '../data/stats_repository.dart';
import '../domain/group_records.dart';
import '../domain/group_stats.dart';
import '../domain/group_totals.dart';

final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  return SqliteStatsRepository(AppDatabase.instance);
});

final groupTotalsProvider = FutureProvider<GroupTotals>((ref) {
  final repo = ref.watch(statsRepositoryProvider);
  final activeTeamId = ref.watch(activeTeamIdProvider);
  if (activeTeamId == null) return Future.value(const GroupTotals.empty());
  return repo.getGroupTotals(teamId: activeTeamId);
});

final Provider<GroupRecordsRepository> groupRecordsRepositoryProvider =
    Provider<GroupRecordsRepository>((ref) {
      return GroupRecordsRepository(AppDatabase.instance);
    });

final FutureProvider<List<FunRecord>> groupRecordsProvider =
    FutureProvider<List<FunRecord>>((ref) async {
      final activeTeamId = ref.watch(activeTeamIdProvider);
      if (activeTeamId == null) return const [];
      if (ref.watch(statsRepositoryProvider) is! SqliteStatsRepository) {
        return const [];
      }
      return await ref
          .watch(groupRecordsRepositoryProvider)
          .getGroupRecords(teamId: activeTeamId);
    });

final groupStatsRepositoryProvider = Provider<GroupStatsRepository>(
  (ref) => GroupStatsRepository(AppDatabase.instance),
);
final groupStatsProvider = FutureProvider<GroupStats>((ref) async {
  final group = ref.watch(activeTeamIdProvider);
  if (group == null) return GroupStats.empty();
  // Existing controllers and snapshot imports already invalidate this signal.
  // Audit fresh facts instead of relying on the legacy aggregate's clamped gap.
  final revision = ref.watch(groupTotalsProvider.future);
  final repository = ref.watch(groupStatsRepositoryProvider);
  await revision;
  if (!ref.mounted) return GroupStats.empty();
  return await repository.getGroupStats(teamId: group);
});
