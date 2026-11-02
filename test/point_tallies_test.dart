import 'package:flutter_test/flutter_test.dart';
import 'package:soft_tennis_scoring/models/point_detail.dart';
import 'package:soft_tennis_scoring/services/statistics_calculator.dart';

PointDetail _point({
  required String serverTeam,
  String? serverPlayer,
  bool firstServeIn = true,
  required String pointWinner,
  String pointType = PointType.winner,
  String? actionPlayer,
}) {
  return PointDetail(
    matchId: 1,
    gameNumber: 1,
    pointNumber: 1,
    serverTeam: serverTeam,
    serverPlayer: serverPlayer,
    firstServeIn: firstServeIn,
    pointWinner: pointWinner,
    pointType: pointType,
    actionPlayer: actionPlayer,
    createdAt: DateTime(2026, 10, 25),
  );
}

void main() {
  group('PointTallies ペア・学校単位', () {
    test('自チームのサーブだけを1stサーブの母数に数える', () {
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team1',
          points: [
            _point(serverTeam: 'team1', firstServeIn: true, pointWinner: 'team1'),
            _point(serverTeam: 'team1', firstServeIn: false, pointWinner: 'team2'),
            _point(serverTeam: 'team2', firstServeIn: true, pointWinner: 'team2'),
          ],
        );

      expect(tallies.firstServeTotal, 2);
      expect(tallies.firstServeIn, 1);
      expect(tallies.firstServeInRate, 50.0);
    });

    test('1stサーブが入ったポイントだけが得点率の母数になる', () {
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team1',
          points: [
            _point(serverTeam: 'team1', firstServeIn: true, pointWinner: 'team1'),
            _point(serverTeam: 'team1', firstServeIn: true, pointWinner: 'team2'),
            // 1stが入らなかったポイントは得点率に入らない（勝っていても）
            _point(serverTeam: 'team1', firstServeIn: false, pointWinner: 'team1'),
          ],
        );

      expect(tallies.firstServePointTotal, 2);
      expect(tallies.firstServePointWins, 1);
      expect(tallies.firstServePointRate, 50.0);
    });

    test('ウィナーは自チームが取ったもの、ミスは相手が取ったものを数える', () {
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team2',
          points: [
            _point(
                serverTeam: 'team1',
                pointWinner: 'team2',
                pointType: PointType.winner,
                actionPlayer: '佐藤'),
            _point(
                serverTeam: 'team1',
                pointWinner: 'team1',
                pointType: PointType.winner,
                actionPlayer: '山崎'),
            _point(
                serverTeam: 'team1',
                pointWinner: 'team1',
                pointType: PointType.opponentError,
                actionPlayer: '佐藤'),
            _point(
                serverTeam: 'team1',
                pointWinner: 'team2',
                pointType: PointType.opponentError,
                actionPlayer: '山崎'),
          ],
        );

      expect(tallies.winnerCount, 1);
      expect(tallies.myErrorCount, 1);
    });

    test('簡易入力のポイント（選手未記録）はミスにもウィナーにも数えない', () {
      // 詳細入力モードOFFの点は opponent_error・actionPlayer=null で保存される
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team1',
          points: [
            _point(
                serverTeam: 'team1',
                firstServeIn: true,
                pointWinner: 'team2',
                pointType: PointType.opponentError),
            _point(
                serverTeam: 'team1',
                firstServeIn: false,
                pointWinner: 'team1',
                pointType: PointType.opponentError),
          ],
        );

      expect(tallies.myErrorCount, 0);
      expect(tallies.winnerCount, 0);
      // 1stサーブはメイン画面で選んだ値なので、簡易入力でも数える
      expect(tallies.firstServeTotal, 2);
      expect(tallies.firstServeIn, 1);
    });

    test('複数試合が足し合わされる', () {
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team1',
          points: [
            _point(serverTeam: 'team1', firstServeIn: true, pointWinner: 'team1'),
          ],
        )
        ..addMatch(
          myTeam: 'team2',
          points: [
            _point(serverTeam: 'team2', firstServeIn: false, pointWinner: 'team1'),
          ],
        );

      expect(tallies.firstServeTotal, 2);
      expect(tallies.firstServeIn, 1);
    });

    test('本数が0のときの率は0で、0除算にならない', () {
      final tallies = PointTallies();

      expect(tallies.firstServeInRate, 0.0);
      expect(tallies.firstServePointRate, 0.0);
    });
  });

  group('PointTallies 個人単位', () {
    test('本人が打ったサーブだけを数える', () {
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team1',
          targetPlayerName: '山崎',
          points: [
            _point(
                serverTeam: 'team1', serverPlayer: '山崎', pointWinner: 'team1'),
            // 同じチームの相方のサーブは本人の本数に入らない
            _point(
                serverTeam: 'team1', serverPlayer: '田中', pointWinner: 'team1'),
          ],
        );

      expect(tallies.firstServeTotal, 1);
    });

    test('相手ペアに同姓の選手がいても、その選手のサーブを数えない', () {
      // 「山崎(A高校)」の統計を見ているが、相手ペアにも「山崎」がいる試合。
      // ポイント詳細は選手名しか持たないため、どちら側かで区別する必要がある。
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team1',
          targetPlayerName: '山崎',
          points: [
            _point(
                serverTeam: 'team1',
                serverPlayer: '山崎',
                firstServeIn: true,
                pointWinner: 'team1'),
            _point(
                serverTeam: 'team2',
                serverPlayer: '山崎',
                firstServeIn: false,
                pointWinner: 'team2'),
          ],
        );

      expect(tallies.firstServeTotal, 1);
      expect(tallies.firstServeIn, 1);
      expect(tallies.firstServeInRate, 100.0);
    });

    test('相手ペアの同姓の選手が決めたウィナーを自分に数えない', () {
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team1',
          targetPlayerName: '山崎',
          points: [
            _point(
                serverTeam: 'team2',
                pointWinner: 'team1',
                pointType: PointType.winner,
                actionPlayer: '山崎'),
            // 相手側の山崎が決めたポイント
            _point(
                serverTeam: 'team1',
                pointWinner: 'team2',
                pointType: PointType.winner,
                actionPlayer: '山崎'),
          ],
        );

      expect(tallies.winnerCount, 1);
    });

    test('相手ペアの同姓の選手のミスを自分のミスに数えない', () {
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team1',
          targetPlayerName: '山崎',
          points: [
            // 本人のミス（相手がポイントを取っている）
            _point(
                serverTeam: 'team1',
                pointWinner: 'team2',
                pointType: PointType.opponentError,
                actionPlayer: '山崎'),
            // 相手側の山崎のミス（自チームがポイントを取っている）
            _point(
                serverTeam: 'team2',
                pointWinner: 'team1',
                pointType: PointType.opponentError,
                actionPlayer: '山崎'),
          ],
        );

      expect(tallies.myErrorCount, 1);
    });

    test('サーブを打った選手が未記録のポイントは本人の本数に入らない', () {
      final tallies = PointTallies()
        ..addMatch(
          myTeam: 'team1',
          targetPlayerName: '山崎',
          points: [
            _point(serverTeam: 'team1', serverPlayer: null, pointWinner: 'team1'),
          ],
        );

      expect(tallies.firstServeTotal, 0);
    });
  });
}
