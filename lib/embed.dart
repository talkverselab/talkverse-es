import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/display_feature_inset.dart';
import 'core/embed_env.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'data/account.dart';
import 'data/db/app_database.dart';
import 'data/db/seed_loader.dart';
import 'data/purchase.dart';
import 'screens/main_screen.dart';
import 'screens/sync_screen.dart';
import 'services/achievement_service.dart';
import 'services/audio_service.dart';
import 'services/dialogue_audio.dart';
import 'services/dialogue_service.dart';
import 'services/tts_service.dart';
import 'services/content_sync.dart';
import 'services/script_sync.dart';
import 'services/ko_reading.dart';
import 'services/learner_prefs.dart';
import 'services/usage.dart';
import 'screens/ui_lang_select_screen.dart';

export 'core/embed_env.dart' show Embed;

/// 통합 앱(Talkverse) 연결점 — EMBED_GUIDE.md(2026-11-09), ko·ja 와 같은 약속.
/// 단독 앱 `main()`: `await embedInit()` → `runApp(embedApp(onOrientation: …))`.
/// 통합 앱: `await embedInit(embedded: true)` → 이 언어 화면을 열 때 `embedApp(onSwitchLanguage: …)`.
late final AppDatabase appDb;
bool _inited = false;

/// 시작 일의 결과 — null 이면 아직 하는 중(시작 화면), 끝나면 그림 내려받기 화면을 띄울지.
final ValueNotifier<bool?> _startup = ValueNotifier(null);

/// 가격표 = ~/talkverse/PRICING.md(사용자 확정 2026-11-09, 평생은 11-28 올림) — 앱 할인가(30%)·앱 정가.
const plans = [
  Plan('lang_es_1m', 1, 3900, listKrw: 5500),
  Plan('lang_es_3m', 3, 9000, listKrw: 12900),
  Plan('lang_es_1y', 12, 19900, listKrw: 28500),
  Plan('lang_es_life', 0, 65000, listKrw: 92900),
  Plan('all_1y', 12, 79000, listKrw: 112900, bundle: true),
  Plan('all_life', 0, 329000, listKrw: 469000, bundle: true),
];

/// 초기화(화면 방향·runApp 제외). 여러 번 불러도 한 번만 한다. 오래 걸리는 일은 [_startupWork] 로 넘기고 바로 돌아온다.
Future<void> embedInit({bool embedded = false}) async {
  if (_inited) return;
  _inited = true;
  WidgetsFlutterBinding.ensureInitialized();
  Embed.embedded = embedded;
  // 준비 단계마다 실패해도 다음으로 넘어간다 — 시작 화면에서 멈추지 않게(외부 리뷰 12-13)
  Future<void> step(String name, Future<void> Function() f) async {
    try {
      await f();
    } catch (e, st) {
      debugPrint('embedInit $name: $e\n$st');
    }
  }

  if (!embedded) await step('migrate', migrateStorage); // 옛 이름은 단독 앱에만 있다
  appDb = AppDatabase();
  await step('koReading', KoReadingPrefs.load);
  await step('learner', LearnerPrefs.load);
  await step('achieve', AchievementService.instance.load);
  WidgetsBinding.instance.addObserver(_PauseAudio()); // 앱이 뒤로 가면 소리를 멈춘다(외부 리뷰 12-13)
  Account.load(); // Talkverse ID — 저장된 로그인 표시 + 뒤에서 토큰 갱신(기다리지 않음)
  Usage.init().ignore(); // 화면 열람 기록(환불 규정의 열람률) — 실패해도 앱에는 영향 없음
  Purchase.configure(Embed.code, plans);
  _startupWork(step).then((v) => _startup.value = v); // 기다리지 않는다 — 시작 화면을 먼저 그린다(uk 12-25)
}

