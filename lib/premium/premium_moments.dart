import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/yen.dart';
import '../feedback/moment_gate.dart';
import '../look/kraft_theme.dart';
import 'premium_nudge.dart';
import 'premium_screen.dart';
import 'seasonal.dart';

/// プレミアムを案内する「気持ちが乗った瞬間」。
enum MomentKind {
  /// 給料日の締めが終わった直後（貯金できた・新しい期間がはじまった）
  payday,

  /// 支出の記録がしばらく続いたあと、1件記録し終えたとき
  spendMilestone,

  /// 袋を追加して、袋の編集を閉じたとき
  envelopeAdded,
}

/// うれしい瞬間に、1枚の小さな案内シート（下から出て、すぐ閉じられる）を出す。
///
/// 出し方の約束：
///  - 買っていない人にだけ。全画面ではなく、下から出る小さなシート
///  - 前に出してから3日以上あける／ぜんぶで4回まで／給料日の締め以外は種類ごとに1回まで
///  - 「あとで」でも、外をタップ・下にスワイプでも閉じられる。「今後は表示しない」で二度と出さない
///  - 起動ごとに1回まで。評価のお願いが出た起動では出さない（逆も同じ）
///  - 全画面広告から2分以内は出さない
///  - 今ある機能を有料にしたり、ロックしたりはしない（案内するだけ）
class PremiumMoments {
  const PremiumMoments({this.enabled = true, this.testMode = false});

  /// テスト・撮影モードでは false（何も保存せず、何も出さない）
  final bool enabled;

  /// ウィジェットテスト用（機種・テスト環境の判定をとばす）
  @visibleForTesting
  final bool testMode;

  static const minGap = Duration(days: 3);
  static const maxInvites = 4;
  static const maxPaydayInvites = 2;
  static const minLaunches = 2;
  static const minSpends = 7;
  static const minSpendDays = 2;
  static const adQuiet = Duration(minutes: 2);

  static const kLastAt = 'fuutou.moment.lastAt';
  static const kShown = 'fuutou.moment.shown';
  static const kOptOut = 'fuutou.moment.optOut';
  // RatingAsk / AdService と同じ保存キー
  static const kFirstDay = 'fuutou.rating.firstDay';
  static const kSpendDays = 'fuutou.rating.spendDays';
  static const kLastInterstitial = 'fuutou.ads.lastInterstitial';

  bool get _platformOk =>
      enabled &&
      (testMode ||
          (!kIsWeb &&
              Platform.isIOS &&
              !Platform.environment.containsKey('FLUTTER_TEST')));

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 出してよいかの判定（テスト用に切り出し）。
  static bool shouldShow({
    required DateTime now,
    required MomentKind kind,
    required bool optedOut,
    required int? lastAtMs,
    required List<String> shown,
    required int launches,
    required String? firstDay,
    required int spends,
    required int spendDays,
    required int? lastInterstitialMs,
    required bool reviewAskedThisSession,
    required bool inviteShownThisSession,
  }) {
    if (optedOut) return false;
    if (reviewAskedThisSession || inviteShownThisSession) return false;
    if (shown.length >= maxInvites) return false;
    final same = shown.where((k) => k == kind.name).length;
    if (same >= (kind == MomentKind.payday ? maxPaydayInvites : 1))
      return false;
    if (lastAtMs != null &&
        now.difference(DateTime.fromMillisecondsSinceEpoch(lastAtMs)) <
            minGap) {
      return false;
    }
    if (lastInterstitialMs != null &&
        now.difference(
              DateTime.fromMillisecondsSinceEpoch(lastInterstitialMs),
            ) <
            adQuiet) {
      return false;
    }
    // 給料日の締めは、それ自体が大きな節目。ほかは使い慣れてから（初日・起動1回目は出さない）
    if (kind != MomentKind.payday) {
      if (launches < minLaunches) return false;
      if (firstDay == null || firstDay == _day(now)) return false;
    }
    if (kind == MomentKind.spendMilestone) {
      if (spends < minSpends || spendDays < minSpendDays) return false;
    }
    return true;
  }

