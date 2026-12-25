import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/core/embed_env.dart';
import 'package:spanish_universe/core/l10n.dart';
import 'package:spanish_universe/services/dialogue_service.dart';
import 'package:spanish_universe/services/learner_prefs.dart';

/// 회화 화면에 나오는 글(제목·장면 설명·뜻·메모)과 언어감각 각주가 20개 화면 언어에서 한국어로 남지 않는다.
/// 이름을 넣은 경우·안 넣은 경우, 여성 학습자판까지 — 글을 이어 붙이거나 이름을 바꾼 뒤 번역을 찾으면 열쇠가 달라진다(12-26).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('회화·언어감각의 글이 모두 옮겨진다', () async {
    final dir = Directory.systemTemp.createTempSync('esdlg');
    addTearDown(() => dir.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);
    SharedPreferences.setMockInitialValues({});
    final eps = [
      for (final f in Directory('assets/data/dialogues').listSync(recursive: true).whereType<File>())
        if (RegExp(r'/R[0-5]/.+\.json$').hasMatch(f.path)) json.decode(f.readAsStringSync()) as Map<String, dynamic>
    ];
    final feet = <String>{};
    void walk(Object? o) {
      if (o is Map) {
        for (final e in o.entries) {
          if (e.key == 'footnotes' && e.value is List) feet.addAll((e.value as List).whereType<String>());
          walk(e.value);
        }
      } else if (o is List) {
        o.forEach(walk);
      }
    }
    for (final f in Directory('assets/data').listSync(recursive: true).whereType<File>()) {
      if (f.path.endsWith('.json') && !f.path.contains('/i18n/')) walk(json.decode(f.readAsStringSync()));
    }
    expect(eps.length, greaterThan(150));
    expect(feet, isNotEmpty);

    final han = RegExp('[가-힣]');
    final bad = <String>{};
    for (final (code, _, _) in UiLang.langs.skip(1)) {
      final s = <String, String>{};
      final t = <List<String>>[];
      for (final f in Directory('data/i18n/content_tr/$code').listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()..sort((a, b) => a.path.compareTo(b.path))) {
        (json.decode(f.readAsStringSync()) as Map<String, dynamic>).forEach((k, v) {
          if ('$v'.isEmpty) return;
          k.contains('{name}') ? t.add([k.replaceAll('{name}', '{0}'), '$v'.replaceAll('{name}', '{0}')]) : s[k] = '$v';
        });
      }
      // 영어 묶음을 남기면 빠진 번역이 영어로 채워져 드러나지 않는다
      for (final f in dir.listSync()) {
        f.deleteSync();
      }
      File('${dir.path}/${pk('i18n_content')}_$code.json').writeAsStringSync(json.encode({'s': s, 't': t}));
      await UiLang.set(code);
      void see(String where, String ko) {
        for (final x in [ko, '💬 $ko', '· $ko']) {
          if (han.hasMatch(tr(x))) bad.add('$code $where $x');
        }
      }
      for (final name in ['', 'Mina']) {
        LearnerPrefs.name.value = name;
        for (final e in eps) {
          for (final female in [false, true]) {
            final d = Dialogue.fromJson(e, female: female);
            see(d.id, d.title);
            see(d.id, d.sceneShown);
            for (final x in d.turns) {
              final k = LearnerPrefs.fill(x.ko, ko: true);
              if (han.hasMatch(tr(k))) bad.add('$code ${d.id} ${x.num} $k');
              if (han.hasMatch(tr(x.note))) bad.add('$code ${d.id} ${x.num} ${x.note}');
            }
          }
        }
      }
      for (final f in feet) {
        see('각주', f);
      }
    }
    LearnerPrefs.name.value = '';
    expect(bad, isEmpty, reason: '${bad.length}개');
  });
}
