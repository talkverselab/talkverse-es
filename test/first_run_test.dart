import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/core/ui_lang.dart';
import 'package:spanish_universe/screens/ui_lang_select_screen.dart';

/// 첫 실행: 기기 언어와 같은 말(한국어 폰에서 한국어)을 골라도 다음 화면으로 넘어가야 한다.
/// 넘어가는 신호가 UiLang.notifier 값 변화뿐이면 값이 그대로라 멈춘다 — 이 앱은 onDone 으로 직접 넘긴다(embed.dart).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('한국어 상태에서 한국어를 골라도 홈으로 넘어간다', (t) async {
    UiLang.code = 'ko';
    UiLang.notifier.value = 'ko';
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => UiLangSelectScreen(
          onDone: () => Navigator.of(c).pushReplacement(MaterialPageRoute(builder: (_) => const Scaffold(body: Text('HOME')))),
        ),
      ),
    ));
    await t.tap(find.text('한국어'));
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.textContaining('OK ·'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(UiLangSelectScreen), findsNothing);
  });
}
