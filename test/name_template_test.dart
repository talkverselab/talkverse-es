import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/core/embed_env.dart';
import 'package:spanish_universe/core/l10n.dart';

/// 이름이 든 회화 문장({name})은 고른 화면 언어로 나온다 — 영어 뜻풀이의 틀이 먼저 맞아 영어로 나오던 것(12-26).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, String> templates(String code) => {
        for (final f in Directory('data/i18n/content_tr/$code').listSync().whereType<File>().where((f) => f.path.endsWith('.json')))
          for (final e in (json.decode(f.readAsStringSync()) as Map<String, dynamic>).entries)
            if (e.key.contains('{name}')) e.key: '${e.value}'
      };
  String bundle(Map<String, String> t) => json.encode({
        's': {},
        't': [for (final e in t.entries) [e.key.replaceAll('{name}', '{0}'), e.value.replaceAll('{name}', '{0}')]],
      });

  test('이름 틀 — 20개 언어 모두 그 언어로(영어 틀이 뜻풀이 묶음에 남아 있어도), 영어는 화면 문구 묶음의 틀로', () async {
    final dir = Directory.systemTemp.createTempSync('esname');
    addTearDown(() => dir.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);
    SharedPreferences.setMockInitialValues({});
    File file(String c) => File('${dir.path}/${pk('i18n_content')}_$c.json');
    final en = templates('en');
    expect(en, isNotEmpty);
    for (final (code, _, _) in UiLang.langs.skip(1)) {
      final mine = templates(code);
      expect(mine.length, en.length, reason: code);
      file('en').writeAsStringSync(code == 'en' ? '{"s":{},"t":[]}' : bundle(en));
      if (code != 'en') file(code).writeAsStringSync(bundle(mine));
      await UiLang.set(code);
      for (final e in mine.entries) {
        expect(UiLang.tr(e.key.replaceAll('{name}', 'Mina')), e.value.replaceAll('{name}', 'Mina'), reason: '$code ${e.key}');
      }
    }
  });
}
