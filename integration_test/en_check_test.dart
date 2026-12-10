// 영어 화면 네 곳 확인(uk 12-10 EN_SCREEN_CHECK): 언어감각·동사 활용·커리큘럼·글자와 발음.
// 실행: SHOT_DISPLAYS=1 python3 tools/pane_shots.py <아이폰 UDID> <출력 폴더> integration_test/en_check_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spanish_universe/core/ui_lang.dart';
import 'package:spanish_universe/data/entitlement.dart';
import 'package:spanish_universe/embed.dart';
import 'package:spanish_universe/screens/alphabet_chart_screen.dart';
import 'package:spanish_universe/screens/curriculum_screen.dart';
import 'package:spanish_universe/screens/sense_course_screen.dart';
import 'package:spanish_universe/screens/verb_screen.dart';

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

  Future<void> shot(WidgetTester t, String name) async {
    await wait(t, 2500);
    print('SHOT:$name');
    await wait(t, 2500);
  }

  Future<void> drag(WidgetTester t) async {
    final s = find.byType(Scrollable);
    if (s.evaluate().isNotEmpty) await t.drag(s.last, const Offset(0, -500), warnIfMissed: false);
    await wait(t, 1200);
  }

  testWidgets('en check', timeout: const Timeout(Duration(minutes: 10)), (t) async {
    await embedInit();
    await UiLang.set('en');
    Entitlement.premiumOverride = true; // 잠긴 회차도 본문까지 보이게
    await t.pumpWidget(embedApp());
    await wait(t, 3000);
    for (final s in ['Later', '나중에']) {
      final f = find.textContaining(s);
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.first, warnIfMissed: false);
        await wait(t, 2000);
      }
    }
    NavigatorState nav() => t.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> push(Widget w) async {
      nav().push(MaterialPageRoute(builder: (_) => w));
      await wait(t, 2500);
    }

    Future<void> popAll() async {
      nav().popUntil((r) => r.isFirst);
      await wait(t, 1000);
    }

    // 1 언어감각: 목록 + 회차 본문
    await push(const SenseCourseScreen());
    await shot(t, 'en1_언어감각_목록');
    await drag(t);
    await shot(t, 'en2_언어감각_목록_아래');
    await popAll();
    await push(const SenseLessonScreen(index: 0));
    await shot(t, 'en3_언어감각_1회');
    await drag(t);
    await shot(t, 'en4_언어감각_1회_아래');
    await popAll();
    // 2 동사 활용
    await push(const VerbScreen());
    await shot(t, 'en5_동사활용');
    await popAll();
    // 3 커리큘럼
    await push(const CurriculumScreen());
    await shot(t, 'en6_커리큘럼');
    await drag(t);
    await shot(t, 'en7_커리큘럼_아래');
    await popAll();
    // 4 글자와 발음: 표 + 한 글자 설명
    await push(const AlphabetChartScreen());
    await shot(t, 'en8_글자표');
    final cell = find.text('A a');
    if (cell.evaluate().isNotEmpty) {
      await t.tap(cell.first, warnIfMissed: false);
      await shot(t, 'en9_글자_발음설명');
    }
  });
}
