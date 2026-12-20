import '../../../core/data/app_database.dart';
import '../domain/group_records.dart';
import 'group_stats_repository.dart';

/// Keep the historical API on the same audited snapshot as the Stats screen.
class GroupRecordsRepository {
  GroupRecordsRepository(this._appDatabase);
  final AppDatabase _appDatabase;

  Future<List<FunRecord>> getGroupRecords({required String teamId}) async =>
      (await GroupStatsRepository(_appDatabase).getGroupStats(teamId: teamId))
          .records;
}
