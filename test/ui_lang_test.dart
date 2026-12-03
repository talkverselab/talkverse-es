import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/core/l10n.dart';

/// 화면 언어: 21개(가르치는 말 es 는 빼고 vi) · 고르면 묶음에서 찾고 없으면 한국어 · 옛 설정 이어받기.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('목록 — 21개, 스페인어 없음, 한국어가 맨 앞', () {
    final codes = UiLang.langs.map((l) => l.$1).toList();
    expect(codes.length, 21);
    expect(codes.first, 'ko');
    expect(codes.contains('es'), isFalse);
    expect(codes.contains('vi'), isTrue);
    expect(codes.toSet().length, 21);
  });

  test('묶음 — 목록의 모든 언어에 파일이 있고, 자리표가 원문과 같고, 한글이 남지 않음', () {
    final src = (json.decode(File('data/i18n/ui_src.json').readAsStringSync())['s'] as List).cast<String>().toSet();
    final ph = RegExp(r'\{\d+\}');
    for (final (code, _, _) in UiLang.langs.skip(1)) {
      final f = File('assets/data/i18n/$code.json');
      expect(f.existsSync(), isTrue, reason: code);
      final s = (json.decode(f.readAsStringSync())['s'] as Map).cast<String, String>();
      expect(s.length, greaterThan(src.length * 0.9), reason: '$code 번역 수');
      for (final e in s.entries) {
        expect(src.contains(e.key), isTrue, reason: '$code ${e.key}');
        expect((ph.allMatches(e.value).map((m) => m[0]).toList()..sort()).join(), (ph.allMatches(e.key).map((m) => m[0]).toList()..sort()).join(), reason: '$code ${e.key}');
        if (e.key != '언어 / Language') expect(RegExp('[가-힣]').hasMatch(e.value), isFalse, reason: '$code ${e.key}');
      }
    }
  });

  test('옛 표시 언어 설정을 이어받고, tr·trf 가 고른 언어로 나온다', () async {
    SharedPreferences.setMockInitialValues({'app_lang': 'en'});
    await UiLang.init();
    expect(UiLang.chosen, isTrue);
    expect(UiLang.code, 'en');
    expect(tr('절벽 단어'), isNot('절벽 단어'));
    expect(trf('{0}문장 중 {1}문장을 말할 수 있어요', [200, 10]), 'You can say 10 of 200 sentences');
    expect(tr('사전에 없는 한국어 문장'), '사전에 없는 한국어 문장');
    await UiLang.set('ko');
    expect(tr('절벽 단어'), '절벽 단어');
  });
}
