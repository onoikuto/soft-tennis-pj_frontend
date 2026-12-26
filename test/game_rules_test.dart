import 'package:flutter_test/flutter_test.dart';
import 'package:soft_tennis_scoring/models/game_score.dart';
import 'package:soft_tennis_scoring/utils/game_rules.dart';

GameScore _completedGame(int gameNumber, String winner) {
  return GameScore(
    matchId: 1,
    gameNumber: gameNumber,
    team1Score: winner == 'team1' ? 4 : 1,
    team2Score: winner == 'team2' ? 4 : 1,
    serviceTeam: 'team1',
    winner: winner,
  );
}

void main() {
  group('requiredGamesToWin', () {
    test('5/7/9ゲームマッチの必要ゲーム数', () {
      expect(GameRules.requiredGamesToWin(5), 3);
      expect(GameRules.requiredGamesToWin(7), 4);
      expect(GameRules.requiredGamesToWin(9), 5);
      // 不明な値はデフォルト4
      expect(GameRules.requiredGamesToWin(3), 4);
    });
  });

  group('isFinalGame', () {
    test('7ゲームマッチで3-3の場合、7ゲーム目がファイナルゲーム', () {
      final scores = [
        _completedGame(1, 'team1'),
        _completedGame(2, 'team2'),
        _completedGame(3, 'team1'),
        _completedGame(4, 'team2'),
        _completedGame(5, 'team1'),
        _completedGame(6, 'team2'),
      ];
      expect(
        GameRules.isFinalGame(gameCount: 7, gameScores: scores, gameNumber: 7),
        isTrue,
      );
    });

    test('7ゲームマッチで4-2の場合、7ゲーム目はファイナルゲームではない', () {
      final scores = [
        _completedGame(1, 'team1'),
        _completedGame(2, 'team1'),
        _completedGame(3, 'team2'),
        _completedGame(4, 'team1'),
        _completedGame(5, 'team2'),
        _completedGame(6, 'team1'),
      ];
      expect(
        GameRules.isFinalGame(gameCount: 7, gameScores: scores, gameNumber: 7),
        isFalse,
      );
    });

    test('5ゲームマッチで2-2の場合、5ゲーム目がファイナルゲーム', () {
      final scores = [
        _completedGame(1, 'team1'),
        _completedGame(2, 'team2'),
        _completedGame(3, 'team1'),
        _completedGame(4, 'team2'),
      ];
      expect(
        GameRules.isFinalGame(gameCount: 5, gameScores: scores, gameNumber: 5),
        isTrue,
      );
    });

    test('序盤のゲームはファイナルゲームではない', () {
      final scores = [
        _completedGame(1, 'team1'),
        _completedGame(2, 'team2'),
      ];
      expect(
        GameRules.isFinalGame(gameCount: 7, gameScores: scores, gameNumber: 3),
        isFalse,
      );
    });
  });

  group('requiredPointsToWinGame', () {
    test('通常は4ポイント、ファイナルは7ポイント', () {
      expect(GameRules.requiredPointsToWinGame(isFinalGame: false), 4);
      expect(GameRules.requiredPointsToWinGame(isFinalGame: true), 7);
    });
  });

  group('determineGameWinner', () {
    test('通常のゲームは4ポイント先取・2点差で決着', () {
      expect(
        GameRules.determineGameWinner(
            team1Score: 4, team2Score: 1, isFinalGame: false),
        'team1',
      );
      expect(
        GameRules.determineGameWinner(
            team1Score: 1, team2Score: 4, isFinalGame: false),
        'team2',
      );
      // 4-3 はアドバンテージなので未決着
      expect(
        GameRules.determineGameWinner(
            team1Score: 4, team2Score: 3, isFinalGame: false),
        isNull,
      );
    });

    test('ファイナルゲームは4-2では決着しない', () {
      expect(
        GameRules.determineGameWinner(
            team1Score: 4, team2Score: 2, isFinalGame: true),
        isNull,
      );
      expect(
        GameRules.determineGameWinner(
            team1Score: 7, team2Score: 5, isFinalGame: true),
        'team1',
      );
      // 7-6 は2点差がないので未決着
      expect(
        GameRules.determineGameWinner(
            team1Score: 7, team2Score: 6, isFinalGame: true),
        isNull,
      );
    });

    test('0-0は未決着', () {
      expect(
        GameRules.determineGameWinner(
            team1Score: 0, team2Score: 0, isFinalGame: false),
        isNull,
      );
    });
  });

  group('lastGameWithPoints', () {
    GameScore game(int gameNumber, int team1Score, int team2Score) => GameScore(
          matchId: 1,
          gameNumber: gameNumber,
          team1Score: team1Score,
          team2Score: team2Score,
          serviceTeam: 'team1',
        );

    test('ゲームが無ければ戻せる先は無い', () {
      expect(GameRules.lastGameWithPoints([]), isNull);
    });

    test('試合の最初の 0-0 だけなら戻せる先は無い', () {
      expect(GameRules.lastGameWithPoints([game(1, 0, 0)]), isNull);
    });

    test('点の入っている最後のゲームを返す', () {
      final result = GameRules.lastGameWithPoints([
        _completedGame(1, 'team1'),
        game(2, 1, 0),
      ]);
      expect(result?.gameNumber, 2);
    });

    test('1.0.5 までに残った 0-0 の行を飛ばして前のゲームへ戻る', () {
      final result = GameRules.lastGameWithPoints([
        _completedGame(1, 'team1'),
        game(2, 0, 0),
      ]);
      expect(result?.gameNumber, 1);
    });
  });

  group('isDeuceGame', () {
    test('通常のゲームは3-3からデュース', () {
      expect(
        GameRules.isDeuceGame(team1Score: 5, team2Score: 3, isFinalGame: false),
        isTrue,
      );
      expect(
        GameRules.isDeuceGame(team1Score: 4, team2Score: 2, isFinalGame: false),
        isFalse,
      );
    });

    test('ファイナルゲームは6-6からデュース', () {
      expect(
        GameRules.isDeuceGame(team1Score: 8, team2Score: 6, isFinalGame: true),
        isTrue,
      );
    });

    test('7-3や7-5で決着したファイナルはデュースではない', () {
      expect(
        GameRules.isDeuceGame(team1Score: 7, team2Score: 3, isFinalGame: true),
        isFalse,
      );
      expect(
        GameRules.isDeuceGame(team1Score: 7, team2Score: 5, isFinalGame: true),
        isFalse,
      );
    });
  });

  group('いま記録するゲームの番号', () {
    GameScore game(int n, String? winner) => GameScore(
          matchId: 1,
          gameNumber: n,
          team1Score: winner == 'team1' ? 4 : 1,
          team2Score: winner == 'team2' ? 4 : 1,
          winner: winner,
        );
    int current(List<GameScore> s, {bool done = false}) =>
        GameRules.currentGameNumber(s, isMatchCompleted: done);

    test('点が無ければ1、途中ならそのゲーム、合間なら次のゲーム', () {
      expect(current([]), 1);
      expect(current([game(1, 'team1'), game(2, null)]), 2);
      expect(current([game(1, 'team1'), game(2, 'team2')]), 3);
    });

    test('試合が終わっていれば最後のゲームから進めない', () {
      final all = [for (var n = 1; n <= 4; n++) game(n, 'team1')];
      expect(current(all, done: true), 4);
    });
  });

  test('ゲーム数の説明は選んだゲーム数に合う', () {
    expect(GameRules.gameCountDescription(5), '5ゲームマッチ、ファイナル 2-2 タイブレーク');
    expect(GameRules.gameCountDescription(7), '7ゲームマッチ、ファイナル 3-3 タイブレーク');
    expect(GameRules.gameCountDescription(9), '9ゲームマッチ、ファイナル 4-4 タイブレーク');
  });
}
