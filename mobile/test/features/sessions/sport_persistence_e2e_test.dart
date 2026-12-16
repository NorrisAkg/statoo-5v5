import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/finance/data/finance_repository.dart';
import 'package:statoo/features/finance/domain/financial_point.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/data/sessions_repository.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/settings/application/settings_provider.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/team/application/team_provider.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  for (final tournament in [false, true]) {
    test(
      'SP01/09/18 SQLite creation → live → close → finance, tournament=$tournament',
      () async {
        final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
        addTearDown(db.close);
        final app = AppDatabase.forTesting(db);
        await app.initSchemaForTest(db);
        for (final g in ['g', 'other']) {
          await db.insert('teams', {
            'id': g,
            'name': g,
            'format': '5v5',
            'created_at': '2026-12-16',
          });
          for (var i = 0; i < 6; i++) {
            await db.insert('players', {
              'id': '${g}_$i',
              'team_id': g,
              'name': 'Player $i',
              'created_at': '2026-12-16',
              'updated_at': '2026-12-16',
            });
          }
        }
        final untouched = await db.query(
          'players',
          where: 'team_id = ?',
          whereArgs: ['other'],
        );
        final service = SharedService(app);
        final repository = SqliteSessionsRepository(app);
        final scope = ProviderContainer(
          overrides: [
            activeTeamIdProvider.overrideWith(
              () => ActiveTeamIdNotifier(initialValue: 'g'),
            ),
            sharedServiceProvider.overrideWithValue(service),
            sessionsRepositoryProvider.overrideWithValue(repository),
            minPlayersPerSessionProvider.overrideWith(
              () => MinPlayersNotifier(initialValue: 6),
            ),
          ],
        );
        addTearDown(scope.dispose);
        final controller = scope.read(sessionsControllerProvider);
        final id = await controller.createDraftSession(
          playedAt: DateTime(2026, 12, 16),
          isRanked: true,
          allowUnevenTeams: false,
          sessionType: tournament
              ? SessionType.tournament3
              : SessionType.classic2,
          playerTeamAssignments: {
            for (var i = 0; i < 6; i++)
              'g_$i': tournament
                  ? ['A', 'B', 'C'][i ~/ 2]
                  : i < 3
                  ? 'A'
                  : 'B',
          },
        );
        expect(await repository.getActiveSessionId(teamId: 'g'), id);
        var people = await repository.getSessionParticipants(id, teamId: 'g');
        final a = people.where((p) => p.participation.team == Team.a).toList();
        final goal = await controller.recordLive(id, {
          'type': 'goal',
          'team': 'A',
          'player': a[0].participation.id,
          'assist': a[1].participation.id,
          'delta': 1,
        });
        await controller.recordLive(id, {
          'type': 'goal',
          'team': 'A',
          'player': a[1].participation.id,
          'assist': null,
          'delta': 1,
        }, edit: goal);
        final card = await controller.recordLive(id, {
          'type': 'yellow',
          'team': 'A',
          'player': a[0].participation.id,
          'delta': 1,
        });
        await controller.recordLive(id, {
          'type': 'goal',
          'team': 'B',
          'player': null,
          'assist': null,
          'delta': 1,
        });
        await controller.revertLive(id, card!);
        await controller.recordLive(
          id,
          null,
        ); // Undo the targeted card reversion first.
        await controller.recordLive(id, null); // Then undo B goal.
        await controller.revertLive(
          id,
          card,
        ); // Remove the original card again.
        if (tournament) {
          await controller.recordLive(id, {
            'type': 'win',
            'team': 'C',
            'delta': 1,
          });
          await controller.recordLive(id, {
            'type': 'goal',
            'team': 'C',
            'player': null,
            'assist': null,
            'delta': 1,
          });
        }
        people = await repository.getSessionParticipants(id, teamId: 'g');
        expect(
          people
              .singleWhere((p) => p.participation.id == a[0].participation.id)
              .participation
              .goals,
          0,
        );
        expect(
          people
              .singleWhere((p) => p.participation.id == a[1].participation.id)
              .participation
              .goals,
          1,
        );
        expect(
          people.every(
            (p) =>
                p.participation.assists == 0 &&
                p.participation.yellowCards == 0,
          ),
          isTrue,
        );
        expect(await controller.closeSession(id), isEmpty);
        final persisted = await SqliteSessionsRepository(app)
            .getSession(id, teamId: 'g');
        expect(persisted!.status, SessionStatus.closed);
        expect(
          persisted.result,
          tournament ? MatchResult.teamC : MatchResult.teamA,
        );
        expect(await repository.getActiveSessionId(teamId: 'g'), isNull);
        final finance = FinanceRepository(app, service);
        final draft = await finance.prepare('g', id, persisted.playedAt);
        expect(draft.lines, hasLength(6));
        await finance.savePoint(
          'g',
          id,
          FinancialPoint(
            playedAt: draft.playedAt,
            rate: draft.rate,
            lines: [
              for (final line in draft.lines)
                FinancialLine(
                  memberId: line.memberId,
                  contribution: draft.rate,
                ),
            ],
          ),
        );
        final reloaded = await FinanceRepository(
          app,
          service,
        ).getPoint('g', id);
        expect(await finance.isValidated('g', id), isTrue);
        expect(
          reloaded!.lines.fold<int>(0, (sum, line) => sum + line.contribution),
          600,
        );
        expect(await finance.getPoint('other', id), isNull);
        expect(await repository.getSession(id, teamId: 'other'), isNull);
        expect(
          await db.query('players', where: 'team_id = ?', whereArgs: ['other']),
          untouched,
        );
      },
    );
  }
}
