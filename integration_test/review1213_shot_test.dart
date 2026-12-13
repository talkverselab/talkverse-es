// 외부 리뷰 수정 확인 두 장(12-13): L0 동네 지도 · 이용권 창(닫기 X·풀어 쓴 혜택).
// 실행: SHOT_DISPLAYS=1 python3 tools/pane_shots.py <아이폰 UDID> <출력 폴더> integration_test/review1213_shot_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spanish_universe/core/ui_lang.dart';
import 'package:spanish_universe/embed.dart';
import 'package:spanish_universe/screens/l0_course_screen.dart';
import 'package:spanish_universe/screens/paywall_screen.dart';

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

  testWidgets('review 12-13 shots', timeout: const Timeout(Duration(minutes: 5)), (t) async {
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
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute(builder: (_) => const L0CourseScreen()));
    await wait(t, 5000);
    print('SHOT:40_L0_동네지도_ko');
    await wait(t, 2500);
    nav.pop();
    await wait(t, 1500);
    PaywallScreen.show(nav.context);
    await wait(t, 5000);
    print('SHOT:41_이용권창_닫기_ko');
    await wait(t, 2500);
    expect(find.byIcon(Icons.close), findsWidgets);
    Navigator.of(nav.context).pop();
    await wait(t, 1500);
    // 영어 화면에서 핀 이름표가 빈칸이 아닌지(uk 12-13 공지)
    await UiLang.set('en');
    await wait(t, 3000);
    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => const L0CourseScreen()));
    await wait(t, 5000);
    print('SHOT:42_L0_town_map_en');
    await wait(t, 2500);
    expect(find.text('Corner shop'), findsWidgets);
  });
}
