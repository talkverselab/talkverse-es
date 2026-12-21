import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/core/embed_env.dart';
import 'package:spanish_universe/screens/l0_course_screen.dart';
import 'package:spanish_universe/screens/l0_map.dart';

void main() {
  final all = L0Data.parse(File('assets/data/sentences/es_l0_sentences.json').readAsStringSync());

  final table = L0Data.parseBundles(File('assets/data/sentences/es_l0_bundles.json').readAsStringSync());
  final places = L0Place.parse(File('assets/data/map_places.json').readAsStringSync());

  test('문장 — 번호 겹침 없음, 독음·뜻 다 있음', () {
    expect(all.length, greaterThanOrEqualTo(200));
    expect({for (final x in all) x.id}.length, all.length);
    expect(all.every((x) => x.es.isNotEmpty && x.rd.isNotEmpty && x.ko.isNotEmpty), isTrue);
  });

  test('상황 묶음 — 모든 문장이 꼭 한 번, 12문장 안팎, 장소는 지도에 있는 것', () {
    final ids = [for (final b in table) ...b.ids];
    expect(ids.length, all.length);
    expect(ids.toSet(), {for (final x in all) x.id});
    expect({for (final b in table) b.id}.length, table.length);
    expect(table.every((b) => b.ids.length >= 10 && b.ids.length <= 14 && b.title.isNotEmpty), isTrue);
    final placeIds = {for (final p in places) p.id};
    expect(placeIds.length, 10);
    expect(table.every((b) => placeIds.contains(b.place)), isTrue);
    expect(places.every((p) => p.x > 0 && p.x < 1 && p.y > 0 && p.y < 1), isTrue);

    final out = L0Data.arrange(all, table);
    expect(out.length, all.length);
    expect(L0Data.dayCount(out), table.length);
    expect(L0Data.newOf(out, 1).map((x) => x.id), table.first.ids);
    expect(L0Data.reviewOf(out, 1), isEmpty);
    expect(L0Data.reviewOf(out, 3).length, table[0].ids.length + table[1].ids.length);
    expect(L0Data.titleOf(2), table[1].title);
  });

  test('상황 묶음 — 표에 없는 새 문장은 맨 뒤 묶음에, 표가 없으면 12개씩', () {
    final extra = [...all, const L0Item('s999', 'Hola.', '올라.', '안녕.')];
    final out = L0Data.arrange(extra, table);
    expect(out.last.id, 's999');
    expect(L0Data.bundles.last.ids.last, 's999');
    L0Data.arrange(all, const []);
    expect(L0Data.dayCount(all), (all.length / 12).ceil());
    expect(L0Data.newOf(all, 1).length, 12);
  });

  test('기록 옮기기 — 옛 일차에서 본 문장이 든 묶음은 끝낸 묶음, 한 번만', () async {
    SharedPreferences.setMockInitialValues({pk('l0_days_v1'): ['1'], pk('l0_known_v1'): ['s003']});
    await L0Progress.migrate(all, table);
    final firstDay = {for (final x in all.take(20)) x.id};
    final want = {for (final b in table) if (b.ids.where(firstDay.contains).length * 2 >= b.ids.length) b.id};
    expect(want, contains(table.first.id));
    expect(await L0Progress.days(), want);
    expect(await L0Progress.reviewed(), want);
    expect(await L0Progress.known(), {'s003'}); // 아는 문장은 그대로
    // 두 번째로 불러도 다시 옮기지 않는다(그 사이 새로 본 묶음이 지워지지 않음)
    await L0Progress.markSeen('zz');
    await L0Progress.migrate(all, table);
    expect(await L0Progress.days(), {...want, 'zz'});
  });

  test('기록 옮기기 — 옛 누적 복습(3일차 = 앞 40문장)도 본 것으로', () async {
    SharedPreferences.setMockInitialValues({pk('l0_reviewed_v1'): ['3']});
    await L0Progress.migrate(all, table);
    final old = {for (final x in all.take(40)) x.id};
    expect(await L0Progress.days(), {for (final b in table) if (b.ids.where(old.contains).length * 2 >= b.ids.length) b.id});
  });

  test('기록 옮기기 — 옛 기록이 없으면 아무것도 적지 않음', () async {
    SharedPreferences.setMockInitialValues({});
    await L0Progress.migrate(all, table);
    expect(await L0Progress.days(), isEmpty);
  });


  for (final width in [360.0, 800.0]) {
    testWidgets('지도 — 핀 10개, 44pt 이상, 서로 겹치지 않음(너비 $width)', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = Size(width, 1600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: L0PlaceMap(places: places, done: const {}, total: {for (final p in places) p.id: 2}, onTap: (_) {}),
          ),
        ),
      ));
      await t.pump();
      final rects = [for (final p in places) t.getRect(find.byKey(ValueKey('l0-pin-${p.id}')))];
      for (final r in rects) {
        expect(r.width, greaterThanOrEqualTo(44));
        expect(r.height, greaterThanOrEqualTo(44));
      }
      for (var i = 0; i < rects.length; i++) {
        for (var j = i + 1; j < rects.length; j++) {
          expect(rects[i].overlaps(rects[j]), isFalse, reason: '${places[i].id} · ${places[j].id}');
        }
      }
    });
  }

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
    L0Data.arrange(all, table);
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
    expect(await L0Progress.reviewed(), {table[1].id}); // 둘째 묶음의 누적 복습
  });
}
