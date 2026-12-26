import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spanish_universe/core/word_filter.dart';
import 'package:spanish_universe/services/art_service.dart';

/// 단어표에 사람 이름이 낱말로 다시 들어오지 않게(uk 12-25). 고유명사는 나라·도시·천체만, 첫 글자는 대문자.
void main() {
  test('단어표 — 고유명사는 정한 것만, 대문자로', () {
    const places = {
      'España', 'Madrid', 'París', 'Francia', 'México', 'Europa', 'Barcelona', 'Londres', 'Israel', 'Alemania', 'África', //
      'Castilla', 'Italia', 'Berlín', 'Inglaterra', 'India', 'Cuba', 'Copenhague', 'Suecia', 'Marte', 'Rusia',
    };
    final rows = const CsvToListConverter(eol: '\n').convert(File('assets/data/freq/lang_es_top.csv').readAsStringSync()).skip(1).toList();
    expect({for (final r in rows) if (r[2] == 'propn') r[1]}, places);
    final words = {for (final r in rows) '${r[1]}'.toLowerCase()};
    expect(words.intersection({'john', 'santi', 'simón', 'álvaro', 'maría', 'antonio', 'fidel'}), isEmpty);
    expect((json.decode(File('assets/data/version.json').readAsStringSync()) as Map)['db'], greaterThanOrEqualTo(10)); // 깔린 앱이 단어표를 다시 채우게
  });

  test('단어표 — 다른 언어 낱말·틀린 철자는 없고, 뜻은 20개 언어 번역이 모두 있다', () {
    final rows = const CsvToListConverter(eol: '\n').convert(File('assets/data/freq/lang_es_top.csv').readAsStringSync()).skip(1).toList();
    expect({for (final r in rows) r[1]}.intersection({'to', 'the', 'you', 'and', 'in', 'of', 'mm', 'co', 'aqui', 'asi', 'ahi', 'vera'}), isEmpty);
    final langs = Directory('data/i18n/content_tr').listSync().whereType<Directory>().toList();
    expect(langs.length, 20);
    for (final d in langs) {
      final tr = <String, dynamic>{for (final f in d.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) ...json.decode(f.readAsStringSync()) as Map<String, dynamic>};
      expect([for (final r in rows) if ('${tr[r[4]] ?? ''}'.isEmpty) r[1]], isEmpty, reason: d.path);
    }
  });

  test('낱말 그림 — 대문자로 적은 지명도 찾고, 그림이 없는 낱말에 순위가 같은 다른 그림을 붙이지 않는다', () async {
    final art = ArtService.instance
      ..setForTest(json.encode({
        'base': 'https://x/art/',
        'items': [
          {'word': 'paella', 'rank': 1, 'key_512': 'p.webp'},
          {'word': 'parís', 'rank': 9, 'key_512': 'q.webp'},
        ],
      }));
    expect(await art.urlFor('París'), 'https://x/art/q.webp');
    expect(await art.urlFor('el'), isNull);
  });

  test('단어표 — 바꾼 표제어는 새 말만 있고, 카드에서 숨긴 말은 표에 남아 회화에서 뜻이 나온다', () async {
    final rows = const CsvToListConverter(eol: '\n').convert(File('assets/data/freq/lang_es_top.csv').readAsStringSync()).skip(1).toList();
    final words = {for (final r in rows) '${r[1]}'};
    expect(words.intersection(kRenamedWords.keys.toSet()), isEmpty);
    expect(words.containsAll(kRenamedWords.values), isTrue);
    expect(words.containsAll(kCardHiddenWords), isTrue);
    expect(kCardHiddenWords.any(isBlockedWord), isFalse);
    final art = ArtService.instance
      ..setForTest(json.encode({
        'base': 'https://x/art/',
        'items': [
          {'word': 'dólares', 'rank': 839, 'key_512': 'd.webp'},
        ],
      }));
    expect(await art.urlFor('dólar'), 'https://x/art/d.webp');
  });
}
