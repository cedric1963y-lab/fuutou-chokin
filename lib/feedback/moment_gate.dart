/// 評価のお願い（RatingAsk）とプレミアムの案内（PremiumMoments）が、
/// 同じ起動のうちに重ならないようにするための、メモリ上だけの目印。
/// アプリを終了すると消える（＝起動ごとにリセット）。
class MomentGate {
  /// この起動中に、評価のお願いを出した。
  static bool reviewAsked = false;

  /// この起動中に、プレミアムの案内を出した。
  static bool inviteShown = false;

  /// テスト用。
  static void reset() {
    reviewAsked = false;
    inviteShown = false;
  }
}
