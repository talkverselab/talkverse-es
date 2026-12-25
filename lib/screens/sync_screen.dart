import 'package:flutter/material.dart' hide Text;

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/tr_text.dart';
import '../services/content_sync.dart';
import '../services/learner_prefs.dart';
import '../widgets/spanish_decor.dart';

/// 그림·음성 내려받기 화면 — 먼저 개수·크기를 보여 주고 묻는다. 「지금 받기」를 누르기 전에는 받지 않는다.
/// 「나중에」·「멈추기」 = 정말 멈춘다. 같은 그림 판은 켤 때 다시 묻지 않고, 프로필 → 설정에서 이어 받는다(사용자 12-25).
/// [next] 가 있으면 켤 때 화면(끝나면 next 로), 없으면 설정에서 연 화면(끝나면 닫는다).
class SyncScreen extends StatefulWidget {
  final Widget? next;
  const SyncScreen({super.key, this.next});

  /// 이번 실행에서 이미 지나갔는지 — 화면 언어를 고르면 앱이 처음부터 다시 그려지는데, 그때 또 띄우지 않으려고(uk 12-10).
  static bool passed = false;

  /// 남은 개수·크기 한 줄(설정 줄과 묻는 화면이 같이 쓴다).
  static String summary() {
    final s = ContentSync.instance;
    if (!s.listed) return tr('아직 받지 않은 것을 이어 받아요');
    final r = s.remaining;
    return r.pics + r.sounds == 0 ? tr('그림과 소리를 모두 받았어요.') : trf('그림 {0}장 · 소리 {1}개 · 약 {2}MB', [r.pics, r.sounds, r.mb]);
  }

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

enum _Step { checking, offline, ask, loading, failed, done }

class _SyncScreenState extends State<SyncScreen> {
  final _sync = ContentSync.instance;
  bool _left = false;
  int _run = 0; // 멈춘 뒤 바로 다시 받을 때 앞의 받기가 끝난 것을 새 받기의 결과로 치지 않게
  late _Step _step = _fromSettings ? _Step.checking : _Step.ask;
  bool get _fromSettings => widget.next == null;

  @override
  void initState() {
    super.initState();
    if (_fromSettings) _check();
  }

  @override
  void dispose() {
    _sync.cancel(); // 뒤로 가기로 나가도 뒤에서 몰래 받지 않는다
    super.dispose();
  }

  Future<void> _check() async {
    if (_step != _Step.checking) setState(() => _step = _Step.checking);
    final ok = await _sync.check(female: LearnerPrefs.isFemale);
    if (!mounted) return;
    setState(() => _step = !ok ? _Step.offline : (_sync.missing == 0 ? _Step.done : _Step.ask));
  }

  Future<void> _start() async {
    final run = ++_run;
    setState(() => _step = _Step.loading);
    await _sync.download();
    if (!mounted || _left || run != _run || _step != _Step.loading) return;
    if (_sync.missing > 0) {
      setState(() => _step = _Step.failed);
    } else if (_fromSettings) {
      setState(() => _step = _Step.done);
    } else {
      _go();
    }
  }

  void _later() {
    _sync.later();
    _go();
  }

  /// 설정에서 받다가 멈춤 — 화면은 그대로 두고 남은 것을 다시 보인다.
  void _stop() {
    _sync.cancel();
    setState(() => _step = _Step.ask);
  }

  void _go() {
    if (_left) return;
    final next = widget.next;
    if (next == null) {
      // 넓은 화면의 오른쪽 칸에서는 닫을 곳이 없다 → 묻는 화면으로 돌아간다
      Navigator.of(context).canPop() ? Navigator.of(context).pop() : setState(() => _step = _Step.ask);
      return;
    }
    _left = true;
    SyncScreen.passed = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      pageBuilder: (_, _, _) => next,
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      transitionDuration: const Duration(milliseconds: 350),
    ));
  }

  Widget _text(String s, {double size = 13, FontWeight? w, Color color = AppColors.sumiLight}) =>
      Text(s, textAlign: TextAlign.center, style: TextStyle(fontSize: size, fontWeight: w, color: color, height: 1.5));

  Widget _main(String label, VoidCallback onTap) => FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(backgroundColor: AppColors.beni, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
        child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
      );

  Widget _sub(String label, VoidCallback onTap) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(foregroundColor: AppColors.sumi, side: const BorderSide(color: AppColors.line), minimumSize: const Size.fromHeight(46), shape: const StadiumBorder()),
        child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

  List<Widget> _body() {
    const gap = SizedBox(height: 10), wide = SizedBox(height: 22);
    final canClose = !_fromSettings || Navigator.of(context).canPop();
    return switch (_step) {
      _Step.checking => const [Center(child: CircularProgressIndicator(color: AppColors.beni))],
      _Step.offline => [
          _text(tr('목록을 불러오지 못했어요. 인터넷 연결을 확인해 주세요.')),
          wide,
          _main(tr('다시 시도'), _check),
        ],
      _Step.done => [
          _text(tr('그림과 소리를 모두 받았어요.')),
          if (canClose) ...[wide, _main(tr('닫기'), _go)],
        ],
      _Step.ask => [
          _text(tr('미리 받아 두면 그림과 소리가 기다림 없이 바로 나와요.')),
          const SizedBox(height: 14),
          _text(SyncScreen.summary(), size: 15, w: FontWeight.w800, color: AppColors.sumi),
          const SizedBox(height: 6),
          _text(tr('모바일 데이터를 쓰고 있다면 와이파이에서 받는 것이 좋아요.')),
          if (!_fromSettings) ...[
            const SizedBox(height: 6),
            _text(tr('「나중에」를 고르면 받지 않고 앱을 엽니다. 프로필의 설정에서 언제든 받을 수 있어요.'), size: 12.5),
          ],
          wide,
          _main(tr('지금 받기'), _start),
          if (canClose) ...[gap, _sub(tr('나중에'), _later)],
        ],
      _Step.loading => [
          ValueListenableBuilder<SyncProgress>(
            valueListenable: _sync.progress,
            builder: (_, p, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: p.total == 0 ? null : p.ratio, minHeight: 10, backgroundColor: AppColors.washiDeep, color: AppColors.beni),
              ),
              gap,
              _text('${p.done} / ${p.total}', size: 12, color: AppColors.muted),
            ]),
          ),
          wide,
          _fromSettings ? _sub(tr('멈추기'), _stop) : _sub(tr('멈추고 앱 먼저 열기'), _later),
        ],
      _Step.failed => [
          _text(trf('{0}개를 받지 못했어요.', [_sync.missing]), size: 14, w: FontWeight.w700, color: AppColors.sumi),
          wide,
          _main(tr('다시 시도'), _start),
          if (canClose) ...[gap, _sub(_fromSettings ? tr('닫기') : tr('그냥 열기'), _later)],
        ],
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.washi,
        appBar: _fromSettings ? AppBar(backgroundColor: AppColors.washi) : null,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (!_fromSettings) ...[
                    Center(child: GradText(tr('스페인어유니버스'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
                    const SizedBox(height: 28),
                  ],
                  _text(_step == _Step.loading ? tr('그림과 소리를 받는 중') : tr('그림과 소리 내려받기'), size: 18, w: FontWeight.w800, color: AppColors.sumi),
                  const SizedBox(height: 12),
                  ..._body(),
                ]),
              ),
            ),
          ),
        ),
      );
}
