// 로그인 화면 한 장(동의 문구·약관 링크 확인용, uk 12-10).
// 실행: SHOT_DISPLAYS=1 python3 tools/pane_shots.py <아이폰 UDID> <출력 폴더> integration_test/login_shot_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spanish_universe/core/ui_lang.dart';
import 'package:spanish_universe/embed.dart';
import 'package:spanish_universe/screens/login_screen.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  testWidgets('login shot', timeout: const Timeout(Duration(minutes: 5)), (t) async {
    await embedInit();
    await UiLang.set('ko');
    await t.pumpWidget(embedApp());
    await wait(t, 3000);
    for (final s in ['나중에', 'Later']) {
      final f = find.textContaining(s);
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.first, warnIfMissed: false);
        await wait(t, 2000);
      }
    }
    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
    await wait(t, 4000);
    print('SHOT:30_로그인_동의문구_ko');
    await wait(t, 2500);
    expect(find.textContaining('개인정보처리방침'), findsWidgets);
  });
}
