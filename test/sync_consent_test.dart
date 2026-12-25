import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/core/ui_lang.dart';
import 'package:spanish_universe/embed.dart';
import 'package:spanish_universe/screens/sync_screen.dart';
import 'package:spanish_universe/screens/ui_lang_select_screen.dart';
import 'package:spanish_universe/services/content_sync.dart';

/// 앱의 서버 주소를 이 시험의 로컬 서버로 돌린다.
class _ToLocal extends HttpOverrides {
  final int port;
  _ToLocal(this.port);
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client(super.createHttpClient(context), port);
}

class _Client implements HttpClient {
  final HttpClient real;
  final int port;
  _Client(this.real, this.port);
  @override
  Future<HttpClientRequest> getUrl(Uri url) => real.getUrl(Uri(scheme: 'http', host: '127.0.0.1', port: port, path: url.path, query: url.hasQuery ? url.query : null));
  @override
  void close({bool force = false}) => real.close(force: force);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// 그림·음성은 「지금 받기」를 누르기 전에는 받지 않고, 「나중에」 뒤에는 다시 묻지 않으며, 설정에서 이어 받는다(사용자 12-25). 통합 앱 방식으로 돈다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('나중에 = 안 받음·다시 안 물음 → 설정에서 받다 멈추고 바로 이어 받기', (t) async {
    t.view.physicalSize = const Size(320, 568); // 작은 화면에서도 넘치지 않는다
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Embed.embedded = true;
    addTearDown(() => Embed.embedded = false);
    final dir = Directory.systemTemp.createTempSync('es_consent');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);

    const words = 38;
    var files = 0, ver = 'a';
    var gate = Completer<void>();
    final server = (await t.runAsync(() => HttpServer.bind('127.0.0.1', 0)))!;
    await t.runAsync(() async => server.listen((r) async {
          final p = r.uri.path;
          try {
            if (p.endsWith('/scene/manifest')) {
              r.response.write(json.encode({'items': [{'episode': 'x', 'cut': 1, 'key_584': 'scene/es/x/cut1_584.webp?v=a', 'key_1168': 'scene/es/x/cut1.webp?v=a'}]}));
            } else if (p.endsWith('/audio/manifest')) {
              r.response.write(json.encode({'items': [for (final v in ['m', 'f']) {'episode': 'x', 'turn': 1, 'voice': v, 'key': 'audio/es/x/01_$v.mp4?v=a', 'ms': 1, 'text': ''}]}));
            } else if (p.endsWith('/manifest')) {
              r.response.write(json.encode({'items': [for (var i = 0; i < words; i++) {'key_512': 'words/$i.webp?v=$ver'}]}));
            } else {
              files++;
              await gate.future;
              r.response.write('x');
            }
            await r.response.close();
          } catch (_) {} // 앱이 끊은 연결
        }));
    final old = HttpOverrides.current;
    HttpOverrides.global = _ToLocal(server.port);
    addTearDown(() async {
      HttpOverrides.global = old;
      await t.runAsync(() => server.close(force: true));
      dir.deleteSync(recursive: true);
    });
    Future<void> settle([int ms = 300]) async {
      await t.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
    }

    Future<void> tap(String s) async {
      for (var i = 0; i < 30 && find.text(s).evaluate().isEmpty; i++) {
        await settle(100);
      }
      await t.ensureVisible(find.text(s));
      await t.runAsync(() => t.tap(find.text(s)));
      await settle();
    }

    final sync = ContentSync.instance;
    expect(await t.runAsync(sync.init), isTrue); // 처음 = 묻는다
    await t.pumpWidget(const MaterialApp(home: SyncScreen(next: Text('HOME'))));
    await settle();
    expect(find.text('그림 39장 · 소리 1개 · 약 1MB'), findsOneWidget);
    await tap('나중에');
    expect(find.text('HOME'), findsOneWidget);
    expect(files, 0, reason: '누르기 전에는 받지 않는다');
    expect(await t.runAsync(sync.init), isFalse, reason: '같은 판이면 다시 묻지 않는다');
    ver = 'b';
    expect(await t.runAsync(sync.init), isTrue, reason: '그림 판이 바뀌면 다시 묻는다');

    // 설정에서 열어 받다가 멈춘다
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(key: UniqueKey(), navigatorKey: nav, home: const Text('SET')));
    unawaited(nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const SyncScreen())));
    await tap('지금 받기');
    for (var i = 0; i < 30 && files < 6; i++) {
      await settle(100);
    }
    await settle();
    expect(files, 6); // 한 번에 여섯 개
    await t.ensureVisible(find.text('멈추기'));
    // 멈춘 직후 바로 다시 눌러도 새로 받는다
    await t.runAsync(() => t.tap(find.text('멈추기')));
    await t.pump();
    expect(find.text('지금 받기'), findsOneWidget);
    gate.complete();
    gate = Completer<void>()..complete();
    await t.runAsync(() => t.tap(find.text('지금 받기')));
    for (var i = 0; i < 30 && sync.missing > 0; i++) {
      await settle(200);
    }
    await settle();
    expect(sync.missing, 0);
    expect(find.text('그림과 소리를 모두 받았어요.'), findsOneWidget);
    expect(await t.runAsync(sync.init), isFalse);
    await tap('닫기');
    expect(find.text('SET'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('묻는 화면에서 뒤로 나가도 오류가 없다', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Text('SET')));
    unawaited(nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const SyncScreen(next: Text('HOME')))));
    await t.pumpAndSettle();
    nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(find.text('SET'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('첫 실행 차례 — 내려받기 묻기 → 화면 언어', (t) async {
    UiLang.chosen = false;
    SyncScreen.passed = false;
    addTearDown(() => SyncScreen.passed = false);
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(SpanishUniverseApp(startup: ValueNotifier<bool?>(true)));
    expect(find.byType(SyncScreen), findsOneWidget);
    expect(find.byType(UiLangSelectScreen), findsNothing);
    await t.ensureVisible(find.text('나중에'));
    await t.tap(find.text('나중에'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(UiLangSelectScreen), findsOneWidget);
  });

  test('내려받기 화면 문구는 화면 언어 20개에 모두 있고, 안내문 속 「나중에」는 단추 글자와 같다', () {
    final src = File('lib/screens/sync_screen.dart').readAsStringSync();
    final keys = {for (final m in RegExp(r"\btrf?\('([^']+)'").allMatches(src)) m[1]!};
    expect(keys.length, greaterThan(12));
    final files = Directory('assets/data/i18n').listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList();
    expect(files.length, 20);
    for (final f in files) {
      final s = (json.decode(f.readAsStringSync()) as Map)['s'] as Map;
      expect([for (final k in keys) if (s[k] == null) k], isEmpty, reason: f.path);
      expect(s['「나중에」를 고르면 받지 않고 앱을 엽니다. 프로필의 설정에서 언제든 받을 수 있어요.'], contains(s['나중에']), reason: f.path);
    }
  });
}
