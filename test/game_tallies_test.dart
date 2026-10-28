import 'package:flutter_test/flutter_test.dart';
import 'package:soft_tennis_scoring/models/game_score.dart';
import 'package:soft_tennis_scoring/services/statistics_calculator.dart';

GameScore _game(
  int gameNumber,
  int team1Score,
  int team2Score, {
  String? serviceTeam = 'team1',
  String? winner,
}) {
  return GameScore(
    matchId: 1,
    gameNumber: gameNumber,
    team1Score: team1Score,
    team2Score: team2Score,
    serviceTeam: serviceTeam,
    winner: winner,
  );
}

/// 7ゲームマッチで3-3まで進んだ6ゲーム（次の7ゲーム目がファイナルになる）
List<GameScore> _threeAllGames() {
  return [
    _game(1, 4, 1, winner: 'team1'),
    _game(2, 1, 4, winner: 'team2'),
    _game(3, 4, 2, winner: 'team1'),
    _game(4, 2, 4, winner: 'team2'),
    _game(5, 4, 0, winner: 'team1'),
    _game(6, 0, 4, winner: 'team2'),
  ];
}

void main() {
  group('GameTallies', () {
    test('完了していないゲームは数えない', () {
      final tallies = GameTallies()
        ..addMatch(
          gameCount: 7,
          gameScores: [
            _game(1, 4, 1, winner: 'team1'),
            _game(2, 2, 3), // 進行中
          ],
          isThisTeam1: true,
        );

      expect(tallies.gameTotal, {1: 1});
      expect(tallies.gameWinRates, {1: 100.0});
      expect(tallies.serviceTotal, 1);
    });

    test('サーブ権が未記録のゲームはサーブにもレシーブにも入らない', () {
      final tallies = GameTallies()
        ..addMatch(
          gameCount: 7,
          gameScores: [
            _game(1, 4, 1, serviceTeam: null, winner: 'team1'),
            _game(2, 4, 2, serviceTeam: 'team2', winner: 'team1'),
          ],
          isThisTeam1: true,
        );

      expect(tallies.serviceTotal, 0);
      expect(tallies.receiveTotal, 1);
      expect(tallies.receiveWins, 1);
      // ゲーム別の集計には未記録のゲームも入る
      expect(tallies.gameTotal, {1: 1, 2: 1});
    });

    test('チーム2側から見ると勝敗が反転する', () {
      final tallies = GameTallies()
        ..addMatch(
          gameCount: 7,
          gameScores: [_game(1, 4, 1, serviceTeam: 'team1', winner: 'team1')],
          isThisTeam1: false,
        );

      expect(tallies.gameWins[1], isNull);
      // 対象はチーム2。サーブ権はチーム1なのでレシーブ側の負け
      expect(tallies.receiveTotal, 1);
      expect(tallies.receiveWins, 0);
      expect(tallies.receiveWinRate, 0.0);
    });

    test('ファイナルゲームはサーブ・レシーブに数えず、ファイナル勝率で数える', () {
      final games = _threeAllGames()
        ..add(_game(7, 7, 4, serviceTeam: 'team1', winner: 'team1'));

      final tallies = GameTallies()
        ..addMatch(gameCount: 7, gameScores: games, isThisTeam1: true);

      expect(tallies.finalGameTotal, 1);
      expect(tallies.finalGameWins, 1);
      expect(tallies.finalGameWinRate, 100.0);
      // 1〜6ゲーム目はすべてチーム1サーブ、7ゲーム目は除外される
      expect(tallies.serviceTotal, 6);
      expect(tallies.receiveTotal, 0);
    });

    test('普通に決着したファイナル（7-5）はデュースに数えない', () {
      final games = _threeAllGames()
        ..add(_game(7, 7, 5, serviceTeam: 'team1', winner: 'team1'));

      final tallies = GameTallies()
        ..addMatch(gameCount: 7, gameScores: games, isThisTeam1: true);

      // デュースは通常ゲームの 4-2 などでは起きない。6ゲームは全部3点未満の負け側
      expect(tallies.deuceTotal, 0);
    });

    test('ファイナルは6-6からデュース。通常ゲームは3-3から', () {
      final games = _threeAllGames()
        ..add(_game(7, 8, 6, serviceTeam: 'team1', winner: 'team1'));

      final tallies = GameTallies()
        ..addMatch(gameCount: 7, gameScores: games, isThisTeam1: true);

      expect(tallies.deuceTotal, 1);
      expect(tallies.deuceWins, 1);

      final normal = GameTallies()
        ..addMatch(
          gameCount: 7,
          gameScores: [_game(1, 5, 3, winner: 'team1')],
          isThisTeam1: true,
        );
      expect(normal.deuceTotal, 1);
      expect(normal.deuceWinRate, 100.0);
    });

    test('複数試合をまたいで足し合わせる', () {
      final tallies = GameTallies()
        ..addMatch(
          gameCount: 7,
          gameScores: [_game(1, 4, 1, serviceTeam: 'team1', winner: 'team1')],
          isThisTeam1: true,
        )
        ..addMatch(
          gameCount: 7,
          gameScores: [_game(1, 1, 4, serviceTeam: 'team1', winner: 'team2')],
          isThisTeam1: true,
        );

      expect(tallies.gameTotal, {1: 2});
      expect(tallies.gameWins, {1: 1});
      expect(tallies.gameWinRates, {1: 50.0});
      expect(tallies.serviceTotal, 2);
      expect(tallies.serviceWins, 1);
      expect(tallies.serviceWinRate, 50.0);
    });
  });
}