/// 시간이 걸리는 시작 일(낱말 저장·서버 원고·그림 목록) — 시작 화면을 그린 뒤 함께 한다. 하나가 실패해도 앱은 열린다.
/// 돌려주는 값 = 그림 내려받기 화면을 띄울지.
Future<bool> _startupWork(Future<void> Function(String name, Future<void> Function() f) step) async {
  // 회화 원고는 켤 때마다 무조건 서버 판을 확인해 받는다 — 그림·음성 내려받기(선택·「나중에」)와 따로(일본어앱 114, 2026-11-18).
  // 느린 망에서는 startupWait 까지만 기다리고 앱을 연다(받기는 뒤에서 이어지고, 끝나면 회화 목록과 번역 묶음을 다시 읽는다).
  Future<void> script() async {
    final got = ScriptSync.instance.refresh();
    var late = false;
    await step('script', () => got.timeout(ScriptSync.startupWait, onTimeout: () => late = true));
    await step('uiLang', UiLang.init); // 화면 언어 묶음(서버 원고가 있으면 그것)
    if (late) {
      got.then((changed) async {
        if (!changed) return;
        await UiLang.reload();
        DialogueService.instance.revision.value++; // 새 번역으로 열려 있는 목록을 다시 그린다
      }).ignore();
    }
  }

  // 그림(장면 컷·단어 그림) 기기 내려받기: 버전이 다르면 로딩 화면에서 받고 시작(사용자 지시 2026-11-04)
  // 그림 목록 확인도 6초까지만 — 넘으면 묻지 않고 앱을 연다(다음 실행에 다시 확인)
  var sync = false;
  Future<void> art() async {
    final v = WidgetsBinding.instance.platformDispatcher.views.first;
    final wide = v.physicalSize.shortestSide / v.devicePixelRatio >= 600;
    sync = await ContentSync.instance.init(large: wide, female: LearnerPrefs.isFemale).timeout(const Duration(seconds: 6), onTimeout: () => false);
  }

  await Future.wait([step('seed', () => SeedLoader(appDb).seedIfNeeded()), script(), step('art', art)]);
  return sync;
}

/// runApp 에 넘기는 위젯. [onSwitchLanguage] 가 있으면 프로필 설정 맨 위에 「다른 언어 배우기」.
/// [onOrientation] = 단독 앱이 화면 방향을 다시 계산할 때(통합 앱은 넘기지 않는다).
Widget embedApp({VoidCallback? onSwitchLanguage, void Function(double shortest)? onOrientation}) {
  Embed.onSwitchLanguage = onSwitchLanguage;
  return SpanishUniverseApp(startup: _startup, onOrientation: onOrientation);
}

/// 옛 저장 이름(접두 없음) → `es_` 접두로 한 번 옮긴다(단독 앱만). 순서: DB 파일 → 키 → 그림 폴더.
/// DB 를 먼저 옮겨야, 실패했을 때 db_version 만 옮겨지고 새 DB 가 빈 채로 남는 일이 없다.
/// 학습자 이름·성별(learner_*)·표시 언어(app_lang)·로그인(보안 저장소 tv_*)은 언어 공통이라 그대로.
const migratedKeys = [
  'show_ko_reading_v2', 'memorized_words', 'achievements_v1', 'dialogue_last',
  'art_version_v1', 'art_scene_manifest_v1', 'art_manifest_es_v1', 'art_manifest_es_at', 'db_version',
  'iap_owned2', 'iap_owned', 'iap_pending',
];

