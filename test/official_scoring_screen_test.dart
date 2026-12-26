import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:soft_tennis_scoring/database/database_helper.dart';
import 'package:soft_tennis_scoring/models/game_score.dart';
import 'package:soft_tennis_scoring/models/match.dart';
import 'package:soft_tennis_scoring/screens/official_scoring_screen.dart';
import 'package:soft_tennis_scoring/widgets/scoring/scoring_sheet_table.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 採点画面を本物の保存先（一時フォルダ）につないで確かめる
void main() {
  sqfliteFfiInit();

  Future<int> seed() async {
    final db = DatabaseHelper.instance;
    final id = await db.insertMatch(Match(
      tournamentName: '試験',
      team1Player1: 'あ',
      team1Player2: 'い',
      team1Club: 'A中',
      team2Player1: 'う',
      team2Player2: 'え',
      team2Club: 'B中',
      gameCount: 7,
      firstServe: 'team1',
      createdAt: DateTime(2026, 12, 27),
    ));
    for (final g in [
      (1, 4, 2, 'team1', 'team1'),
      (2, 2, 4, 'team2', 'team2'),
    ]) {
      await db.insertGameScore(GameScore(
        matchId: id,
        gameNumber: g.$1,
        team1Score: g.$2,
        team2Score: g.$3,
        serviceTeam: g.$4,
        winner: g.$5,
      ));
    }
    return id;
  }

  testWidgets('ゲームの合間に開き直すと次のゲームを指し、得点しても読み込み画面に変わらない',
      (tester) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    // 別スレッドの保存先を使う。同じスレッドだと読み込みが一瞬で終わり、
    // 途中に出る読み込み画面を見逃す
    databaseFactory = databaseFactoryFfi;
    final dir = Directory.systemTemp.createTempSync('valve_test');
    addTearDown(() async {
      await tester.runAsync(() async {
        await (await DatabaseHelper.instance.database).close();
        dir.deleteSync(recursive: true);
      });
    });
    await tester.runAsync(() => databaseFactory.setDatabasesPath(dir.path));

    late int id;
    await tester.runAsync(() async => id = await seed());
    await tester.pumpWidget(MaterialApp(home: OfficialScoringScreen(matchId: id)));

    Future<void> settle(bool Function() done, {void Function()? each}) async {
      for (var i = 0; i < 5000 && !done(); i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(microseconds: 200)));
        await tester.pump();
        each?.call();
      }
      expect(done(), isTrue);
    }

    final table = find.byType(ScoringSheetTable);
    ScoringSheetTable sheet() => tester.widget<ScoringSheetTable>(table);

    await settle(() => table.evaluate().isNotEmpty);
    expect(sheet().currentGame, 3);

    await tester.tap(find.text('あ・い'));
    await settle(
      () => table.evaluate().isNotEmpty && sheet().gameScores.length == 3,
      each: () => expect(find.byType(CircularProgressIndicator), findsNothing),
    );
    expect(sheet().currentGame, 3);
    expect(sheet().gameScores.last.team1Score, 1);
  });
}
