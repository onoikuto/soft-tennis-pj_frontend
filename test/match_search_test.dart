import 'package:flutter_test/flutter_test.dart';
import 'package:soft_tennis_scoring/models/match.dart';

Match _match({
  String tournamentName = '県民大会',
  String team1Club = '新潟クラブ',
}) =>
    Match(
      tournamentName: tournamentName,
      team1Player1: '田中',
      team1Player2: '佐藤',
      team1Club: team1Club,
      team2Player1: 'Suzuki',
      team2Player2: '高橋',
      team2Club: '',
      createdAt: DateTime(2026, 11, 11),
    );

void main() {
  group('Match.matchesQuery', () {
    test('空や空白だけの検索語はすべてに当てはまる', () {
      expect(_match().matchesQuery(''), isTrue);
      expect(_match().matchesQuery('  '), isTrue);
    });

    test('大会名・選手名・所属のどれかに含まれれば当てはまる', () {
      expect(_match().matchesQuery('県民'), isTrue);
      expect(_match().matchesQuery('高橋'), isTrue);
      expect(_match().matchesQuery('新潟'), isTrue);
    });

    test('表示名の「田中・佐藤」の形でも当てはまる', () {
      expect(_match().matchesQuery('田中・佐藤'), isTrue);
    });

    test('大文字小文字と前後の空白を問わない', () {
      expect(_match().matchesQuery(' suzuki '), isTrue);
    });

    test('どこにも含まれなければ当てはまらない', () {
      expect(_match().matchesQuery('山田'), isFalse);
    });
  });
}
