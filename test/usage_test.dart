import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spanish_universe/core/cliff.dart';
import 'package:spanish_universe/screens/sense_course_screen.dart';

void main() {
  test('화면 이름 — 절벽 L0~L3, 언어감각 S1~S10, 내부 키는 그대로', () {
    expect(['R1', 'R2', 'R3', 'R4', 'R5'].map(cliffLabel), ['L0', 'L0', 'L1', 'L2', 'L3']);
    expect(cliffLabel('C'), 'C');
    expect(regionOf(1), 'R1');
    expect(senseLabel('L10'), 'S10');
  });

  test('화면 목록 — ID 꼴·겹침 없음·무료/유료 경계', () {
    final j = json.decode(File('tool/usage_catalog.json').readAsStringSync()) as Map<String, dynamic>;
    final tier = {for (final p in (j['pages'] as List).cast<Map<String, dynamic>>()) p['page'] as String: p['tier']};
    expect(tier.length, (j['pages'] as List).length);
    expect(tier.keys.every(RegExp(r'^[\w./:#-]{1,120}$').hasMatch), isTrue);
    expect(tier['l1_meet_01'], 'free');
    expect(tier['l2_meet_01'], 'free'); // 2단계 앞 다섯 편은 무료(2026-12-03)
    expect(tier['r2_s10_love'], 'pro');
    expect((j['pages'] as List).where((p) => p['tier'] == 'free' && RegExp(r'^[rl]\d_').hasMatch(p['page'] as String)).length, 38);
    expect(tier['sense/L5-talk'], 'free');
    expect(tier['sense/L6-talk'], 'pro');
    expect(tier['l0/day1'], 'free');
  });
}
