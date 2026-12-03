import 'dart:convert';

import 'package:flutter/material.dart' hide Text;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/embed_env.dart';
import '../core/l10n.dart';
import '../core/pane.dart';
import '../core/platform.dart';
import '../core/theme.dart';
import '../services/dialogue_audio.dart';
import '../services/ko_reading.dart';
import '../services/script_sync.dart';
import '../services/tts_service.dart';
import '../services/usage.dart';
import '../core/tr_text.dart';

/// L0 「자주 쓰는 문장」 — 하루 20문장, 2일차부터 누적 복습, 달성률과 칭찬만(꾸짖는 말 없음).
/// 베트남어앱 l0_course_screen.dart 와 같은 과정(2026-12-02 사용자 「L0는 리뷰없이 바로 게시」). 그림·영상은 없음, 소리는 기기 TTS. 무료.
class L0Item {
  final String id, es, rd, ko;
  const L0Item(this.id, this.es, this.rd, this.ko);
}

class L0Data {
  static const perDay = 20;
  static Future<List<L0Item>>? _f;
  static int _rev = -1;

  /// 서버 원고(ScriptSync)가 있으면 그것, 없으면 앱 안 것 — 문장을 고쳐 올리면 새 빌드 없이 바뀐다(2026-12-03).
  /// 문장 id 는 학습 기록의 열쇠이므로 다시 매기지 않는다.
  static Future<List<L0Item>> load() {
    final rev = ScriptSync.instance.shownRev;
    if (_f != null && rev == _rev) return _f!;
    _rev = rev;
    return _f = ScriptSync.instance.load('sentences/es_l0_sentences.json').then(parse);
  }

  static List<L0Item> parse(String raw) => [
        for (final s in (jsonDecode(raw) as Map<String, dynamic>)['sets'] as List)
          for (final x in (s as Map<String, dynamic>)['sentences'] as List)
            L0Item(x['id'] as String, x['es'] as String, x['rd'] as String? ?? '', x['ko'] as String? ?? ''),
      ];

  static int dayCount(List<L0Item> all) => (all.length / perDay).ceil();
  static List<L0Item> newOf(List<L0Item> all, int day) => all.skip((day - 1) * perDay).take(perDay).toList();
  static List<L0Item> reviewOf(List<L0Item> all, int day) => all.take((day - 1) * perDay).toList();

  static String message(int day) {
    if (day >= 10) return tr('놀랍지 않나요? 하루 10~20분이면 2주 만에 200문장을 80% 이상 말할 수 있어요.');
    if (day >= 6) return tr('한 주 더 복습하면 80%가 돼요.');
    if (day >= 5) return tr('5일을 채웠어요. 달성률이 50% 이상 올라갈 거예요.');
    return tr('달성률이 10%가 나와도 괜찮아요. 믿고 5일만 누적 복습해 보세요.');
  }

  static int rate(Set<String> known, List<L0Item> items) =>
      items.isEmpty ? 0 : (items.where((x) => known.contains(x.id)).length * 100 / items.length).round();
}

/// 칭찬 — 얼마 만에 오든, 몇 %든 칭찬한다.
class L0Cheer {
  static int step(int pct) => pct ~/ 10 * 10;
  static String? rate(int best, int pct) {
    final s = step(pct);
    if (s <= best || s == 0) return null;
    if (s >= 100) return tr('🏆 달성률 100%! 전부 말했어요. 정말 대단해요!');
    if (s >= 80) return trf('🎉 달성률 {0}% 달성! 목표였던 80%를 넘었어요!', [s]);
    if (s >= 50) return trf('🎉 달성률 {0}% 달성! 절반을 넘었어요. 입에 붙기 시작했어요.', [s]);
    if (s >= 20) return trf('👏 달성률 {0}% 달성! 지난번보다 더 많이 말했어요.', [s]);
    return tr('👏 달성률 10% 달성! 첫 고지를 넘었어요. 이대로만 하면 돼요.');
  }

  static String gap(int? gap, int streak) {
    if (gap == null) return tr('🌱 첫 복습을 해냈어요. 시작이 제일 어려운 거예요!');
    if (gap <= 0) return tr('💪 오늘 또 했어요! 한 번 더 한 만큼 입에 더 붙어요.');
    if (gap == 1) return trf('🔥 {0}일째 매일 하고 있어요. 최고예요!', [streak]);
    if (gap <= 3) return tr('👍 3일 안에 돌아왔어요. 잊기 전에 딱 맞춰 왔어요!');
    if (gap <= 7) return tr('😊 일주일 안에 돌아왔어요. 다시 온 게 제일 잘한 거예요!');
    return tr('🤗 다시 돌아왔어요! 돌아온 것만으로 충분히 잘했어요.');
  }

