// 회화 목록 맨 위 「★ 필수」 줄 한 장(토크버스 필수 회화, 12-14).
// 실행: flutter test integration_test/essential_shot_test.dart -d <UDID> — 출력의 SHOT: 줄에서 찍는다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spanish_universe/core/ui_lang.dart';
import 'package:spanish_universe/embed.dart';
import 'package:spanish_universe/screens/dialogue_screen.dart';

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

  testWidgets('essential shot', timeout: const Timeout(Duration(minutes: 5)), (t) async {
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
    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => const DialogueHomeScreen()));
    await wait(t, 5000);
    print('SHOT:50_필수회화_목록_ko');
    await wait(t, 2500);
    expect(find.textContaining('필수'), findsWidgets);
  });
}
