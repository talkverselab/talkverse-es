import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spanish_universe/screens/curriculum_screen.dart';
import 'package:spanish_universe/screens/dialogue_card_screen.dart';
import 'package:spanish_universe/screens/dialogue_screen.dart';
import 'package:spanish_universe/widgets/locked_view.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/data/entitlement.dart';
import 'package:spanish_universe/services/curriculum_plan.dart';
import 'package:spanish_universe/services/curriculum_service.dart';
import 'package:spanish_universe/services/dialogue_service.dart';

/// 잠금 경계(PAYWALL_SPEC §2·§5, 2026-12-03 개정): 1단계 절반 · 그 뒤 다섯 편씩 열림 · 이용권 있으면 모두 열림.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    CurriculumService.instance.plan = CurriculumPlan.forTest(fetch: (_) async => null); // 앱 안 커리큘럼 rev 2
    await CurriculumService.instance.ensureLoaded();
  });
  tearDown(() => Entitlement.premiumOverride = null);

  test('앱 안 커리큘럼은 rev 5(L1~L4 네 단계) — 1단계만 free, 언어감각 무료 S1~S5', () {
    final p = CurriculumService.instance.plan;
    expect(p.rev, 5);
    expect(CurriculumService.instance.stages.map((s) => s.free), [true, false, false, false]);
    expect(p.freeSenseLevels, 5);
  });

  test('이용권 없음: 1단계 절반 · 그 뒤 단계 다섯 편씩 열림(편 파일의 free 표시) · 언어감각 S5 까지 열림', () {
    Entitlement.premiumOverride = false;
    final ds = DialogueService.instance;
    expect(ds.hasFreeMarks, isTrue);
    final stages = CurriculumService.instance.stages;
    for (var i = 0; i < stages.length; i++) {
      final eps = stages[i].dialogueIds.map(ds.byId).whereType<Dialogue>().toList();
      final open = eps.where((d) => !Entitlement.dialogueLocked(d)).length;
      expect(open, i == 0 ? (eps.length + 1) ~/ 2 : 5, reason: '${i + 1}단계');
      expect(eps.any(Entitlement.dialogueLocked), isTrue, reason: '${i + 1}단계');
      expect(Entitlement.levelLocked(stages[i].key), isFalse); // 무료 편이 있는 단계는 들어갈 수 있다
    }
    expect(Entitlement.senseLevelLocked(4), isFalse);
    expect(Entitlement.senseLevelLocked(5), isTrue);
  });

  test('이용권 없음: 단계의 편은 열 수 있는 편만 — 고르기·완료·시험을 이 편들로 센다. 이용권이 있으면 전편', () {
    final svc = CurriculumService.instance;
    Entitlement.premiumOverride = false;
    expect(svc.levelList('1').length, 23);
    expect(svc.levelList('2').length, 5);
    expect(svc.levelList('1').any(Entitlement.dialogueLocked), isFalse);
    Entitlement.premiumOverride = true;
    expect(svc.levelList('1').length, 46);
  });

  testWidgets('잠긴 편은 여는 화면에서 막힌다 — 회화 화면·카드·커리큘럼 연습 어느 길로 들어가도 본문 대신 자물쇠 안내', (t) async {
    Entitlement.premiumOverride = false;
    final d = DialogueService.instance.all.firstWhere((d) => !d.free);
    for (final w in <Widget>[DialogueScreen(dialogue: d), DialogueCardScreen(dialogue: d), CurriculumPracticeScreen(dialogue: d)]) {
      await t.pumpWidget(MaterialApp(home: w));
      expect(find.byType(LockedView), findsOneWidget, reason: '${w.runtimeType}');
      await t.pumpWidget(const SizedBox());
    }
  });

  test('이용권 있음: 모두 열림', () {
    Entitlement.premiumOverride = true;
    expect(['1', '2', '4'].any(Entitlement.levelLocked), isFalse);
    final all = DialogueService.instance.list();
    expect(all.any(Entitlement.dialogueLocked), isFalse);
    expect(Entitlement.senseLevelLocked(9), isFalse);
  });
}
