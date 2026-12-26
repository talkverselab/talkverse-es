import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:spanish_universe/data/db/app_database.dart';
import 'package:spanish_universe/services/dialogue_service.dart';
import 'package:spanish_universe/services/word_service.dart';
import 'package:spanish_universe/widgets/lemma_chips.dart';

/// 회화 낱말 칩 — 문장에 있는 낱말만, 기본형은 손으로 고친 것이 남아 있고, 뜻은 정확히 같은 낱말에서만(12-26).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final eps = [
    for (final f in Directory('assets/data/dialogues').listSync(recursive: true).whereType<File>())
      if (RegExp(r'/R[0-5]/.+\.json$').hasMatch(f.path)) json.decode(f.readAsStringSync()) as Map<String, dynamic>
  ];
  bool has(String w, String text) => RegExp('(?<![\\p{L}])${RegExp.escape(w)}(?![\\p{L}])', unicode: true, caseSensitive: false).hasMatch(text);

  test('칩의 낱말은 남성판·여성판 문장에 실제로 있고, 여성판에서 칩이 줄지 않는다', () {
    expect(eps.length, greaterThan(150));
    var chips = 0;
    for (final e in eps) {
      for (final t in (e['turns'] as List).cast<Map<String, dynamic>>()) {
        final raw = (t['lemmas'] as List?)?.length ?? 0;
        for (final female in [false, true]) {
          final turn = DialogueTurn.fromJson(t, female: female);
          expect(turn.lemmas.length, raw, reason: '${e['id']} ${t['num']} 여성판=$female ${turn.tl}');
          for (final l in turn.lemmas) {
            expect(has(l.surface, turn.tl), isTrue, reason: '${e['id']} ${t['num']} ${l.surface}');
            chips++;
          }
        }
      }
    }
    expect(chips, greaterThan(5000));
  });

  test('손으로 고친 기본형(data/lemma_fix.json)이 그대로다', () {
    final fix = json.decode(File('data/lemma_fix.json').readAsStringSync()) as Map<String, dynamic>;
    final byId = {for (final e in eps) e['id']: e};
    fix.forEach((k, v) {
      final [id, n] = k.split(':');
      final t = (byId[id]!['turns'] as List).cast<Map<String, dynamic>>().singleWhere((t) => '${t['num']}' == n);
      final got = {for (final l in t['lemmas'] as List) l[0]: l[1]};
      (v as Map).forEach((s, b) => expect(got[s], b, reason: '$k $s'));
    });
  });

  test('문장에 없는 칩은 보이지 않는다', () {
    final t = DialogueTurn.fromJson({'tl': 'Hola, tío.', 'tl_f': 'Hola, tía.', 'lemmas': [['Hola', 'hola', ''], ['tío', 'tío', '']]}, female: true);
    expect(t.lemmas.map((l) => l.surface), ['Hola']);
  });

  test('낱말 찾기 — 강세표가 다른 낱말로 잇지 않고, 대문자 지명도 찾는다', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final rows = const CsvToListConverter(eol: '\n').convert(File('assets/data/freq/lang_es_top.csv').readAsStringSync()).skip(1);
    await db.batch((b) => b.insertAll(db.words, [for (final r in rows) WordsCompanion.insert(rank: Value(r[0] as int), word: '${r[1]}', meaningKo: Value('${r[4]}'))]));
    final f = await WordService.instance.byLemmas(['áfrica', 'españa', 'tu', 'tú', 'si', 'sí', 'vestir', 'euros', 'repente', 'ja'], db: db);
    expect(f['áfrica']?.word, 'África');
    expect(f['españa']?.word, 'España');
    expect([f['tu']!.word, f['tú']!.word, f['si']!.word, f['sí']!.word], ['tu', 'tú', 'si', 'sí']);
    expect(f['vestir'], isNull);
    expect([f['euros']?.word, f['repente']?.word, f['ja']?.word], ['euro', 'de repente', 'ja']); // 바꾼 표제어·카드에서 숨긴 말도 칩에서 뜻이 나온다
  });

  test('짧은 뜻은 괄호 안에서 잘리지 않는다', () {
    expect(shortGloss('그 ~(가리키는 말, 남성)'), '그 ~(가리키는 말, 남성)');
    expect(shortGloss('삼촌, 아저씨/야, 친구(입말)'), '삼촌');
    expect(shortGloss('키우다(아이·동물), 기르다'), '키우다(아이·동물)');
  });

  // 「새 단어」는 회화 그림을 고를 때 쓴다 — 고쳐 쓴 문장에 없는 옛 낱말이 남으면 엉뚱한 그림이 붙는다.
  // 활용형까지 가리지는 못하므로, 앞 세 글자조차 문장·메모에 없는 낱말만 잡는다.
  test('새 단어는 그 줄의 문장이나 메모에 나온다', () {
    String plain(String s) {
      const a = 'áéíóúüñ', b = 'aeiouun';
      return s.toLowerCase().split('').map((c) => a.contains(c) ? b[a.indexOf(c)] : c).join();
    }
    const irregular = {'ser', 'ir', 'decir', 'haber', 'poder', 'querer', 'tener', 'hacer', 'dormirse', 'romperse'};
    final bad = <String>[];
    for (final e in eps) {
      for (final t in (e['turns'] as List).cast<Map<String, dynamic>>()) {
        final text = plain('${t['tl']} ${t['tl_f'] ?? ''} ${t['note'] ?? ''} ${t['lemmas'] ?? ''}');
        for (final w in ((t['new'] as List?) ?? const []).cast<String>()) {
          final p = plain(w.split(' ').first);
          if (!irregular.contains(w) && !text.contains(p.length > 3 ? p.substring(0, 3) : p)) bad.add('${e['id']} ${t['num']} $w');
        }
      }
    }
    expect(bad, isEmpty);
  });
}
