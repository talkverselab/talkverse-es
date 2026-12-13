import 'package:flutter/material.dart' hide Text;

import '../core/l10n.dart';
import '../core/theme.dart';
import '../services/content_sync.dart';
import '../widgets/spanish_decor.dart';
import '../core/tr_text.dart';

/// 시작 화면 — 그림(장면 컷·단어 그림) 크기를 먼저 보여 주고 「지금 받기 / 나중에」를 묻는다.
/// 받는 동안 진행률, 끝나면 홈. 못 받은 파일이 있으면 개수를 알리고 다시 시도·그냥 열기.
/// 「나중에」는 받기를 정말 멈추고 앱을 연다(외부 리뷰 12-13 — 묻지 않고 받고, 나중에도 뒤에서 계속 받았다).
/// 그림이 없는 동안 화면은 네트워크 그림·자리표로 그린다. 다음에 켤 때 다시 묻는다.
class SyncScreen extends StatefulWidget {
  final Widget next;
  const SyncScreen({super.key, required this.next});

  /// 이번 실행에서 이미 지나갔는지.
  static bool passed = false;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  // 화면 언어를 바꾸면 MaterialApp 이 새로 그려진다 — 한 번 지나간 내려받기 화면은 다시 내지 않는다(uk 12-10).

  bool _left = false;
  bool _started = false;
  int _failed = 0; // 받기가 끝났는데 못 받은 파일 수

  void _start() {
    setState(() {
      _started = true;
      _failed = 0;
    });
    ContentSync.instance.download().then((_) {
      if (!mounted || _left) return;
      final miss = ContentSync.instance.missing;
      if (miss == 0) {
        _go();
      } else {
        setState(() => _failed = miss);
      }
    });
  }

  void _later() {
    ContentSync.instance.cancel(); // 정말 멈춘다
    _go();
  }

  void _go() {
    _left = true;
    SyncScreen.passed = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      pageBuilder: (_, _, _) => widget.next,
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      transitionDuration: const Duration(milliseconds: 350),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final (n, mb) = ContentSync.instance.estimate;
    return Scaffold(
      backgroundColor: AppColors.washi,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: ValueListenableBuilder<SyncProgress>(
                valueListenable: ContentSync.instance.progress,
                builder: (context, p, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: GradText(tr('스페인어유니버스'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
                  const SizedBox(height: 28),
                  Text(tr('그림 준비 중'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.sumi)),
                  const SizedBox(height: 8),
                  Text(tr('처음 한 번만 그림을 내려받습니다. 다음부터는 바로 열립니다.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.sumiLight, height: 1.5)),
                  const SizedBox(height: 22),
                  if (!_started) ...[
                    Text(trf('그림 {0}장 · 약 {1}MB', [n, mb]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.sumi)),
                    const SizedBox(height: 6),
                    Text(tr('모바일 데이터를 쓰고 있다면 와이파이에서 받는 것이 좋아요.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.sumiLight, height: 1.4)),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _start,
                      style: FilledButton.styleFrom(backgroundColor: AppColors.beni, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
                      child: Text(tr('지금 받기'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: _later,
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.sumi, side: const BorderSide(color: AppColors.line), shape: const StadiumBorder()),
                      child: Text(tr('나중에 — 그림 없이 먼저 열기'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ] else if (_failed > 0) ...[
                    Text(trf('그림 {0}장을 받지 못했어요. 인터넷 연결을 확인해 주세요.', [_failed]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.sumi, height: 1.45)),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _start,
                      style: FilledButton.styleFrom(backgroundColor: AppColors.beni, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
                      child: Text(tr('다시 시도'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: _go,
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.sumi, side: const BorderSide(color: AppColors.line), shape: const StadiumBorder()),
                      child: Text(tr('그냥 열기'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ] else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: p.total == 0 ? null : p.ratio, minHeight: 10, backgroundColor: AppColors.washiDeep, color: AppColors.beni),
                  ),
                  const SizedBox(height: 10),
                  Text('${p.done} / ${p.total}   ·   ${trf('그림 {0}장 · 약 {1}MB', [n, mb])}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  const SizedBox(height: 28),
                  OutlinedButton(
                    onPressed: _later,
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.sumi, side: const BorderSide(color: AppColors.line), shape: const StadiumBorder()),
                    child: Text(tr('멈추고 앱 먼저 열기'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
