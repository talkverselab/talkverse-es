import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter_test/flutter_test.dart';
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
    expect((json.decode(File('assets/data/version.json').readAsStringSync()) as Map)['db'], greaterThanOrEqualTo(6)); // 깔린 앱이 단어표를 다시 채우게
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
}
