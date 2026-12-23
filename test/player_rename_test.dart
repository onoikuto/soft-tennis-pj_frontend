import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:soft_tennis_scoring/database/dao/match_dao.dart';
import 'package:soft_tennis_scoring/database/dao/point_detail_dao.dart';
import 'package:soft_tennis_scoring/database/database_schema.dart';
import 'package:soft_tennis_scoring/models/match.dart';
import 'package:soft_tennis_scoring/models/point_detail.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late MatchDao matchDao;
  late PointDetailDao pointDao;
  late Match match;

  PointDetail point(int n, String server, String action) => PointDetail(
        matchId: match.id!,
        gameNumber: 1,
        pointNumber: n,
        serverTeam: 'team1',
        serverPlayer: server,
        firstServeIn: true,
        pointWinner: 'team1',
        pointType: 'winner',
        actionPlayer: action,
        createdAt: DateTime(2026, 12, 23),
      );

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1, onCreate: DatabaseSchema.createDB),
    );
    matchDao = MatchDao(() async => db);
    pointDao = PointDetailDao(() async => db);
    final draft = Match(
      tournamentName: '県民大会',
      team1Player1: '佐藤',
      team1Player2: '鈴木',
      team1Club: '',
      team2Player1: '田中',
      team2Player2: '高橋',
      team2Club: '',
      createdAt: DateTime(2026, 12, 23),
    );
    match = draft.copyWith(id: await matchDao.insertMatch(draft));
    await pointDao.insertPointDetail(point(1, '佐藤', '鈴木'));
    await pointDao.insertPointDetail(point(2, '鈴木', '田中'));
  });

  tearDown(() => db.close());

  test('同じペアの2人を入れ替えても、点ごとの名前が片方に潰れない', () async {
    await matchDao.updateMatchWithPlayerRenames(
      match.copyWith(team1Player1: '鈴木', team1Player2: '佐藤'),
      {'佐藤': '鈴木', '鈴木': '佐藤'},
    );

    final points = await pointDao.getPointDetailsByMatchId(match.id!);
    expect(points.map((p) => p.serverPlayer), ['鈴木', '佐藤']);
    expect(points.map((p) => p.actionPlayer), ['佐藤', '田中']);
    final saved = await matchDao.getMatch(match.id!);
    expect(saved!.team1Player1, '鈴木');
    expect(saved.team1Player2, '佐藤');
  });

  test('試合の保存に失敗したら、点ごとの名前の書き換えも取り消される', () async {
    // team1_player1 は NOT NULL。toMap に null を混ぜて試合の更新だけ失敗させる
    final broken = _NullNameMatch(match.copyWith(team1Player1: '山本'));

    await expectLater(
      matchDao.updateMatchWithPlayerRenames(broken, {'佐藤': '山本'}),
      throwsA(anything),
    );

    final points = await pointDao.getPointDetailsByMatchId(match.id!);
    expect(points.first.serverPlayer, '佐藤');
    expect((await matchDao.getMatch(match.id!))!.team1Player1, '佐藤');
  });
}

/// 保存すると NOT NULL 違反になる試合（失敗時の取り消しを確かめる用）
class _NullNameMatch extends Match {
  _NullNameMatch(Match m)
      : super(
          id: m.id,
          tournamentName: m.tournamentName,
          team1Player1: m.team1Player1,
          team1Player2: m.team1Player2,
          team1Club: m.team1Club,
          team2Player1: m.team2Player1,
          team2Player2: m.team2Player2,
          team2Club: m.team2Club,
          createdAt: m.createdAt,
        );

  @override
  Map<String, dynamic> toMap() => {...super.toMap(), 'team1_player1': null};
}