  /// 案内の文言（テスト用に切り出し）。買い切りとだけ書き、金額は書かない。
  static ({String title, String body}) copyFor(
    MomentKind kind, {
    required PremiumSeason season,
    int moved = 0,
    bool first = false,
  }) {
    switch (kind) {
      case MomentKind.payday:
        final goal = switch (season) {
          PremiumSeason.yearEnd => 'ボーナスや帰省の分も、目標をつけると\n「あと◯円」で進み具合が見えます。',
          PremiumSeason.newYear => 'お年玉や新年の目標をつけると、\n「あと◯円」と進み具合が見えます。',
          PremiumSeason.normal => '「旅行 10万円」のような目標をつけると、\n「あと◯円」と進み具合が見えます。',
        };
        if (first) {
          return (title: 'はじめての袋分け、おつかれさまでした', body: goal);
        }
        if (moved > 0) {
          return (title: '${yen(moved)} の貯金、おつかれさまです', body: goal);
        }
        return (
          title: '新しい期間のはじまりです',
          body: '月ごとのグラフで、袋ごとの支出と予算の移り変わりを\n見くらべられます。',
        );
      case MomentKind.spendMilestone:
        return (
          title: '記録が続いていますね',
          body: 'たまった記録は、CSVにしてExcelや家計簿ソフトへ移せます。月ごとのグラフも見られます。',
        );
      case MomentKind.envelopeAdded:
        return (title: '袋が整ってきました', body: '月ごとのグラフで、袋ごとの支出と予算の推移を\n見くらべられます。');
    }
  }

  /// 条件がそろえば案内シートを出す。出したら true
  /// （その場面では、全画面広告や評価のお願いは出さない）。
  Future<bool> invite(
    BuildContext context,
    MomentKind kind, {
    required bool unlocked,
    int moved = 0,
    bool first = false,
    Duration delay = const Duration(milliseconds: 800),
  }) async {
    if (!_platformOk || unlocked) return false;
    try {
      final p = await SharedPreferences.getInstance();
      final ok = shouldShow(
        now: DateTime.now(),
        kind: kind,
        optedOut: p.getBool(kOptOut) ?? false,
        lastAtMs: p.getInt(kLastAt),
        shown: p.getStringList(kShown) ?? const [],
        launches: p.getInt(PremiumNudge.kLaunches) ?? 0,
        firstDay: p.getString(kFirstDay),
        spends: p.getInt(PremiumNudge.kSpendCount) ?? 0,
        spendDays: (p.getStringList(kSpendDays) ?? const []).length,
        lastInterstitialMs: p.getInt(kLastInterstitial),
        reviewAskedThisSession: MomentGate.reviewAsked,
        inviteShownThisSession: MomentGate.inviteShown,
      );
      if (!ok) return false;
      // 先に記録（起動ごとに1回・3日あける）。出す直前に評価のお願いが割り込んだら出さない。
      MomentGate.inviteShown = true;
      await Future<void>.delayed(delay);
      if (!context.mounted) return false;
      await p.setInt(kLastAt, DateTime.now().millisecondsSinceEpoch);
      await p.setStringList(kShown, [...?p.getStringList(kShown), kind.name]);
      final copy = copyFor(
        kind,
        season: seasonFor(seasonClock()),
        moved: moved,
        first: first,
      );
      final choice = await showModalBottomSheet<InviteChoice>(
        context: context,
        useSafeArea: true,
        backgroundColor: Kraft.card,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (_) => PremiumInviteSheet(title: copy.title, body: copy.body),
      );
      if (choice == InviteChoice.never) {
        await p.setBool(kOptOut, true);
      } else if (choice == InviteChoice.detail && context.mounted) {
        await openPremium(context);
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}

enum InviteChoice { detail, later, never }

/// 下から出る、小さな案内。閉じるのはいつでも自由。
class PremiumInviteSheet extends StatelessWidget {
  const PremiumInviteSheet({
    super.key,
    required this.title,
    required this.body,
  });
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.workspace_premium_outlined,
              size: 38,
              color: Kraft.coinDeep,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(height: 1.55, color: Kraft.inkSoft),
            ),
            const SizedBox(height: 6),
            const Text(
              'プレミアム（買い切り）\n貯金の目標・月ごとのグラフ・CSV書き出し・広告なし\n今ある機能は、そのまま使えます。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.5, color: Kraft.inkSoft),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(InviteChoice.detail),
              child: const Text('くわしく見る'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(InviteChoice.later),
              child: const Text('あとで'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(InviteChoice.never),
              style: TextButton.styleFrom(foregroundColor: Kraft.inkSoft),
              child: const Text('今後は表示しない', style: TextStyle(fontSize: 12.5)),
            ),
          ],
        ),
      ),
    );
  }
}
