import 'package:flutter_test/flutter_test.dart';
import 'package:spanish_universe/core/l10n.dart';
import 'package:spanish_universe/core/ui_lang.dart';

/// 영어 화면에서 1 은 단수(「1 episode」), 11·21 은 그대로 복수.
void main() {
  test('영어 단수', () {
    UiLang.code = 'en';
    expect(trf('{0} episodes', [1]), '1 episode');
    expect(trf('{0} episodes · {1} passed', [1, 0]), '1 episode · 0 passed');
    expect(trf('{0} episodes', [11]), '11 episodes');
    expect(trf('{0} episodes', [21]), '21 episodes');
    expect(trf('{0} episodes', [2]), '2 episodes');
    UiLang.code = 'ko';
  });
}
