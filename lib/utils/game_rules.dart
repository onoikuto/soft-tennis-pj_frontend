import 'package:soft_tennis_scoring/models/game_score.dart';

/// ソフトテニスのゲーム進行ルールに関する共通ロジック
class GameRules {
  GameRules._(); // インスタンス化を防ぐ

  /// 勝利に必要なゲーム数を取得
  ///
  /// 5ゲームマッチ: 3ゲーム
  /// 7ゲームマッチ: 4ゲーム
  /// 9ゲームマッチ: 5ゲーム
  static int requiredGamesToWin(int gameCount) {
    switch (gameCount) {
      case 5:
        return 3;
      case 7:
        return 4;
      case 9:
        return 5;
      default:
        return 4;
    }
  }

  /// ゲームを取るのに必要なポイント数
  ///
  /// 通常のゲーム: 4ポイント先取
  /// ファイナルゲーム: 7ポイント先取
  /// どちらも2ポイント差が必要（デュースあり）。
  static int requiredPointsToWinGame({required bool isFinalGame}) =>
      isFinalGame ? 7 : 4;

  /// ポイント数からそのゲームの勝敗を判定
  ///
  /// 先取点数（通常4、ファイナル7）に達し、かつ2ポイント差で獲得です。
  /// 戻り値: 勝利チーム（'team1' / 'team2'）または null（進行中）
  ///
  /// 記録画面・モデル側のどちらからもここを呼びます。同じ式を手書きすると、
  /// 先取点数を直したときに片方だけ古いまま残ります。
  static String? determineGameWinner({
    required int team1Score,
    required int team2Score,
    required bool isFinalGame,
  }) {
    final required = requiredPointsToWinGame(isFinalGame: isFinalGame);
    if (team1Score >= required && team1Score - team2Score >= 2) {
      return 'team1';
    }
    if (team2Score >= required && team2Score - team1Score >= 2) {
      return 'team2';
    }
    return null;
  }

  /// そのゲームがデュースに入ったかどうかを判定
  ///
  /// デュースは「両者が先取点数-1に並んだ」時点から始まります。
  /// 通常のゲームは3-3、ファイナルゲームは6-6です。ファイナルを通常と
  /// 同じ3点で見ると、7-3 や 7-5 のように普通に決着したファイナルまで
  /// デュースとして数えてしまいます。
  static bool isDeuceGame({
    required int team1Score,
    required int team2Score,
    required bool isFinalGame,
  }) {
    final threshold = requiredPointsToWinGame(isFinalGame: isFinalGame) - 1;
    return team1Score >= threshold && team2Score >= threshold;
  }

  /// そのゲームにまだ1点も入っていないかどうかを判定
  static bool hasNoPoints(GameScore gameScore) =>
      gameScore.team1Score == 0 && gameScore.team2Score == 0;

  /// 点の入っている最後のゲームを取得（「一つ戻る」で点を戻す先）
  ///
  /// 1.0.5 までは、ゲームの最初の1点を戻すと 0-0 の行が残りました。そうした
  /// 行は飛ばします。最後の行だけを見ると、前のゲームへ戻れなくなります。
  /// [gameScores] はゲーム番号の昇順。戻せる点が無ければ null を返します。
  static GameScore? lastGameWithPoints(List<GameScore> gameScores) {
    for (var score in gameScores.reversed) {
      if (!hasNoPoints(score)) return score;
    }
    return null;
  }

  /// いま記録するゲームの番号（採点表で色を付ける行）
  ///
  /// 進行中（勝者なし）のゲームがあればその番号、無ければ最後のゲームの次。
  /// 試合が終わっていれば最後のゲームのまま進めない。
  /// 開き直し・得点・一つ戻るのどれでもここを呼び、保存済みの点数だけから決める。
  static int currentGameNumber(
    List<GameScore> gameScores, {
    required bool isMatchCompleted,
  }) {
    if (gameScores.isEmpty) return 1;
    for (var score in gameScores.reversed) {
      if (score.winner == null) return score.gameNumber;
    }
    final last = gameScores.last.gameNumber;
    return isMatchCompleted ? last : last + 1;
  }

  /// 試合設定に出す、ゲーム数の説明
  ///
  /// 例: 7ゲーム → 「7ゲームマッチ、ファイナル 3-3 タイブレーク」
  static String gameCountDescription(int gameCount) {
    final tied = requiredGamesToWin(gameCount) - 1;
    return '$gameCountゲームマッチ、ファイナル $tied-$tied タイブレーク';
  }

  /// ファイナルゲームかどうかを判定
  ///
  /// [gameCount] マッチのゲーム数設定（5/7/9）
  /// [gameScores] これまでのゲームスコア
  /// [gameNumber] 判定するゲーム番号
  ///
  /// ファイナルゲームは、ゲームカウントが同点のまま最終ゲームに達した場合に発生します。
  /// 例: 7ゲームマッチで3-3になった場合、次のゲーム（7ゲーム目）がファイナルゲーム
  static bool isFinalGame({
    required int gameCount,
    required List<GameScore> gameScores,
    required int gameNumber,
  }) {
    // 対象ゲームより前の完了したゲームの数をカウント
    int team1Games = 0;
    int team2Games = 0;
    for (var score in gameScores) {
      if (score.gameNumber < gameNumber && score.winner != null) {
        if (score.winner == 'team1') {
          team1Games++;
        } else if (score.winner == 'team2') {
          team2Games++;
        }
      }
    }

    final requiredGames = requiredGamesToWin(gameCount);
    final totalCompletedGames = team1Games + team2Games;

    // ゲームカウントが同点のまま最終ゲームに達した場合
    // 例: 7ゲームマッチで3-3（合計6ゲーム完了）の場合、次のゲームがファイナルゲーム
    return totalCompletedGames == requiredGames * 2 - 2 &&
        team1Games == team2Games;
  }
}