Future<void> migrateStorage() async {
  final p = await SharedPreferences.getInstance();
  final done = pk('storage_migrated_v1');
  if (p.getBool(done) ?? false) return;
  // 1) DB 파일 — 옮기지 못하면 키도 그대로 두고 다음 실행에 다시 시도한다.
  try {
    final docs = (await getApplicationDocumentsDirectory()).path;
    for (final ext in ['', '-wal', '-shm']) {
      final old = File('$docs/$legacyDbName.sqlite$ext'), neu = File('$docs/$dbName.sqlite$ext');
      if (await old.exists() && !await neu.exists()) await old.rename(neu.path);
    }
  } catch (e) {
    debugPrint('migrateStorage db: $e');
    return;
  }
  // 2) 설정 키(memo:* 는 앞부분이 같은 것 전부)
  final keys = [...migratedKeys, ...p.getKeys().where((k) => k.startsWith('memo:'))];
  for (final k in keys) {
    final v = p.get(k);
    if (v == null || p.containsKey(pk(k))) continue;
    switch (v) {
      case String s: await p.setString(pk(k), s);
      case bool b: await p.setBool(pk(k), b);
      case int i: await p.setInt(pk(k), i);
      case double d: await p.setDouble(pk(k), d);
      case List l: await p.setStringList(pk(k), l.cast<String>());
    }
    await p.remove(k);
  }
  // 3) 그림 폴더 Support/art → Support/es/art (못 옮겨도 다시 받으면 되므로 계속)
  try {
    final sup = (await getApplicationSupportDirectory()).path;
    final art = Directory('$sup/art'), artn = Directory('$sup/${Embed.code}/art');
    if (await art.exists() && !await artn.exists()) {
      await artn.parent.create(recursive: true);
      await art.rename(artn.path);
    }
  } catch (e) {
    debugPrint('migrateStorage art: $e');
  }
  await p.setBool(done, true);
}

class SpanishUniverseApp extends StatelessWidget {
  /// 시작 일의 결과(null = 하는 중 → 시작 화면, true = 그림 내려받기 화면부터).
  final ValueListenable<bool?> startup;
  final void Function(double shortest)? onOrientation;
  const SpanishUniverseApp({super.key, required this.startup, this.onOrientation});


  @override
  Widget build(BuildContext context) {
    // 표시 언어가 바뀌면 key 가 바뀌어 앱 전체가 새로 그려진다 (홈으로 돌아감).
    return ValueListenableBuilder<String>(
      valueListenable: UiLang.notifier,
      builder: (context, lang, _) => MaterialApp(
        key: ValueKey(lang),
        title: tr('스페인어유니버스'),
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.light,
        // 아이폰 Dynamic Type·갤럭시 글자 크기 설정이 커도 타일이 깨지지 않게 1.2배까지만
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          if (onOrientation != null) WidgetsBinding.instance.addPostFrameCallback((_) => onOrientation!(mq.size.shortestSide));
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2)),
            // 두 화면 기기(듀오) 가림·좌우 시스템 여백 — 모든 화면 공통(외부 리뷰 12-13)
            child: DisplayFeatureInset(child: child ?? const SizedBox.shrink()),
          );
        },
        // 시작 일이 끝날 때까지는 시작 화면. 그다음은 _first.
        home: ValueListenableBuilder<bool?>(valueListenable: startup, builder: (_, done, _) => done == null ? const StartingScreen() : _first()),
      ),
    );
  }

  /// 첫 실행 차례 = 내려받기 묻기 → 화면 언어 → 홈(전 언어 통일, uk 12-08). 언어를 고르면 앱이 다시 그려지므로 한 번 지난 내려받기는 건너뛴다.
  Widget _first() {
    final Widget after = UiLang.chosen
        ? const MainScreen()
        : Builder(builder: (c) => UiLangSelectScreen(onDone: () => Navigator.of(c).pushReplacement(MaterialPageRoute(builder: (_) => const MainScreen()))));
    return (startup.value ?? false) && !SyncScreen.passed ? SyncScreen(next: after) : after;
  }
}

/// 시작 일을 하는 동안 바로 보이는 화면. 화면 언어를 아직 모르므로 글자는 언어 이름(스페인어)만.
class StartingScreen extends StatelessWidget {
  const StartingScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: AppColors.cal,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Español', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: AppColors.tinta)),
            SizedBox(height: 24),
            SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.gualdaDeep)),
          ]),
        ),
      );
}

/// 앱이 뒤로 가면(홈 단추·전화·화면 끔) 재생 중인 회화 음성·효과음·기기 음성을 멈춘다(영상은 플레이어가 스스로 멈춤).
class _PauseAudio with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused && state != AppLifecycleState.hidden) return;
    try {
      TtsService.instance.stop();
      DialogueAudio.instance.stop();
      AudioService.instance.stop();
    } catch (_) {}
  }
}
