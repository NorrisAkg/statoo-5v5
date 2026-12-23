import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/finance/domain/financial_point.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:statoo/main.dart' as app;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('RF_NATIVE actual creation, composition, goal, closure and finance', (t) async {
    await (await SharedPreferences.getInstance()).clear();
    await deleteDatabase('${await getDatabasesPath()}/statoo.db');
    await app.main();
    Future<void> wait(Finder f) async {
      final deadline = DateTime.now().add(const Duration(seconds:45));
      while (f.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
        await t.pump(const Duration(milliseconds:200));
      }
      if(f.evaluate().isEmpty){debugPrint('RF_MISSING:$f');debugPrint('RF_TEXTS:${find.byType(Text).evaluate().map((e)=>(e.widget as Text).data).toList()}');await binding.convertFlutterSurfaceToImage();await binding.takeScreenshot('native-failure');}
      expect(f, findsWidgets);
    }
    Future<void> tap(Finder f) async {
      await wait(f);await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');await t.pump(const Duration(milliseconds:350));await Scrollable.ensureVisible(t.element(f.first),alignment:.5);await t.pump(const Duration(milliseconds:350));
      await wait(f.first.hitTestable());await t.tap(f.first);await t.pump(const Duration(milliseconds:400));
    }
    Future<void> shot(String name) async {
      await t.pump(const Duration(milliseconds:300));
      await binding.takeScreenshot(name);debugPrint('RF_PHASE:$name');
    }
    await wait(find.text('Passer'));await tap(find.text('Passer'));
    await tap(find.text('Créer un groupe'));
    await wait(find.byType(TextFormField));
    await t.enterText(find.byType(TextFormField).first,'Statoo QA Native V2');
    await tap(find.text("Continuer vers l'effectif"));
    await wait(find.text('Ajout rapide de joueur'));
    await t.pump(const Duration(milliseconds:350));
    for(final (i,name) in ['NoraQA','IdrisQA','SalimQA','MayaQA','LeoQA','Samir du quartier particulier'].indexed) {
      debugPrint('RF_PLAYER:$name');await wait(find.byType(TextFormField));
      await t.enterText(find.byType(TextFormField).first,name);
      await tap(find.text('Ajouter ce joueur'));await wait(find.text('EFFECTIF ACTUEL (${i+1})'));
      await t.pump(const Duration(milliseconds:350));
    }
    await binding.convertFlutterSurfaceToImage();
    await shot('native-01-roster');
    await tap(find.text("Terminer et aller à l'Accueil"));
    await tap(find.text('Lancer une nouvelle séance'));
    await wait(find.text('Continuer'));await shot('native-02-preparation');
    await tap(find.text('Continuer'));
    await tap(find.text('Tout cocher'));
    await tap(find.byKey(const ValueKey('composition-draw')));
    await shot('native-03-composition');
    await tap(find.byKey(const ValueKey('composition-submit')));
    await wait(find.byKey(const ValueKey('terrain-goal-a')));
    await shot('native-04-live');
    await tap(find.byKey(const ValueKey('terrain-goal-a')));
    final scorer=find.byWidgetPredicate((w)=>w.key is ValueKey && (w.key! as ValueKey).value.toString().startsWith('scorer_tile_'));
    await tap(scorer);await shot('native-05-passer');
    final assist=find.byWidgetPredicate((w)=>w.key is ValueKey && (w.key! as ValueKey).value.toString().startsWith('assist_tile_'));
    await tap(assist);
    await wait(find.text('Enregistré sur cet appareil'));
    await tap(find.text('Clôturer la séance'));
    await tap(find.text('Clôturer'));
    await wait(find.text('Coup de sifflet final'));
    await shot('native-06-closed');
    await tap(find.text('Continuer · Point financier'));
    await wait(find.text('Tout payé'));await tap(find.text('Tout payé'));
    await shot('native-07-finance');
    await tap(find.text('Valider le point'));await tap(find.text('Confirmer'));
    await wait(find.text('Point enregistré sur ce téléphone.'));
    final db=await AppDatabase.instance.database;
    final points=await db.query('meta',where:'key LIKE ?',whereArgs:['finance_point_%']);
    expect(points,hasLength(1));
    final point=FinancialPoint.fromJson(Map<String,dynamic>.from(jsonDecode(points.single['value'] as String) as Map));
    expect(point.received,600);
    expect(await db.rawQuery("SELECT SUM(goals) AS goals, SUM(assists) AS assists FROM participations"),[{'goals':1,'assists':1}]);
    await shot('native-08-finance-validated');
    expect(t.takeException(),isNull);
  });
}
