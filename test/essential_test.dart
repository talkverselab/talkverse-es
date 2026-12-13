import 'package:flutter_test/flutter_test.dart';
import 'package:spanish_universe/services/dialogue_service.dart';

void main() {
  test('편 파일의 series 를 읽어 필수 편으로 본다(없으면 일반 편)', () {
    final base = {'id': 'tv_01', 'title': 't', 'turns': [{'num': 1, 'speaker': 'A', 'tl': 'Hola', 'ko': '안녕'}]};
    expect(Dialogue.fromJson({...base, 'series': '토크버스 필수 회화'}).essential, isTrue);
    expect(Dialogue.fromJson({...base}).essential, isFalse);
    expect(Dialogue.fromJson({...base, 'series': ' '}).essential, isFalse);
  });
}
