import 'package:flutter_test/flutter_test.dart';
import 'package:spanish_universe/services/art_service.dart';
import 'package:spanish_universe/services/content_sync.dart';
import 'package:spanish_universe/services/learner_prefs.dart';

/// 장면 그림은 대화를 컷 수로 고르게 나눠 보인다(2026-12-26).
void main() {
  List<int> cuts(int total, int n) => [for (var t = 1; t <= total; t++) ArtService.cutNo(t, total, n)];

  test('대사를 컷 수로 고르게 나눈다', () {
    expect(cuts(8, 4), [1, 1, 2, 2, 3, 3, 4, 4]);
    expect(cuts(10, 4), [1, 1, 1, 2, 2, 3, 3, 3, 4, 4]);
    expect(cuts(12, 4), [1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4]);
    expect(cuts(14, 4), [1, 1, 1, 1, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4]);
    expect(cuts(16, 8), [for (var c = 1; c <= 8; c++) ...[c, c]]); // 컷이 줄 수의 반이면 두 줄에 한 컷 그대로
  });

  test('여자판은 여자판 컷 수로 세고, 빠진 컷은 가장 가까운 컷', () async {
    ContentSync.instance.sceneIndex = {
      'x': {1: 'm1', 2: 'm2', 3: 'm3', 4: 'm4'},
      'x_f': {1: 'f1', 2: 'f2'},
      'y': {1: 'y1', 4: 'y4'},
    };
    Future<String> at(String id, int t) async => (await ArtService.instance.sceneCut(id, t, total: 12))!.split('/').last;
    expect([for (var t = 1; t <= 12; t += 3) await at('x', t)], ['m1', 'm2', 'm3', 'm4']);
    expect(await at('y', 7), 'y4');
    LearnerPrefs.gender.value = 'female';
    addTearDown(() => LearnerPrefs.gender.value = 'male');
    expect([await at('x', 6), await at('x', 7), await at('y', 1)], ['f1', 'f2', 'y1']);
  });
}
