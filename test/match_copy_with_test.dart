import 'package:flutter_test/flutter_test.dart';
import 'package:soft_tennis_scoring/models/match.dart';

/// テスト用の試合を作る（完了済み・チーム1の勝ち）
Match buildMatch() {
  return Match(
    id: 7,
    tournamentName: '練習試合',
    team1Player1: '山崎',
    team1Player2: '佐藤',
    team1Club: 'A高校',
    team2Player1: '田中',
    team2Player2: '鈴木',
    team2Club: 'B高校',
    gameCount: 9,
    firstServe: 'team1',
    createdAt: DateTime(2026, 9, 1, 10),
    completedAt: DateTime(2026, 9, 1, 11),
    winner: 'team1',
  );
}

void main() {
  group('Match.copyWith', () {
    test('渡さなかった項目は元の値がそのまま残る', () {
      final original = buildMatch();
      final copy = original.copyWith(tournamentName: '市民大会');

      expect(copy.tournamentName, '市民大会');
      // 以下はすべて元のまま
      expect(copy.id, 7);
      expect(copy.team1Player1, '山崎');
      expect(copy.team1Player2, '佐藤');
      expect(copy.team1Club, 'A高校');
      expect(copy.team2Player1, '田中');
      expect(copy.team2Player2, '鈴木');
      expect(copy.team2Club, 'B高校');
      expect(copy.gameCount, 9);
      expect(copy.firstServe, 'team1');
      expect(copy.createdAt, DateTime(2026, 9, 1, 10));
      expect(copy.completedAt, DateTime(2026, 9, 1, 11));
      expect(copy.winner, 'team1');
    });

    test('試合を進行中に戻すと完了日時と勝者が消える', () {
      final copy = buildMatch().copyWith(
        clearCompletedAt: true,
        clearWinner: true,
      );

      expect(copy.completedAt, isNull);
      expect(copy.winner, isNull);
      expect(copy.isCompleted, isFalse);
      // 試合そのものの情報は残る
      expect(copy.tournamentName, '練習試合');
      expect(copy.gameCount, 9);
    });

    test('引き分けで終了すると完了日時は入り勝者だけが消える', () {
      final end = DateTime(2026, 9, 2, 12);
      final copy = buildMatch().copyWith(
        completedAt: end,
        clearWinner: true,
      );

      expect(copy.completedAt, end);
      expect(copy.winner, isNull);
      // 画面と統計はどちらも完了日時だけで判定するため、引き分けも完了扱い
      expect(copy.isCompleted, isTrue);
    });

    test('先サーブを未設定に戻せる', () {
      final copy = buildMatch().copyWith(clearFirstServe: true);

      expect(copy.firstServe, isNull);
      expect(copy.gameCount, 9);
    });

    test('空文字での差し替えは無視されない', () {
      final copy = buildMatch().copyWith(team1Club: '');

      expect(copy.team1Club, '');
    });
  });
}
