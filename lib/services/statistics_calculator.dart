import 'package:soft_tennis_scoring/database/database_helper.dart';
import 'package:soft_tennis_scoring/models/game_score.dart';
import 'package:soft_tennis_scoring/models/match.dart';
import 'package:soft_tennis_scoring/models/point_detail.dart';
import 'package:soft_tennis_scoring/services/advanced_stats.dart';
import 'package:soft_tennis_scoring/services/insight_engine.dart';
import 'package:soft_tennis_scoring/utils/game_rules.dart';

/// 統計の集計対象（ペア／学校・クラブ／個人）
///
/// 統計画面のセグメント（[view]）と選択中の項目（[name]）の組で決まります。
/// 「山崎 (A高校)」のような表示名の読み取りと、「その試合でどちら側にいたか」の
/// 判定はこのクラスに集約してあります。
class StatsSubject {
  /// 0=ペア単位 / 1=学校・クラブ単位 / 2=個人単位
  final int view;

  /// 統計画面で選択されている項目の表示名
  final String name;

  /// 個人単位のときの選手名（それ以外はnull）
  final String? playerName;

  /// 個人単位のときの所属（所属なしのときはnull）
  final String? playerClub;

  /// ペア単位のときの、所属を除いたペア名（それ以外は表示名そのまま）
  final String pairName;

  /// ペア単位のときの所属（所属なしのときはnull）
  final String? pairClub;

  StatsSubject._(
    this.view,
    this.name,
    this.playerName,
    this.playerClub, {
    String? pairName,
    this.pairClub,
  }) : pairName = pairName ?? name;

  /// 表示名から集計対象を組み立てる
  factory StatsSubject(int view, String name) {
    if (view == 1) return StatsSubject._(view, name, null, null);

    // ペア単位は「山崎・佐藤 (A高校)」または「山崎・佐藤」、
    // 個人単位は「山崎 (A高校)」「山崎 (所属なし)」または旧形式の「山崎」
    final (label, club) = _splitLabel(name);
    if (view == 0) {
      return StatsSubject._(view, name, null, null,
          pairName: label, pairClub: club);
    }
    return StatsSubject._(view, name, label, club == '所属なし' ? null : club);
  }

  /// 「名前 (所属)」を名前と所属に分ける。所属が無ければ所属はnull。
  ///
  /// 所属名そのものに括弧が入ることがある（例:「B中 (女子)」「C高(男子)」）ので、
  /// 末尾の「)」と対になる「(」を後ろから括弧を数えて探し、その外側だけを外す。
  /// 以前は最初の「 (」で分けて「)」を全部消していたため所属名が崩れ、
  /// その所属の試合が1件も一致せず統計が空になっていた。
  static (String, String?) _splitLabel(String name) {
    if (!name.endsWith(')')) return (name, null);
    var depth = 0;
    for (var j = name.length - 1; j > 0; j--) {
      if (name[j] == ')') depth++;
      if (name[j] == '(') depth--;
      if (depth == 0) {
        if (name[j - 1] != ' ') break;
        return (
          name.substring(0, j - 1),
          name.substring(j + 1, name.length - 1),
        );
      }
    }
    // 括弧が対にならない所属名（「C高(男子」など）は最後の「 (」で分ける
    final i = name.lastIndexOf(' (');
    if (i < 0) return (name, null);
    return (name.substring(0, i), name.substring(i + 2, name.length - 1));
  }

  /// この試合が集計対象のものか
  bool covers(Match match) {
    switch (view) {
      case 0:
        return _pairIsTeam1(match) || _pairIsTeam2(match);
      case 1:
        return match.team1Club == name || match.team2Club == name;
      default:
        return _playerInTeam1(match) || _playerInTeam2(match);
    }
  }

  /// この試合で対象がチーム1側だったか
  ///
  /// 対象が見つからない場合はチーム1として扱います（元の実装と同じ挙動）。
  bool isTeam1(Match match) {
    switch (view) {
      case 0:
        return _pairIsTeam1(match);
      case 1:
        return match.team1Club == name;
      default:
        return _playerInTeam1(match);
    }
  }

  /// 対戦相手の表示名
  String opponentLabel(Match match) {
    final asTeam1 = isTeam1(match);
    final opponentPair = asTeam1
        ? '${match.team2Player1}・${match.team2Player2}'
        : '${match.team1Player1}・${match.team1Player2}';
    final opponentClub = asTeam1 ? match.team2Club : match.team1Club;

    // 学校・クラブ単位のときは相手も所属で集計する
    if (view == 1) {
      return opponentClub.isNotEmpty ? opponentClub : opponentPair;
    }
    return opponentClub.isNotEmpty
        ? '$opponentPair ($opponentClub)'
        : opponentPair;
  }

