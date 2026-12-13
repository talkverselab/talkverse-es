import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/core/embed_env.dart';
import 'package:spanish_universe/screens/l0_course_screen.dart';

void main() {
  testWidgets('L0 첫 화면 — 지도·묶음 목록, 핀을 누르면 그 장소의 상황', (t) async {
    SharedPreferences.setMockInitialValues({pk('l0_days_v1'): ['1', '2']});
    t.view.physicalSize = const Size(390, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: L0CourseScreen()));
    for (var i = 0; i < 10; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
    }
    expect(find.byKey(const ValueKey('l0-map')), findsOneWidget);
    expect(find.byKey(const ValueKey('l0-pin-park')), findsOneWidget);
    expect(find.byKey(const ValueKey('l0-day-1')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('l0-pin-park')));
    await t.pumpAndSettle();
    expect(find.textContaining('공원'), findsWidgets);
  });
}
