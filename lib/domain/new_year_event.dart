import 'ledger.dart';

/// App Store In-App Event「新年の袋分け」（2027-01-01 〜 2027-01-31、日本時間）。
///
/// 日付は端末のローカル日付で判定する（日本向けアプリ）。
/// ディープリンク `fuutouchokin://event/newyear` は期間前・期間中・終了後のどれでも開ける。
enum NewYearPhase { upcoming, live, ended }

abstract final class NewYearEvent {
  /// 開始日（0:00）
  static final DateTime start = DateTime(2027, 1, 1);

  /// 終了日の翌日（この日より前までが期間）
  static final DateTime endExclusive = DateTime(2027, 2, 1);

  /// 目標にする支出の記録回数
  static const spendGoal = 5;

  static NewYearPhase phaseAt(DateTime now) {
    if (now.isBefore(start)) return NewYearPhase.upcoming;
    if (!now.isBefore(endExclusive)) return NewYearPhase.ended;
    return NewYearPhase.live;
  }

  static bool inWindow(DateTime d) => !d.isBefore(start) && d.isBefore(endExclusive);

  /// `fuutouchokin://event/newyear`（や、Flutter が渡す `/event/newyear`）かどうか。
  static bool isEventLink(Uri? uri) {
    if (uri == null) return false;
    if (uri.hasScheme) {
      return uri.scheme.toLowerCase() == 'fuutouchokin' &&
          uri.host.toLowerCase() == 'event' &&
          _trimSlash(uri.path) == 'newyear';
    }
    final segs = uri.pathSegments.where((s) => s.isNotEmpty).map((s) => s.toLowerCase()).toList();
    return segs.length == 2 && segs[0] == 'event' && segs[1] == 'newyear';
  }

  static bool isEventRoute(String? route) {
    if (route == null || route.isEmpty) return false;
    return isEventLink(Uri.tryParse(route));
  }

  static String _trimSlash(String p) => p.replaceAll('/', '').toLowerCase();

  /// 期間中に記録した支出の回数（今の期間と、締めた期間の両方）。
  static int spendsInWindow(Ledger l) {
    var n = l.spends.where((s) => inWindow(s.on)).length;
    for (final p in l.history) {
      n += p.spends.where((s) => inWindow(s.on)).length;
    }
    return n;
  }

  /// お年玉・お正月用の袋があるか（名前に お年玉／正月／新年 を含む）。
  static bool hasNewYearEnvelope(Ledger l) => l.envelopes.any(
        (e) => !e.isSavings && (e.name.contains('お年玉') || e.name.contains('正月') || e.name.contains('新年')),
      );

  static NewYearProgress progress(Ledger l) => NewYearProgress(
        hasEnvelope: hasNewYearEnvelope(l),
        spends: spendsInWindow(l),
      );
}

class NewYearProgress {
  const NewYearProgress({required this.hasEnvelope, required this.spends});
  final bool hasEnvelope;
  final int spends;

  int get spendsShown => spends > NewYearEvent.spendGoal ? NewYearEvent.spendGoal : spends;
  bool get spendDone => spends >= NewYearEvent.spendGoal;
  bool get complete => hasEnvelope && spendDone;
}