  /// ペア名と所属の両方が一致するか
  ///
  /// 個人単位と同じく所属まで見る。名前だけで見ると、別の学校に同じ名前の
  /// ペアがいるとき、一覧では別々に並ぶのに統計は両方の試合が混ざる。
  bool _matchesPair(String p1, String p2, String club) =>
      '$p1・$p2' == pairName &&
      (pairClub != null ? club == pairClub : club.isEmpty);

  bool _pairIsTeam1(Match match) =>
      _matchesPair(match.team1Player1, match.team1Player2, match.team1Club);

  bool _pairIsTeam2(Match match) =>
      _matchesPair(match.team2Player1, match.team2Player2, match.team2Club);

  bool _playerInTeam1(Match match) =>
      _matchesPlayer(match.team1Player1, match.team1Club) ||
      _matchesPlayer(match.team1Player2, match.team1Club);

  bool _playerInTeam2(Match match) =>
      _matchesPlayer(match.team2Player1, match.team2Club) ||
      _matchesPlayer(match.team2Player2, match.team2Club);

  /// 選手名と所属の両方が一致するか
  ///
  /// 同姓の選手を取り違えないよう、所属まで含めて判定します。
  bool _matchesPlayer(String name, String club) {
    if (name != playerName) return false;
    return playerClub != null ? club == playerClub : club.isEmpty;
  }
}

/// 統計画面に表示する集計結果
class StatisticsResult {
  final int totalMatches;
  final double winRate;
  final Map<int, double> gameWinRates;

  final double deuceWinRate;
  final int deuceWins;
  final int deuceLosses;

  final double serviceWinRate;
  final double receiveWinRate;

  final double finalGameWinRate;
  final int finalGameWins;
  final int finalGameTotal;

  final List<bool> recentResults;
  final List<MonthlyWinRate> monthlyWinRates;
  final List<OpponentRecord> opponentRecords;

  /// ポイント詳細（分析+）が記録されているか
  final bool hasPointDetails;
  final double firstServeInRate;
  final double firstServePointRate;
  final int winnerCount;
  final int myErrorCount;
  final AdvancedPointStats advancedPointStats;

  /// 分析コメント生成の入力
  final InsightInput insightInput;

  const StatisticsResult({
    required this.totalMatches,
    required this.winRate,
    required this.gameWinRates,
    required this.deuceWinRate,
    required this.deuceWins,
    required this.deuceLosses,
    required this.serviceWinRate,
    required this.receiveWinRate,
    required this.finalGameWinRate,
    required this.finalGameWins,
    required this.finalGameTotal,
    required this.recentResults,
    required this.monthlyWinRates,
    required this.opponentRecords,
    required this.hasPointDetails,
    required this.firstServeInRate,
    required this.firstServePointRate,
    required this.winnerCount,
    required this.myErrorCount,
    required this.advancedPointStats,
    required this.insightInput,
  });
}

/// ゲーム単位の集計（ゲーム別勝率・デュース・サーブ／レシーブ・ファイナル）
///
/// データベースから切り離してあるのは、サーブ権未記録・ファイナルゲーム・
/// デュースの判定をテストで固定できるようにするためです。試合ごとに
/// [addMatch] を呼ぶと、その試合のゲームが集計に足されます。
class GameTallies {
  /// ゲーム番号ごとの勝ち数／本数
  final Map<int, int> gameWins = {};
  final Map<int, int> gameTotal = {};

  int deuceWins = 0;
  int deuceTotal = 0;
  int serviceWins = 0;
  int serviceTotal = 0;
  int receiveWins = 0;
  int receiveTotal = 0;
  int finalGameWins = 0;
  int finalGameTotal = 0;

