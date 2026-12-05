import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ledger.dart';
import '../look/envelope_card.dart';
import '../look/kraft_paper.dart';
import '../look/kraft_theme.dart';

/// 使い方ガイドを見たかどうか（端末内にだけ保存）。
class GuideStore {
  const GuideStore({this.enabled = true});

  /// テストや撮影モードでは false にして、自動では出さない。
  final bool enabled;

  static const seenKey = 'fuutou.guide.seen.v1';

  Future<bool> shouldAutoShow() async {
    if (!enabled) return false;
    try {
      final p = await SharedPreferences.getInstance();
      return !(p.getBool(seenKey) ?? false);
    } catch (_) {
      return false;
    }
  }

  Future<void> markSeen() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(seenKey, true);
    } catch (_) {}
  }
}

/// はじめての人向けの、3枚の使い方ガイド。設定からいつでも開き直せる。
class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key, this.reopened = false, this.initialPage = 0});

  /// 最初に開くページ（0〜2）。テストや確認用。
  final int initialPage;

  /// 設定から開いたとき true（最後のボタンが「とじる」になる）。
  final bool reopened;

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  late final _page = PageController(initialPage: widget.initialPage);
  late int _index = widget.initialPage;
  static const _count = 3;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop();

  void _next() {
    if (_index >= _count - 1) {
      _close();
    } else {
      _page.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _count - 1;
    return Scaffold(
      body: KraftPaper(
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: TextButton(
                    onPressed: _close,
                    child: Text(widget.reopened ? 'とじる' : 'スキップ',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: Kraft.inkSoft)),
                  ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _page,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: const [_PageSpend(), _PageLeft(), _PageWidget()],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _count; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _index ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _index ? Kraft.bar : Kraft.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _next,
                    child: Text(last ? (widget.reopened ? 'とじる' : 'はじめる') : '次へ'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuidePage extends StatelessWidget {
  const _GuidePage({
    required this.step,
    required this.title,
    required this.visual,
    required this.lines,
  });
  final String step;
  final String title;
  final Widget visual;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(step,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: Kraft.stamp, letterSpacing: 1)),
          const SizedBox(height: 4),
          Text(title,
              style: const TextStyle(fontFamily: Kraft.display, fontSize: 25, height: 1.3)),
          const SizedBox(height: 18),
          Center(child: visual),
          const SizedBox(height: 20),
          for (final t in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 7, right: 8),
                    child: CircleAvatar(radius: 3, backgroundColor: Kraft.coinDeep),
                  ),
                  Expanded(
                    child: Text(t, style: const TextStyle(height: 1.55, fontSize: 15)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 見本の封筒（アプリ本体と同じ EnvelopeCard）。
class _Sample extends StatelessWidget {
  const _Sample({
    required this.name,
    required this.left,
    required this.funded,
    this.tint = EnvelopeTint.kraft,
    this.savings = false,
    this.width = 150,
  });
  final String name;
  final int left;
  final int funded;
  final EnvelopeTint tint;
  final bool savings;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width / 0.85,
      child: EnvelopeCard(
        name: name,
        tint: tint,
        left: left,
        funded: funded,
        isSavings: savings,
      ),
    );
  }
}

class _PageSpend extends StatelessWidget {
  const _PageSpend();

  @override
  Widget build(BuildContext context) {
    return _GuidePage(
      step: '1 / 3',
      title: '使ったら、封筒をタップ',
      visual: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              const _Sample(name: '食費', left: 18400, funded: 30000, width: 134),
              Positioned(
                right: -4,
                bottom: -10,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(color: Kraft.bar, shape: BoxShape.circle),
                  child: const Icon(Icons.touch_app, color: Colors.white, size: 22),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('−¥680',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: Kraft.stamp, fontSize: 13)),
                Icon(Icons.arrow_forward, color: Kraft.inkSoft),
              ],
            ),
          ),
          const _Sample(name: '食費', left: 17720, funded: 30000, width: 134),
        ],
      ),
      lines: const [
        '買い物をしたら、その封筒をタップして金額を入力。画面上の「支出を記録」ボタンからでもOKです。',
        '封筒の中のお金が、使った分だけ減ります。',
        '封筒を長押しすると、名前や予算、色を変えられます。',
      ],
    );
  }
}

class _PageLeft extends StatelessWidget {
  const _PageLeft();

  @override
  Widget build(BuildContext context) {
    return _GuidePage(
      step: '2 / 3',
      title: '残りが一目で分かる',
      visual: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Sample(name: '食費', left: 3200, funded: 30000, width: 134),
              SizedBox(width: 12),
              _Sample(
                  name: '貯金',
                  left: 52000,
                  funded: 10000,
                  tint: EnvelopeTint.mustard,
                  savings: true,
                  width: 134),
            ],
          ),
          const SizedBox(height: 14),
          IgnorePointer(
            child: SizedBox(
              width: 260,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('繰り越す')),
                  ButtonSegment(value: 1, label: Text('貯金へ')),
                ],
                selected: const {0},
                onSelectionChanged: (_) {},
              ),
            ),
          ),
        ],
      ),
      lines: const [
        '封筒の「のこり」と右の細いゲージで、あといくら使えるかがすぐ分かります。使いすぎると赤くなります。',
        '給料日になったら、残ったお金を袋ごとに「繰り越す」か「貯金へ」で選べます。',
        '「貯金」の袋には、移したお金がたまっていきます。',
      ],
    );
  }
}

class _PageWidget extends StatelessWidget {
  const _PageWidget();

  @override
  Widget build(BuildContext context) {
    return _GuidePage(
      step: '3 / 3',
      title: 'ホーム画面で残りをチェック',
      visual: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Kraft.paper,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Kraft.line),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 8,
                    offset: const Offset(0, 3)),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Sample(name: '食費', left: 17720, funded: 30000, width: 132),
                SizedBox(width: 10),
                _Sample(
                    name: '日用品',
                    left: 6400,
                    funded: 8000,
                    tint: EnvelopeTint.sage,
                    width: 132),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text('封筒ののこり（ウィジェット）',
              style: TextStyle(fontSize: 12.5, color: Kraft.inkSoft, fontWeight: FontWeight.w700)),
        ],
      ),
      lines: const [
        'ホーム画面を長押し → 左上の「＋」→「封筒貯金」の「封筒ののこり」を追加します。',
        'アプリを開かなくても、封筒の残りが見られます。小・中・大のサイズがあります。',
        'ウィジェットの封筒をタップすると、その封筒の支出入力がすぐ開きます。',
        'このガイドは、設定の「使い方ガイド」からいつでも見直せます。',
      ],
    );
  }
}