  static String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 복습 한 번을 기록하고 칭찬 줄들을 돌려준다.
  static Future<List<String>> record(int pct, {DateTime? now}) async {
    final p = await SharedPreferences.getInstance();
    final today = now ?? DateTime.now();
    final last = DateTime.tryParse(p.getString(pk('l0_last_v1')) ?? '');
    final g = last == null ? null : DateTime(today.year, today.month, today.day).difference(DateTime(last.year, last.month, last.day)).inDays;
    var streak = p.getInt(pk('l0_streak_v1')) ?? 0;
    streak = g == null ? 1 : g == 0 ? (streak < 1 ? 1 : streak) : g == 1 ? streak + 1 : 1;
    final best = p.getInt(pk('l0_best_v1')) ?? 0;
    final r = rate(best, pct);
    await p.setString(pk('l0_last_v1'), _day(today));
    await p.setInt(pk('l0_streak_v1'), streak);
    if (step(pct) > best) await p.setInt(pk('l0_best_v1'), step(pct));
    return [?r, gap(g, streak)];
  }
}

/// 기록 — 말할 수 있는 문장(문장 번호), 새 문장을 본 날, 누적 복습을 마친 날.
class L0Progress {
  static String get _known => pk('l0_known_v1');
  static String get _days => pk('l0_days_v1');
  static String get _reviewed => pk('l0_reviewed_v1');
  static Future<Set<String>> _get(String k) async => ((await SharedPreferences.getInstance()).getStringList(k) ?? const []).toSet();
  static Future<Set<String>> known() => _get(_known);
  static Future<Set<String>> days() => _get(_days);
  static Future<Set<String>> reviewed() => _get(_reviewed);
  static Future<void> _add(String k, String v) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(k, ({...?p.getStringList(k), v}).toList());
  }

  static Future<void> markDay(int day) => _add(_days, '$day');
  static Future<void> markReviewed(int day) => _add(_reviewed, '$day');
  static Future<void> setKnown(String id, bool ok) async {
    final p = await SharedPreferences.getInstance();
    final s = (p.getStringList(_known) ?? const []).toSet();
    ok ? s.add(id) : s.remove(id);
    await p.setStringList(_known, s.toList());
  }
}

const _green = Color(0xFF2A9D74);
const _greenBg = Color(0xFFE2F5EC);

class L0Meter extends StatelessWidget {
  final int pct;
  const L0Meter(this.pct, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        Text(tr('달성률'), style: const TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w700)),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: pct / 100, minHeight: 10, backgroundColor: AppColors.line, color: _green),
          ),
        ),
        const SizedBox(width: 10),
        Text('$pct%', key: const ValueKey('l0-rate'), style: const TextStyle(fontSize: 14, color: AppColors.sumi, fontWeight: FontWeight.w800)),
      ]);
}

/// 첫 화면 — 날짜 목록.
class L0CourseScreen extends StatefulWidget {
  const L0CourseScreen({super.key});
  @override
  State<L0CourseScreen> createState() => _L0CourseScreenState();
}