  /// 1試合分のゲームを集計に足す
  ///
  /// [gameCount] はその試合のゲーム数設定（5/7/9）、[isThisTeam1] は
  /// 集計対象がその試合でチーム1側だったか。
  void addMatch({
    required int gameCount,
    required List<GameScore> gameScores,
    required bool isThisTeam1,
  }) {
    final completedGameScores =
        gameScores.where((g) => g.winner != null).toList();

    for (final gameScore in completedGameScores) {
      final gameNum = gameScore.gameNumber;
      final isWin = (isThisTeam1 && gameScore.winner == 'team1') ||
          (!isThisTeam1 && gameScore.winner == 'team2');

      gameTotal[gameNum] = (gameTotal[gameNum] ?? 0) + 1;
      if (isWin) gameWins[gameNum] = (gameWins[gameNum] ?? 0) + 1;

      // ファイナルゲーム判定は共通ルールに寄せる（記録画面・分析+も同じ関数を
      // 使っている）。ここで同じ式を手書きすると、ゲーム数の設定が増えたときに
      // 画面と統計で判定が食い違う。
      // デュース判定がファイナルかどうかに依存するため、先に求めておく。
      final isFinalGame = GameRules.isFinalGame(
        gameCount: gameCount,
        gameScores: completedGameScores,
        gameNumber: gameNum,
      );

      // デュース判定も共通ルールに寄せる。通常のゲームは3-3から、ファイナル
      // ゲームは6-6からがデュース。一律3点で見ると、7-3 や 7-5 のように
      // 普通に決着したファイナルまでデュースとして数えてしまう。
      if (GameRules.isDeuceGame(
        team1Score: gameScore.team1Score,
        team2Score: gameScore.team2Score,
        isFinalGame: isFinalGame,
      )) {
        deuceTotal++;
        if (isWin) deuceWins++;
      }

      if (isFinalGame) {
        finalGameTotal++;
        if (isWin) finalGameWins++;
      }

      // サーブ・レシーブ判定
      // サーブ権が未記録（null）のゲームはどちらにも数えない。
      // 「サーブでない＝レシーブ」とすると、未記録のゲームが全部レシーブ側に
      // 入り、レシーブの本数と勝率が実際と食い違う（助言は本数で出す／出さないを
      // 決めているため、材料が無いのに出てしまう）。
      //
      // ファイナルゲームも数えない。ファイナルは2ポイントごとにサーブ権が
      // 交代するため「このゲームのサーブ側」が定まらず、記録側は1ポイント打つ
      // たびに serviceTeam を今のサーバーで上書きしている。つまり保存されて
      // いるのは最後のポイントを打った側で、どちらが入るかは最終スコア次第。
      // ファイナルゲームの勝敗はファイナルゲーム勝率で別に数えている。
      final serviceTeam = gameScore.serviceTeam;
      if (serviceTeam == null || isFinalGame) continue;

      final isService = (isThisTeam1 && serviceTeam == 'team1') ||
          (!isThisTeam1 && serviceTeam == 'team2');
      if (isService) {
        serviceTotal++;
        if (isWin) serviceWins++;
      } else {
        receiveTotal++;
        if (isWin) receiveWins++;
      }
    }
  }

  /// ゲーム番号ごとの勝率（%）。本数が無いゲーム番号は含めない。
  Map<int, double> get gameWinRates {
    final rates = <int, double>{};
    for (final entry in gameTotal.entries) {
      if (entry.value > 0) {
        rates[entry.key] = (gameWins[entry.key] ?? 0) / entry.value * 100;
      }
    }
    return rates;
  }

  double get serviceWinRate =>
      serviceTotal == 0 ? 0.0 : serviceWins / serviceTotal * 100;
  double get receiveWinRate =>
      receiveTotal == 0 ? 0.0 : receiveWins / receiveTotal * 100;
  double get deuceWinRate =>
      deuceTotal == 0 ? 0.0 : deuceWins / deuceTotal * 100;
  double get finalGameWinRate =>
      finalGameTotal == 0 ? 0.0 : finalGameWins / finalGameTotal * 100;
}

/// ポイント単位の集計（1stサーブ・ウィナー・自分のミス）
///
/// データベースから切り離してあるのは、個人単位の絞り込み（同姓の選手を
/// 取り違えないための自チーム判定を含む）をテストで固定できるようにするため
/// です。試合ごとに [addMatch] を呼ぶと、その試合のポイントが集計に足されます。
class PointTallies {
  int firstServeIn = 0;
  int firstServeTotal = 0;
  int firstServePointWins = 0;
  int firstServePointTotal = 0;
  int winnerCount = 0;
  int myErrorCount = 0;

