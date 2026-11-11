import 'package:flutter/foundation.dart';

/// マッチ（試合）モデル
/// 
/// ソフトテニスの試合情報を表すデータモデルです。
/// 2つのチーム（ペア）の情報、大会情報、試合の進行状況などを保持します。
class Match {
  /// データベース上の主キー（自動生成）
  final int? id;

  /// 大会名
  /// 例: "夏季市民ソフトテニス大会"
  final String tournamentName;

  /// チーム1（ペアA）のプレイヤー1の名前
  final String team1Player1;

  /// チーム1（ペアA）のプレイヤー2の名前
  final String team1Player2;

  /// チーム1（ペアA）の所属（学校・クラブ名など）
  /// ペア共通の所属名を設定
  final String team1Club;

  /// チーム2（ペアB）のプレイヤー1の名前
  final String team2Player1;

  /// チーム2（ペアB）のプレイヤー2の名前
  final String team2Player2;

  /// チーム2（ペアB）の所属（学校・クラブ名など）
  /// ペア共通の所属名を設定
  final String team2Club;

  /// ゲーム数設定
  /// デフォルト: 7
  /// 有効な値: 5, 7, 9
  final int gameCount;

  /// 先サーブチーム
  /// 'team1': チーム1が先サーブ
  /// 'team2': チーム2が先サーブ
  /// null: 未設定
  final String? firstServe;

  /// 試合作成日時
  final DateTime createdAt;

  /// 試合完了日時
  /// null: 試合が進行中
  final DateTime? completedAt;

  /// 勝利チーム
  /// 'team1': チーム1の勝利
  /// 'team2': チーム2の勝利
  /// null: 試合が進行中または未完了
  final String? winner;

  Match({
    this.id,
    required this.tournamentName,
    required this.team1Player1,
    required this.team1Player2,
    required this.team1Club,
    required this.team2Player1,
    required this.team2Player2,
    required this.team2Club,
    this.gameCount = 7,
    this.firstServe,
    required this.createdAt,
    this.completedAt,
    this.winner,
  });

  /// データベース保存用のMapに変換
  /// 
  /// SQLiteのテーブル構造に合わせて、フィールド名をスネークケースに変換します。
  /// DateTimeはISO8601形式の文字列に変換されます。
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tournament_name': tournamentName,
      'team1_player1': team1Player1,
      'team1_player2': team1Player2,
      'team1_club': team1Club,
      'team2_player1': team2Player1,
      'team2_player2': team2Player2,
      'team2_club': team2Club,
      'game_count': gameCount,
      'first_serve': firstServe,
      'created_at': createdAt.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'winner': winner,
    };
  }

  /// データベースから取得したMapからMatchオブジェクトを生成
  /// 
  /// [map] データベースクエリ結果のMap
  /// 戻り値: Matchオブジェクト
  factory Match.fromMap(Map<String, dynamic> map) {
    try {
      return Match(
        id: map['id'] as int?,
        tournamentName: map['tournament_name'] as String? ?? '',
        team1Player1: map['team1_player1'] as String? ?? '',
        team1Player2: map['team1_player2'] as String? ?? '',
        team1Club: map['team1_club'] as String? ?? '',
        team2Player1: map['team2_player1'] as String? ?? '',
        team2Player2: map['team2_player2'] as String? ?? '',
        team2Club: map['team2_club'] as String? ?? '',
        gameCount: map['game_count'] as int? ?? 7,
        firstServe: map['first_serve'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
        completedAt: map['completed_at'] != null
            ? DateTime.parse(map['completed_at'] as String)
            : null,
        winner: map['winner'] as String?,
      );
    } catch (e) {
      // エラーログを出力
      debugPrint('Match.fromMap エラー: $e');
      debugPrint('Map内容: $map');
      rethrow;
    }
  }

  /// チーム1の表示名を取得
  /// 
  /// プレイヤー名と所属を組み合わせた文字列を返します。
  /// 例: "田中・佐藤 (早稲田大学)"
  String get team1DisplayName {
    final players = '$team1Player1・$team1Player2';
    return team1Club.isNotEmpty ? '$players ($team1Club)' : players;
  }

  /// チーム2の表示名を取得
  /// 
  /// プレイヤー名と所属を組み合わせた文字列を返します。
  /// 例: "伊藤・鈴木 (慶應大学)"
  String get team2DisplayName {
    final players = '$team2Player1・$team2Player2';
    return team2Club.isNotEmpty ? '$players ($team2Club)' : players;
  }

  /// 試合一覧の検索語に当てはまるか
  ///
  /// 大会名・選手名・所属のどれかに、大文字小文字を問わず含まれていれば真。
  /// 空の検索語はすべての試合に当てはまります。
  bool matchesQuery(String query) {
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return true;
    return [
      tournamentName,
      team1Player1,
      team1Player2,
      team1Club,
      team2Player1,
      team2Player2,
      team2Club,
      team1DisplayName,
      team2DisplayName,
    ].any((field) => field.toLowerCase().contains(q));
  }

  /// 一部の項目だけを差し替えた写しを作る
  ///
  /// 渡さなかった項目は元の値がそのまま残ります。全項目を書き写す必要が
  /// なくなるため、項目が増えたときの写し忘れが起きません。
  /// [firstServe] [completedAt] [winner] は null を入れたい場面（試合を進行中に
  /// 戻す、先サーブを未設定に戻す）があるため、差し替えの有無をフラグで
  /// 区別します。
  Match copyWith({
    int? id,
    String? tournamentName,
    String? team1Player1,
    String? team1Player2,
    String? team1Club,
    String? team2Player1,
    String? team2Player2,
    String? team2Club,
    int? gameCount,
    String? firstServe,
    bool clearFirstServe = false,
    DateTime? createdAt,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? winner,
    bool clearWinner = false,
  }) {
    return Match(
      id: id ?? this.id,
      tournamentName: tournamentName ?? this.tournamentName,
      team1Player1: team1Player1 ?? this.team1Player1,
      team1Player2: team1Player2 ?? this.team1Player2,
      team1Club: team1Club ?? this.team1Club,
      team2Player1: team2Player1 ?? this.team2Player1,
      team2Player2: team2Player2 ?? this.team2Player2,
      team2Club: team2Club ?? this.team2Club,
      gameCount: gameCount ?? this.gameCount,
      firstServe: clearFirstServe ? null : (firstServe ?? this.firstServe),
      createdAt: createdAt ?? this.createdAt,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      winner: clearWinner ? null : (winner ?? this.winner),
    );
  }

  /// 試合が完了しているかどうかを判定
  ///
  /// 「終了／進行中」の表示や統計の集計対象は、どこも completedAt だけで
  /// 判定しています。ゲーム数が並んで途中終了した試合は winner が null の
  /// まま完了扱いになるため、winner まで条件に入れると画面と食い違います。
  bool get isCompleted => completedAt != null;
}