class _L0CourseScreenState extends State<L0CourseScreen> {
  List<L0Item>? _all;
  Set<String> _known = {}, _days = {}, _rev = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await L0Data.load();
    final k = await L0Progress.known(), d = await L0Progress.days(), r = await L0Progress.reviewed();
    if (!mounted) return;
    setState(() {
      _all = all;
      _known = k;
      _days = d;
      _rev = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return Scaffold(
      backgroundColor: AppColors.washi,
      appBar: AppBar(title: Text(tr('자주 쓰는 문장')), actions: const [KoReadingToggleAction()]),
      body: all == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)),
              children: [
                Text(tr('스페인어 화자가 정말 많이 쓰는 문장이에요. 하루 20문장, 다음 날부터는 앞의 문장을 모두 다시 말해 봐요.'),
                    style: const TextStyle(fontSize: 13, color: AppColors.sumiLight, height: 1.45)),
                const SizedBox(height: 12),
                L0Meter(L0Data.rate(_known, all)),
                const SizedBox(height: 4),
                Text(trf('{0}문장 중 {1}문장을 말할 수 있어요', [all.length, all.where((x) => _known.contains(x.id)).length]),
                    style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 14),
                for (var d = 1; d <= L0Data.dayCount(all); d++) _dayTile(all, d),
              ],
            ),
    );
  }

  Widget _dayTile(List<L0Item> all, int d) {
    final nw = L0Data.newOf(all, d), prev = L0Data.reviewOf(all, d);
    final done = _days.contains('$d') && (prev.isEmpty || _rev.contains('$d'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: done ? _greenBg : AppColors.washi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.line)),
        child: InkWell(
          key: ValueKey('l0-day-$d'),
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            await openFull(context, (_) => L0DayScreen(day: d));
            _load();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(children: [
              SizedBox(width: 62, child: Text(trf('{0}일차', [d]), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.sumi))),
              Expanded(
                child: Text(prev.isEmpty ? trf('새 문장 {0}', [nw.length]) : trf('누적 복습 {0} · 새 문장 {1}', [prev.length, nw.length]),
                    style: const TextStyle(fontSize: 13, color: AppColors.sumiLight)),
              ),
              Icon(done ? Icons.check_circle : Icons.chevron_right_rounded, color: done ? _green : AppColors.muted, size: 20),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 하루 — (2일차부터) 누적 복습 → 새 문장.
class L0DayScreen extends StatefulWidget {
  final int day;
  const L0DayScreen({super.key, required this.day});
  @override
  State<L0DayScreen> createState() => _L0DayScreenState();
}

class _L0DayScreenState extends State<L0DayScreen> {
  List<L0Item>? _all;
  Set<String> _known = {}, _rev = {};

  @override
  void initState() {
    super.initState();
    _load();
    L0Progress.markDay(widget.day);
    Usage.l0Day(widget.day);
  }

  @override
  void dispose() {
    TtsService.instance.stop();
    super.dispose();
  }

  Future<void> _load() async {
    final all = await L0Data.load();
    final k = await L0Progress.known(), r = await L0Progress.reviewed();
    if (!mounted) return;
    setState(() {
      _all = all;
      _known = k;
      _rev = r;
    });
  }

  Future<void> _review(List<L0Item> items, int day) async {
    await openFull(context, (_) => L0ReviewScreen(day: day, items: items));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final all = _all, d = widget.day;
    if (all == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final nw = L0Data.newOf(all, d), prev = L0Data.reviewOf(all, d);
    return Scaffold(
      backgroundColor: AppColors.washi,
      appBar: AppBar(title: Text(trf('{0}일차', [d])), actions: const [KoReadingToggleAction()]),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)),
        children: [
          if (prev.isNotEmpty)
            Container(
              key: const ValueKey('l0-review-box'),
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: _greenBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: _green)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(tr('누적 복습'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.sumi))),
                  if (_rev.contains('$d')) const Icon(Icons.check_circle, color: _green, size: 20),
                ]),
                const SizedBox(height: 4),
                Text(L0Data.message(d), style: const TextStyle(fontSize: 13, color: AppColors.sumiLight, height: 1.45)),
                const SizedBox(height: 10),
                L0Meter(L0Data.rate(_known, prev)),
                const SizedBox(height: 10),
                FilledButton(
                  key: const ValueKey('l0-review-start'),
                  style: FilledButton.styleFrom(backgroundColor: _green, minimumSize: const Size.fromHeight(46)),
                  onPressed: () => _review(prev, d),
                  child: Text(trf('앞의 {0}문장 다시 말하기', [prev.length])),
                ),
              ]),
            ),
          Text(trf('새 문장 {0}', [nw.length]), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.sumi)),
          const SizedBox(height: 8),
          for (final x in nw) L0Card(item: x, known: _known.contains(x.id)),
          const SizedBox(height: 6),
          OutlinedButton(
            key: const ValueKey('l0-today-check'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            onPressed: () => _review(nw, 0),
            child: Text(tr('오늘 문장 말해 보기')),
          ),
        ],
      ),
    );
  }
}

