import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/finance/application/finance_providers.dart';
import 'package:statoo/features/finance/domain/financial_defaults.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/domain/mvp_weights.dart';
import 'package:statoo/features/settings/application/settings_provider.dart';
import 'package:statoo/features/settings/presentation/settings_screen.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';

class _FakeActiveTeamId extends ActiveTeamIdNotifier {
  _FakeActiveTeamId(this._id);
  final String _id;
  @override
  String? build() => _id;
}

class _Weights extends MvpWeightsController {
  @override Future<MvpWeights> build() async => MvpWeights.defaults;
}
class _NoTeam extends TeamInfoNotifier {
  @override Future<TeamInfo?> build() async => null;
}
Future<void> reveal(WidgetTester tester, String label) async {
  final target = find.text(label);
  for (var i=0;i<60 && target.hitTestable().evaluate().isEmpty;i++) {
    await tester.drag(find.byType(ListView).first,const Offset(0,-180));
    await tester.pump(const Duration(milliseconds:100));
  }
  expect(target.hitTestable(),findsOneWidget);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('SettingsScreen affiche Activer le groupe partagé quand non publié', (tester) async {
    final service = SharedService(AppDatabase.instance);
    addTearDown(service.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeTeamIdProvider.overrideWith(() => _FakeActiveTeamId('local-team-1')),
          sharedServiceProvider.overrideWithValue(service),
          mvpWeightsProvider.overrideWith(_Weights.new),
          activeTeamProvider.overrideWith(_NoTeam.new),
          allTeamsProvider.overrideWith((ref) async=>[]),
          minPlayersPerSessionProvider.overrideWith(()=>MinPlayersNotifier(initialValue:6)),
          tournamentDrawPointsProvider.overrideWith(()=>TournamentDrawPointsNotifier(initialValue:1)),
          financialDefaultsProvider.overrideWith((ref)async=>const FinancialDefaults(contribution:500,latePenalty:200)),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await reveal(tester,'Activer le groupe partagé');
    expect(find.text('Activer le groupe partagé'), findsOneWidget);
  });

  testWidgets('SettingsScreen affiche Gérer le groupe partagé quand déjà publié', (tester) async {
    final service = SharedService(AppDatabase.instance)
      ..identity = {
        'group_id': '#13120987',
        'account': {'id': 'a1', 'username': 'admin', 'shared': false, 'roles': ['ADMIN']},
      }
      ..token = 'tok';
    addTearDown(service.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeTeamIdProvider.overrideWith(() => _FakeActiveTeamId('#13120987')),
          sharedServiceProvider.overrideWithValue(service),
          mvpWeightsProvider.overrideWith(_Weights.new),
          activeTeamProvider.overrideWith(_NoTeam.new),
          allTeamsProvider.overrideWith((ref) async=>[]),
          minPlayersPerSessionProvider.overrideWith(()=>MinPlayersNotifier(initialValue:6)),
          tournamentDrawPointsProvider.overrideWith(()=>TournamentDrawPointsNotifier(initialValue:1)),
          financialDefaultsProvider.overrideWith((ref)async=>const FinancialDefaults(contribution:500,latePenalty:200)),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await reveal(tester,'Gérer le groupe partagé');
    expect(find.text('Gérer le groupe partagé'), findsOneWidget);
  });
}
