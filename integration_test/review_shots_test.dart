// uk 심사 리뷰용 화면 찍기(2026-12-08 공지) — 화면마다 'SHOT:<이름>' 을 찍으면 tools/pane_shots.py 가 시뮬레이터 화면을 저장한다.
// 실행: python3 tools/pane_shots.py <아이폰 UDID> <출력 폴더> integration_test/review_shots_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spanish_universe/core/ui_lang.dart';
import 'package:spanish_universe/data/entitlement.dart';
import 'package:spanish_universe/embed.dart';
import 'package:spanish_universe/screens/alphabet_chart_screen.dart';
import 'package:spanish_universe/screens/curriculum_screen.dart';
import 'package:spanish_universe/screens/custom_script_screen.dart';
import 'package:spanish_universe/screens/dialogue_card_screen.dart';
import 'package:spanish_universe/screens/dialogue_screen.dart';
import 'package:spanish_universe/screens/l0_course_screen.dart';
import 'package:spanish_universe/screens/login_screen.dart';
import 'package:spanish_universe/screens/paywall_screen.dart';
import 'package:spanish_universe/screens/profile_screen.dart';
import 'package:spanish_universe/screens/sense_course_screen.dart';
import 'package:spanish_universe/screens/ui_lang_select_screen.dart';
import 'package:spanish_universe/screens/verb_screen.dart';
import 'package:spanish_universe/screens/word_freq_screen.dart';
import 'package:spanish_universe/screens/word_quiz_screen.dart';
import 'package:spanish_universe/services/dialogue_service.dart';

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
    // ignore: avoid_print
    print('SHOT:$name');
    await wait(t, 2500);
  }

  NavigatorState nav(WidgetTester t) => t.state<NavigatorState>(find.byType(Navigator).first);

  Future<void> open(WidgetTester t, Widget w, String name) async {
    nav(t).push(MaterialPageRoute(builder: (_) => w));
    await shot(t, name);
    nav(t).pop();
    await wait(t, 800);
  }

  Future<void> tab(WidgetTester t, String label, String name) async {
    final f = find.descendant(of: find.byType(NavigationBar), matching: find.text(label));
    if (f.evaluate().isNotEmpty) await t.tap(f.first);
    await shot(t, name);
  }

  testWidgets('review shots', timeout: const Timeout(Duration(minutes: 20)), (t) async {
    await embedInit();
    Entitlement.premiumOverride = false; // 무료 사용자 화면(잠긴 편 보이게)
    await t.pumpWidget(embedApp());
    await wait(t, 2000);
    Future<void> tapIf(Finder f) async {
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.first, warnIfMissed: false);
        await wait(t, 2500);
      }
    }

    // 그림 내려받기 안내가 뜨면 「나중에」로 넘긴다
    Future<void> skipGate() async {
      await tapIf(find.textContaining('나중에'));
      await tapIf(find.textContaining('Later'));
    }

    if (!UiLang.chosen) {
      await shot(t, '00_첫실행_화면언어고르기_ko');
      await tapIf(find.text('한국어'));
      await tapIf(find.textContaining('OK ·'));
    }
    await UiLang.set('ko');
    await wait(t, 3000);
    await skipGate();
    final ds = DialogueService.instance;
    await ds.ensureLoaded();
    final oldEp = ds.byId('r2_s01_love')!, newEp = ds.byId('l2_love_03')!;
    final locked = ds.all.firstWhere((d) => !d.free);

    // 유료 편은 이용권이 있는 상태로 내용을 찍고, 목록·잠긴 편·이용권 화면은 무료 상태로 찍는다
    Future<void> openPaid(Widget w, String name) async {
      Entitlement.premiumOverride = true;
      await open(t, w, name);
      Entitlement.premiumOverride = false;
    }

    Future<void> round(String L, {bool full = true}) async {
      await tab(t, L == 'ko' ? '배우기' : 'Learn', '01_첫화면_배우기_$L');
      if (full) {
        await tab(t, '복습', '02_탭_복습_$L');
        await tab(t, '탐색', '03_탭_탐색_$L');
        await tab(t, '프로필', '04_탭_프로필_$L');
        // 계정 칸(로그인·이용권·구매 복원)이 보이는 데까지 내린다
        for (var i = 0; i < 3; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -350), warnIfMissed: false);
          await wait(t, 600);
        }
        await shot(t, '04b_프로필_성과_$L');
        await open(t, const ProfileScreen(), '04c_프로필_계정_$L'); // 로그인·이용권·구매 복원 줄
        await tab(t, '배우기', '01b_배우기_$L');
        await open(t, const L0CourseScreen(), '05_L0_자주쓰는문장_$L');
        await open(t, const L0DayScreen(day: 1), '06_L0_1일차_$L');
        await open(t, const CurriculumScreen(), '07_커리큘럼_$L');
      }
      await open(t, const DialogueHomeScreen(), '08_회화목록_$L');
      if (full) await open(t, const DialogueListScreen(region: 'R2', island: 'love'), '09_회화목록_R2연애_$L');
      await openPaid(DialogueScreen(dialogue: oldEp), '10_회화_옛편_그림녹음_$L');
      await openPaid(DialogueScreen(dialogue: newEp), '11_회화_새편_1203_$L');
      if (full) await openPaid(DialogueCardScreen(dialogue: oldEp), '12_회화카드_$L');
      await open(t, const WordFreqScreen(), '13_낱말목록_$L');
      await open(t, const WordQuizScreen(), '14_낱말카드퀴즈_$L');
      if (full) {
        await open(t, const AlphabetChartScreen(), '15_글자와발음_$L');
        await open(t, const SenseCourseScreen(), '16_언어감각_$L');
        await open(t, const SenseLessonScreen(index: 0), '17_언어감각_1회_$L');
        await open(t, const VerbScreen(), '18_문법_동사활용_$L');
        await open(t, const CustomScriptScreen(), '19_앱전용_맞춤회화_$L');
        await open(t, const UiLangSelectScreen(), '20_화면언어고르기_$L');
      }
      PaywallScreen.show(nav(t).context);
      await shot(t, '21_이용권_$L');
      nav(t).pop();
      await wait(t, 800);
      await open(t, DialogueScreen(dialogue: locked), '22_잠긴편_$L');
      if (full) await open(t, const LoginScreen(), '23_로그인_$L');
    }

    await round('ko');
    await UiLang.set('en');
    await wait(t, 3000);
    await skipGate();
    await round('en', full: false);
    await UiLang.set('ko');
  });
}