  /// 1試合分のポイントを集計に足す
  ///
  /// [myTeam] は集計対象がその試合でいた側（'team1' / 'team2'）、
  /// [targetPlayerName] は個人単位のときの選手名（ペア・学校単位ではnull）。
  void addMatch({
    required String myTeam,
    required List<PointDetail> points,
    String? targetPlayerName,
  }) {
    final opponentTeam = myTeam == 'team1' ? 'team2' : 'team1';

    for (final point in points) {
      // 1stサーブ統計
      // 個人単位は本人が打ったサーブだけ、それ以外はチームのサーブを数える。
      // 個人単位でも自チーム側かどうかを必ず見る。選手名だけで判定すると、
      // 相手ペアに同姓の選手がいる試合で相手のサーブまで自分の本数に入る
      // （集計対象の試合の選び方は所属まで見て区別しているのに、ポイント側は
      // 名前しか持っていないため、ここで側を見ないと区別が消える）。
      final countsAsMyServe = targetPlayerName != null
          ? point.serverTeam == myTeam &&
              point.serverPlayer == targetPlayerName
          : point.serverTeam == myTeam;
      if (countsAsMyServe) {
        firstServeTotal++;
        if (point.firstServeIn) {
          firstServeIn++;
          firstServePointTotal++;
          if (point.pointWinner == myTeam) firstServePointWins++;
        }
      }

      // ウィナー／エラー統計
      if (targetPlayerName != null) {
        // 個人単位: 本人が決めた／ミスしたものだけ。
        // ここも側を見る。決めたポイントは自チームが取ったもの、ミスは相手が
        // 取ったものに限る（同姓の相手を自分として数えないため）。
        if (point.actionPlayer == targetPlayerName) {
          if (point.pointType == PointType.winner &&
              point.pointWinner == myTeam) {
            winnerCount++;
          }
          if (point.pointType == PointType.opponentError &&
              point.pointWinner == opponentTeam) {
            myErrorCount++;
          }
        }
      } else if (point.actionPlayer != null) {
        // ペア・学校単位: 打った選手が記録されたポイントだけを数える。
        // 簡易入力（詳細入力モードOFF）のポイントは「一つ戻る」用に
        // pointType='opponent_error'・actionPlayer=null の仮の値で保存される。
        // 種類で判定するだけだと、簡易入力の失点が全部「自分のミス」に入る。
        // 詳細入力は必ず選手を選ぶので、actionPlayer の有無で区別できる。
        if (point.pointWinner == myTeam &&
            point.pointType == PointType.winner) {
          winnerCount++;
        }
        if (point.pointWinner == opponentTeam &&
            point.pointType == PointType.opponentError) {
          myErrorCount++;
        }
      }
    }
  }

  /// 1stサーブ成功率（%）
  double get firstServeInRate =>
      firstServeTotal == 0 ? 0.0 : firstServeIn / firstServeTotal * 100;

  /// 1stサーブが入ったときのポイント取得率（%）
  double get firstServePointRate => firstServePointTotal == 0
      ? 0.0
      : firstServePointWins / firstServePointTotal * 100;
}

/// 保存済みの試合から統計を集計する
///
/// 以前は統計画面の中で計算していましたが、試合を保存した直後に
/// バックグラウンドでAI分析を生成する（統計画面を開いていなくても）ために
/// 画面から切り離してあります。画面はここが返した値を表示するだけです。
class StatisticsCalculator {
  StatisticsCalculator._(); // インスタンス化を防ぐ

