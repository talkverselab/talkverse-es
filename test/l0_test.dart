import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/screens/l0_course_screen.dart';

void main() {
  final all = L0Data.parse(File('assets/data/sentences/es_l0_sentences.json').readAsStringSync());

  test('문장 — 번호 겹침 없음, 독음·뜻 다 있음, 하루 20문장', () {
    expect(all.length, greaterThanOrEqualTo(200));
    expect({for (final x in all) x.id}.length, all.length);
    expect(all.every((x) => x.es.isNotEmpty && x.rd.isNotEmpty && x.ko.isNotEmpty), isTrue);
    expect(L0Data.newOf(all, 1).length, 20);
    expect(L0Data.reviewOf(all, 1), isEmpty);
    expect(L0Data.reviewOf(all, 3).length, 40);
    expect(L0Data.dayCount(all), (all.length / 20).ceil());
    expect(jsonEncode(L0Data.newOf(all, L0Data.dayCount(all)).length), isNot('0'));
  });

  test('칭찬 — 고지를 넘을 때만 달성률 칭찬, 며칠 만에 와도 칭찬', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await L0Cheer.record(15, now: DateTime(2026, 12, 2));
    expect(a.length, 2);
    final b = await L0Cheer.record(15, now: DateTime(2026, 12, 3));
    expect(b.length, 1);
    expect(b.single, contains('2'));
    expect((await L0Cheer.record(85, now: DateTime(2026, 12, 20))).length, 2);
  });

  testWidgets('다시 말하기 — 답 보기 → 말했어요 → 결과·기록', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('flutter_tts'), (_) async => 1); // 기기 음성 없음
    final items = all.take(2).toList();
    await t.pumpWidget(MaterialApp(home: L0ReviewScreen(day: 2, items: items)));
    for (var i = 0; i < 2; i++) {
      expect(find.byKey(const ValueKey('l0-answer')), findsNothing);
      await t.tap(find.byKey(const ValueKey('l0-open')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('l0-yes')));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump();
    }
    expect(find.text('100%'), findsOneWidget);
    expect(await L0Progress.known(), {items[0].id, items[1].id});
    expect(await L0Progress.reviewed(), {'2'});
  });
}
