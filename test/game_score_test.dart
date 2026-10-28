import 'package:flutter_test/flutter_test.dart';
import 'package:soft_tennis_scoring/models/game_score.dart';

GameScore _score(int team1Score, int team2Score) {
  return GameScore(
    matchId: 1,
    gameNumber: 1,
    team1Score: team1Score,
    team2Score: team2Score,
    serviceTeam: 'team1',
  );
}

void main() {
  group('determineWinner', () {
    test('通常のゲームは4ポイント先取・2ポイント差', () {
      expect(_score(4, 2).determineWinner(), 'team1');
      expect(_score(2, 4).determineWinner(), 'team2');
      expect(_score(4, 3).determineWinner(), isNull);
      expect(_score(3, 3).determineWinner(), isNull);
      expect(_score(5, 3).determineWinner(), 'team1');
    });

    test('ファイナルゲームは7ポイント先取。4-2ではまだ決着しない', () {
      expect(_score(4, 2).determineWinner(isFinalGame: true), isNull);
      expect(_score(7, 5).determineWinner(isFinalGame: true), 'team1');
      expect(_score(7, 6).determineWinner(isFinalGame: true), isNull);
      expect(_score(6, 8).determineWinner(isFinalGame: true), 'team2');
    });
  });

  group('scoreDisplay', () {
    test('通常のゲームは3-3からデュース表示', () {
      expect(_score(3, 3).scoreDisplay(), 'デュース (3-3)');
      expect(_score(4, 3).scoreDisplay(), '4-3');
      expect(_score(2, 2).scoreDisplay(), '2-2');
    });

    test('ファイナルゲームは6-6からデュース表示。3-3はデュースではない', () {
      expect(_score(3, 3).scoreDisplay(isFinalGame: true), '3-3');
      expect(_score(6, 6).scoreDisplay(isFinalGame: true), 'デュース (6-6)');
      expect(_score(7, 7).scoreDisplay(isFinalGame: true), 'デュース (7-7)');
    });
  });
}