  /// 集計対象 [subject] の統計を計算する
  static Future<StatisticsResult> calculate(StatsSubject subject) async {
    final matches = await DatabaseHelper.instance.getAllMatches();
    final relevantMatches = matches
        .where((m) => m.completedAt != null && subject.covers(m))
        .toList();

    int wins = 0;
    final tallies = GameTallies();
    final matchRecords = <MatchRecord>[];

    for (final match in relevantMatches) {
      final isThisTeam1 = subject.isTeam1(match);

      if (match.winner != null) {
        final won = (isThisTeam1 && match.winner == 'team1') ||
            (!isThisTeam1 && match.winner == 'team2');
        if (won) wins++;

        matchRecords.add(MatchRecord(
          date: match.createdAt,
          won: won,
          opponentLabel: subject.opponentLabel(match),
        ));
      }

      final gameScores =
          await DatabaseHelper.instance.getGameScoresByMatchId(match.id!);
      tallies.addMatch(
        gameCount: match.gameCount,
        gameScores: gameScores,
        isThisTeam1: isThisTeam1,
      );
    }

    final detailed = await _calculateDetailed(subject, relevantMatches);

    final recentResults = TrendStats.recentResults(matchRecords);
    final monthlyWinRates = TrendStats.monthly(matchRecords);
    final opponentRecords = TrendStats.opponents(matchRecords);

    // 勝率の母数は「勝敗が決まった試合」だけ。途中終了でゲーム数が並んだ試合は
    // winner が null のまま完了扱いになるため、分子に入らない試合を分母に含めると
    // 勝率が実際より低く出る（勝率推移カードも同じ母数で集計している）。
    final decidedMatches = matchRecords.length;
    final winRate = decidedMatches == 0 ? 0.0 : wins / decidedMatches * 100;
    final serviceWinRate = tallies.serviceWinRate;
    final receiveWinRate = tallies.receiveWinRate;
    final deuceWinRate = tallies.deuceWinRate;
    final finalGameWinRate = tallies.finalGameWinRate;
    final serviceTotal = tallies.serviceTotal;
    final receiveTotal = tallies.receiveTotal;
    final deuceTotal = tallies.deuceTotal;
    final finalGameTotal = tallies.finalGameTotal;

    return StatisticsResult(
      totalMatches: relevantMatches.length,
      winRate: winRate,
      gameWinRates: tallies.gameWinRates,
      deuceWinRate: deuceWinRate,
      deuceWins: tallies.deuceWins,
      deuceLosses: deuceTotal - tallies.deuceWins,
      serviceWinRate: serviceWinRate,
      receiveWinRate: receiveWinRate,
      finalGameWinRate: finalGameWinRate,
      finalGameWins: tallies.finalGameWins,
      finalGameTotal: finalGameTotal,
      recentResults: recentResults,
      monthlyWinRates: monthlyWinRates,
      opponentRecords: opponentRecords,
      hasPointDetails: detailed.hasPointDetails,
      firstServeInRate: detailed.firstServeInRate,
      firstServePointRate: detailed.firstServePointRate,
      winnerCount: detailed.winnerCount,
      myErrorCount: detailed.myErrorCount,
      advancedPointStats: detailed.advancedStats,
      insightInput: InsightInput(
        // 助言側は勝率と組で見るので、母数も勝率と同じ「勝敗が決まった試合」に揃える
        totalMatches: decidedMatches,
        winRate: winRate,
        recentResults: recentResults,
        serviceWinRate: serviceWinRate,
        receiveWinRate: receiveWinRate,
        serviceTotal: serviceTotal,
        receiveTotal: receiveTotal,
        deuceWinRate: deuceWinRate,
        deuceTotal: deuceTotal,
        finalGameWinRate: finalGameWinRate,
        finalGameTotal: finalGameTotal,
        hasPointDetails: detailed.hasPointDetails,
        firstServeInRate: detailed.firstServeInRate,
        firstServeTotal: detailed.firstServeTotal,
        pointStats: detailed.hasPointDetails ? detailed.advancedStats : null,
        opponents: opponentRecords,
      ),
    );
  }

  /// ポイント詳細データ（分析+）からの集計
  static Future<_DetailedStats> _calculateDetailed(
    StatsSubject subject,
    List<Match> relevantMatches,
  ) async {
    final tallies = PointTallies();
    bool hasData = false;
    final advancedStats = AdvancedPointStats();

    // 個人単位のときだけ、サーブ・ウィナーをその選手に絞り込む
    final targetPlayerName = subject.view == 2 ? subject.playerName : null;

    for (final match in relevantMatches) {
      if (match.id == null) continue;

      final pointDetails =
          await DatabaseHelper.instance.getPointDetailsByMatchId(match.id!);
      if (pointDetails.isEmpty) continue;

      hasData = true;

      final isThisTeam1 = subject.isTeam1(match);
      final myTeam = isThisTeam1 ? 'team1' : 'team2';

      // ゲームポイント判定にゲームスコアが要る
      final matchGameScores =
          await DatabaseHelper.instance.getGameScoresByMatchId(match.id!);
      advancedStats.addMatch(
        myTeam: myTeam,
        points: pointDetails,
        gameScores: matchGameScores,
        gameCount: match.gameCount,
      );

      tallies.addMatch(
        myTeam: myTeam,
        points: pointDetails,
        targetPlayerName: targetPlayerName,
      );
    }

    return _DetailedStats(
      hasPointDetails: hasData,
      firstServeInRate: tallies.firstServeInRate,
      firstServeTotal: tallies.firstServeTotal,
      firstServePointRate: tallies.firstServePointRate,
      winnerCount: tallies.winnerCount,
      myErrorCount: tallies.myErrorCount,
      advancedStats: advancedStats,
    );
  }
}

/// ポイント詳細からの集計結果（このファイル内部でのみ使用）
class _DetailedStats {
  final bool hasPointDetails;
  final double firstServeInRate;

  /// 1stサーブ成功率の母数（本人／自チームが打ったサーブの本数）
  final int firstServeTotal;
  final double firstServePointRate;
  final int winnerCount;
  final int myErrorCount;
  final AdvancedPointStats advancedStats;

  const _DetailedStats({
    required this.hasPointDetails,
    required this.firstServeInRate,
    this.firstServeTotal = 0,
    required this.firstServePointRate,
    required this.winnerCount,
    required this.myErrorCount,
    required this.advancedStats,
  });
}