/// 문장 한 칸 — 누르면 소리.
class L0Card extends StatelessWidget {
  final L0Item item;
  final bool known;
  const L0Card({super.key, required this.item, this.known = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: AppColors.washi,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => speakLine('l0', l0LineNo(item.id), item.es),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.es, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.sumi, height: 1.3)),
                    KoReadingText(item.rd, style: const TextStyle(fontSize: 12.5, color: AppColors.aiDeep)),
                    const SizedBox(height: 2),
                    Text(item.ko, style: const TextStyle(fontSize: 13.5, color: AppColors.sumiLight)),
                  ]),
                ),
                Icon(known ? Icons.check_circle : Icons.volume_up, color: known ? _green : AppColors.beni, size: 20),
              ]),
            ),
          ),
        ),
      );
}

/// 다시 말하기 — 뜻을 보고 스페인어로 말해 본 뒤 답을 연다. [day] 0 = 오늘 문장(누적 복습 기록 없음).
class L0ReviewScreen extends StatefulWidget {
  final int day;
  final List<L0Item> items;
  const L0ReviewScreen({super.key, required this.day, required this.items});
  @override
  State<L0ReviewScreen> createState() => _L0ReviewScreenState();
}

class _L0ReviewScreenState extends State<L0ReviewScreen> {
  late final List<L0Item> _q = [...widget.items]..shuffle();
  int _i = 0, _ok = 0;
  List<String> _cheer = const [];
  bool _open = false;

  String get _name => widget.day > 0 ? tr('누적 복습') : tr('오늘 문장');

  @override
  void dispose() {
    TtsService.instance.stop();
    super.dispose();
  }

  Future<void> _next(bool know) async {
    await L0Progress.setKnown(_q[_i].id, know);
    if (know) _ok++;
    final end = _i + 1 >= _q.length;
    if (end) {
      if (widget.day > 0) await L0Progress.markReviewed(widget.day);
      _cheer = await L0Cheer.record((_ok * 100 / _q.length).round());
    }
    if (!mounted) return;
    setState(() {
      _i++;
      _open = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = _i >= _q.length;
    return Scaffold(
      backgroundColor: AppColors.washi,
      appBar: AppBar(title: Text(done ? trf('{0} 끝', [_name]) : '$_name ${_i + 1} / ${_q.length}'), actions: const [KoReadingToggleAction()]),
      body: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset(context)),
        child: done ? _result() : _card(_q[_i]),
      ),
    );
  }

  Widget _result() {
    final pct = (_ok * 100 / _q.length).round();
    return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(trf('{0}문장 중 {1}문장을 말했어요', [_q.length, _ok]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.sumi)),
      const SizedBox(height: 14),
      L0Meter(pct),
      const SizedBox(height: 18),
      for (final c in _cheer) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(c, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: AppColors.sumi, height: 1.45))),
      const SizedBox(height: 18),
      FilledButton(
        key: const ValueKey('l0-review-close'),
        style: FilledButton.styleFrom(backgroundColor: _green, minimumSize: const Size.fromHeight(48)),
        onPressed: () => Navigator.of(context).pop(),
        child: Text(tr('닫기')),
      ),
    ]);
  }

  Widget _card(L0Item x) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('스페인어로 말해 보세요'), style: const TextStyle(fontSize: 13, color: AppColors.muted)),
        const SizedBox(height: 10),
        Expanded(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(x.ko, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.sumi, height: 1.4)),
              if (_open) ...[
                const SizedBox(height: 22),
                Text(x.es, key: const ValueKey('l0-answer'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.aiDeep, height: 1.3)),
                KoReadingText(x.rd, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.sumiLight)),
                IconButton(onPressed: () => speakLine('l0', l0LineNo(x.id), x.es), icon: const Icon(Icons.volume_up, color: AppColors.beni)),
              ],
            ]),
          ),
        ),
        if (!_open)
          FilledButton(
            key: const ValueKey('l0-open'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.ai, minimumSize: const Size.fromHeight(50)),
            onPressed: () {
              setState(() => _open = true);
              speakLine('l0', l0LineNo(x.id), x.es);
            },
            child: Text(tr('답 보기')),
          )
        else
          Row(children: [
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('l0-no'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                onPressed: () => _next(false),
                child: Text(tr('아직이에요')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                key: const ValueKey('l0-yes'),
                style: FilledButton.styleFrom(backgroundColor: _green, minimumSize: const Size.fromHeight(50)),
                onPressed: () => _next(true),
                child: Text(tr('말했어요')),
              ),
            ),
          ]),
      ]);
}
