import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/core/ui_lang.dart';
import 'package:spanish_universe/embed.dart';
import 'package:spanish_universe/screens/dialogue_screen.dart';
import 'package:spanish_universe/screens/l0_map.dart';
import 'package:spanish_universe/screens/ui_lang_select_screen.dart';
import 'package:spanish_universe/services/dialogue_service.dart';
import 'package:spanish_universe/services/script_sync.dart';

/// 대답이 영영 오지 않는 망.
class _DeadNet extends HttpOverrides {
  int asked = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) => _DeadClient(this);
}

class _DeadClient implements HttpClient {
  final _DeadNet net;
  _DeadClient(this.net);
  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    net.asked++;
    return Completer<HttpClientRequest>().future;
  }

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) => getUrl(url);
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// 켤 때 할 일(서버 원고·그림 목록·낱말 저장)이 끝나지 않아도 첫 화면은 바로 그려진다(uk 12-25).
void main() {
  test('서버 원고는 3초까지만 기다린다', () => expect(ScriptSync.startupWait, const Duration(seconds: 3)));

  testWidgets('시작 일이 끝나기 전에는 시작 화면, 끝나면 다음 화면', (t) async {
    UiLang.chosen = false; // 첫 실행
    final st = ValueNotifier<bool?>(null);
    await t.pumpWidget(SpanishUniverseApp(startup: st));
    expect(find.byType(StartingScreen), findsOneWidget);
    expect(find.text('Español'), findsOneWidget);
    expect(find.byType(UiLangSelectScreen), findsNothing);
    st.value = false;
    await t.pump();
    expect(find.byType(StartingScreen), findsNothing);
    expect(find.byType(UiLangSelectScreen), findsOneWidget);
  });

  // 원고 상태(ScriptSync)를 처음 읽는 시험이라 아래 둘보다 먼저 돈다
  testWidgets('통합 앱(embedded) — 망이 대답하지 않아도 embedInit 은 바로 돌아오고, 몇 초 뒤 앱이 열린다', (t) async {
    final dir = Directory.systemTemp.createTempSync('es_startup');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);
    // 통합 앱에서는 에셋이 packages/spanish_universe/ 아래에 있다
    final packed = <String>{};
    m.setMockMessageHandler('flutter/assets', (msg) async {
      final key = Uri.decodeFull(String.fromCharCodes(msg!.buffer.asUint8List(msg.offsetInBytes, msg.lengthInBytes)));
      const pre = 'packages/spanish_universe/';
      if (key.startsWith(pre)) packed.add(key.substring(pre.length));
      final f = File('build/unit_test_assets/${key.startsWith(pre) ? key.substring(pre.length) : key}');
      return f.existsSync() ? ByteData.sublistView(f.readAsBytesSync()) : null;
    });
    SharedPreferences.setMockInitialValues({});
    final net = _DeadNet(), before = HttpOverrides.current;
    HttpOverrides.global = net;
    addTearDown(() {
      Embed.embedded = false;
      HttpOverrides.global = before;
      m.setMockMessageHandler('flutter/assets', null);
      dir.deleteSync(recursive: true);
    });

    await t.runAsync(() async {
      final w = Stopwatch()..start();
      await embedInit(embedded: true);
      expect(w.elapsed, lessThan(const Duration(seconds: 3)));
    });
    await t.pumpWidget(embedApp(onSwitchLanguage: () {}));
    expect(Embed.embedded, isTrue);
    expect(find.byType(StartingScreen), findsOneWidget);

    final w = Stopwatch()..start();
    while (find.byType(StartingScreen).evaluate().isNotEmpty && w.elapsed < const Duration(seconds: 25)) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await t.pump();
    }
    expect(w.elapsed, lessThan(const Duration(seconds: 20))); // 그림 목록 6초가 가장 길다(시험 기계가 바쁠 때를 넉넉히)
    expect(find.byType(UiLangSelectScreen), findsOneWidget);
    expect(net.asked, greaterThanOrEqualTo(4)); // 원고 1 + 그림·음성 목록 3 을 함께 물었다
    expect(packed, contains('assets/data/script_rev.json'));
    expect(packed, contains('assets/data/freq/lang_es_top.csv')); // 낱말 저장도 돌았다
    expect(t.takeException(), isNull);
  });

  testWidgets('늦게 읽힌 원고가 열려 있는 편 목록에 바로 보인다', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(const MaterialApp(home: DialogueListScreen(region: 'R1', island: 'life')));
    expect(find.byType(ListTile), findsNothing);
    await t.runAsync(DialogueService.instance.ensureLoaded);
    DialogueService.instance.revision.value++;
    await t.pump();
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets('L0 동네 지도 그림 — 통합 앱에서는 패키지 경로로 읽는다', (t) async {
    addTearDown(() => Embed.embedded = false);
    for (final (on, want) in [(false, 'assets/images/map/l0_town.jpg'), (true, 'packages/spanish_universe/assets/images/map/l0_town.jpg')]) {
      Embed.embedded = on;
      await t.pumpWidget(MaterialApp(key: ValueKey(on), home: Scaffold(body: L0PlaceMap(places: const [], done: const {}, total: const {}, onTap: (_) {}))));
      expect((t.widget<Image>(find.byType(Image)).image as AssetImage).assetName, want);
    }
    expect(File('assets/images/map/l0_town.jpg').existsSync(), isTrue);
  });
}
