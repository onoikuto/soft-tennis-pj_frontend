import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:soft_tennis_scoring/database/database_helper.dart';

/// App Store の評価をお願いする窓（Apple 標準）を出すかどうかを決めるサービス
///
/// 評価が0件だと、検索順位でも「入れてみるか」の判断でも不利になります。
/// ただし、しつこく聞くと嫌われるので、次の決まりで出します。
///
/// 1. **試合を最後まで記録できた直後だけ**。うまくいった瞬間に聞くのが一番
///    答えてもらえます。途中で終了した試合では聞きません。
/// 2. **完了した試合が [milestones] の数に届いたときに1回ずつ**。使い込んで
///    くれた人ほど、もう一度だけ聞く機会があります。
/// 3. 実際に窓を出すかは Apple が決めます（1年に3回まで）。ここで決めるのは
///    「頼んでよいか」だけです。
class ReviewPromptService {
  ReviewPromptService._(); // インスタンス化を防ぐ

  /// 完了した試合がこの数に届いたときに頼む
  static const List<int> milestones = [3, 10, 30];

  /// 頼んだことのある節目（例: 3）を覚えておくキー
  static const String _askedKey = 'review_prompt_asked_milestones';

  /// 完了した試合の数 [completedCount] と、頼み済みの節目 [asked] から、
  /// 今回頼むべき節目を返す。頼まなくてよければ null。
  ///
  /// 節目を飛び越えた場合（例: 2試合から一気に4試合になった）でも、
  /// 届いた節目のうち一番大きいものを1回だけ使います。
  @visibleForTesting
  static int? milestoneToAsk(int completedCount, Set<int> asked) {
    int? hit;
    for (final m in milestones) {
      if (completedCount >= m) hit = m;
    }
    if (hit == null || asked.contains(hit)) return null;
    return hit;
  }

  /// 試合を最後まで記録できた直後に呼ぶ
  ///
  /// 失敗しても採点の流れは止めません（評価の窓は「出なくても困らない」もの）。
  static Future<void> maybeAskAfterMatchCompleted() async {
    try {
      final matches = await DatabaseHelper.instance.getAllMatches();
      final completed = matches.where((m) => m.isCompleted).length;

      final prefs = await SharedPreferences.getInstance();
      final asked = (prefs.getStringList(_askedKey) ?? const [])
          .map(int.tryParse)
          .whereType<int>()
          .toSet();
      final milestone = milestoneToAsk(completed, asked);
      if (milestone == null) return;

      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      // 頼んだ記録を先に残す（窓の表示中にアプリが落ちても、二度は聞かない）
      await prefs.setStringList(
        _askedKey,
        [...asked.map((e) => '$e'), '$milestone'],
      );
      await review.requestReview();
    } catch (e) {
      debugPrint('評価のお願いを出せませんでした（無視して続行）: $e');
    }
  }
}
