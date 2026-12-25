import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/embed_env.dart';

/// 그림(장면 컷·단어 그림) 기기 내려받기 + 버전 관리 — 사용자 지시 2026-11-04
/// "앱 시작할 때 로딩하면서 다운로드 받고, 업데이트 번호가 다르면 갱신".
///
/// - 시작 때 매니페스트 둘(단어 그림 `/art/es/manifest`, 장면 컷 `/art/es/scene/manifest`)을 받아
///   기기에 맞는 크기(폰 584·512, 태블릿 1168·512)의 파일 목록을 만들고, 그 목록의 `?v=` 해시로 **그림 버전**을 계산한다.
/// - 저장된 버전과 다르면(처음 설치 포함) 로딩 화면(`SyncScreen`)에서 바뀐 파일만 내려받는다(같은 `?v=` 는 건너뜀).
///   「지금 받기」를 누른 뒤에만 받는다. 「나중에」 = 받지 않는다(받던 중이면 멈춘다) — 같은 버전은 켤 때 다시 묻지 않고
///   프로필 → 설정에서 이어 받는다(사용자 12-25). 아직 없는 그림·음성은 볼 때 네트워크로 나온다.
/// - 파일은 앱 지원 폴더 `es/art/<키>` 에 두고, 색인 `es/art/index.json`(키 → v) 으로 관리한다(2026-11-09 통합 앱 대비 언어 폴더).
/// - 그림을 그리는 쪽은 `artProvider(url)` 로 — 기기에 있으면 파일, 없으면 네트워크.
/// - 회화·단어 DB 버전은 번들 `assets/data/version.json` 의 `db` 번호(SeedLoader 가 비교).
class SyncProgress {
  final String phase; // idle | manifest | download | done | offline
  final int done, total;
  final bool running;
  const SyncProgress(this.phase, this.done, this.total, this.running);
  double get ratio => total == 0 ? 0 : done / total;
}

/// 회화 턴 음성 한 줄(서버 `/art/es/audio/manifest` 의 item).
class AudioLine {
  final String key; // base 뒤 경로(?v= 포함)
  final int ms;
  final String text;
  const AudioLine(this.key, this.ms, this.text);
}

class ContentSync {
  ContentSync._();
  static final ContentSync instance = ContentSync._();

  static const wordsManifestUrl = 'https://auth.talkverse.uk/art/es/manifest';
  static const sceneManifestUrl = 'https://auth.talkverse.uk/art/es/scene/manifest';
  /// 회화 음성(2026-11-23): items[{episode,turn,voice(m·f = 학습자 성별판),key,ms,text}], 파일 = base+key(mp4). 재생은 `DialogueAudio`.
  static const audioManifestUrl = 'https://auth.talkverse.uk/art/es/audio/manifest';
  static final _prefVersion = pk('art_version_v1');
  static final _prefScene = pk('art_scene_manifest_v1');
  static final _prefLater = pk('art_later_v1'); // 「나중에」를 누른 버전
  static const _concurrency = 6;

  final ValueNotifier<SyncProgress> progress = ValueNotifier(const SyncProgress('idle', 0, 0, false));
  Directory? _dir;
  final Map<String, String> _index = {}; // 키(?v 뺀 것) → v
  final Map<String, String> _wanted = {}; // 키 → v (이번 버전 목록)
  String _base = 'https://auth.talkverse.uk/art';
  String? _wantedVersion;
  bool _large = false;
  bool _cancel = false;
  Map<String, Map<int, String>> sceneIndex = {}; // 편id → {컷 → 키(?v 포함)} — ArtService 가 네트워크 전에 본다
  Map<String, Map<int, Map<String, AudioLine>>> audioIndex = {}; // 편id → {턴 → {m|f → 음성}}
  String? _audioBody; // 마지막으로 받은(또는 저장된) 음성 매니페스트
  bool _female = false;
  String get base => _base;

  /// 시작 때 한 번. 색인을 읽고 매니페스트를 받아 "받을 게 있는지"를 돌려준다(오프라인이면 false).
  Future<bool> init({bool large = false, bool female = false}) async {
    _large = large;
    _female = female;
    try {
      _dir = Directory('${await esDataDir()}/art'); // 이 언어 전용 기기 폴더 ApplicationSupport/es/
      if (!await _dir!.exists()) await _dir!.create(recursive: true);
      final f = File('${_dir!.path}/index.json');
      if (await f.exists()) _index.addAll((json.decode(await f.readAsString()) as Map).cast<String, String>());
      final af = File('${_dir!.path}/manifest_audio.json');
      if (await af.exists()) _applyAudio(_audioBody = await af.readAsString());
    } catch (e) {
      debugPrint('ContentSync: 색인 읽기 실패 $e');
    }
    final prefs = await SharedPreferences.getInstance();
    // 저장된 장면 매니페스트가 있으면 먼저 색인으로(오프라인 대비)
    final cachedScene = prefs.getString(_prefScene);
    if (cachedScene != null) _applyScene(cachedScene);
    progress.value = const SyncProgress('manifest', 0, 0, true);
    final ok = await _fetchManifests(prefs);
    if (!ok) {
      progress.value = const SyncProgress('offline', 0, 0, false);
      return false;
    }
    final missing = _wanted.entries.where((e) => _index[e.key] != e.value).length;
    final stored = prefs.getString(_prefVersion);
    final need = missing > 0 && stored != _wantedVersion && prefs.getString(_prefLater) != _wantedVersion;
    progress.value = SyncProgress(missing > 0 ? 'download' : 'done', _wanted.length - missing, _wanted.length, false);
    if (missing == 0 && stored != _wantedVersion) await prefs.setString(_prefVersion, _wantedVersion!);
    return need;
  }

  /// 목록을 받아 두었나(없으면 남은 것이 몇 개인지 모른다).
  bool get listed => _wantedVersion != null;

  /// 설정에서 열 때 — 목록을 새로 받아 남은 것을 센다(파일은 받지 않는다). 목록을 못 받으면 false.
  Future<bool> check({bool? female}) async {
    if (_running != null) return true;
    if (female != null) _female = female;
    final ok = _dir != null && await _fetchManifests(await SharedPreferences.getInstance());
    final n = missing;
    progress.value = SyncProgress(!ok ? 'offline' : n > 0 ? 'download' : 'done', _wanted.length - n, _wanted.length, false);
    return ok;
  }

  /// 「나중에」 — 받던 것을 바로 멈추고, 이 버전은 켤 때 다시 묻지 않는다.
  Future<void> later() async {
    cancel();
    final v = _wantedVersion;
    if (v != null) await (await SharedPreferences.getInstance()).setString(_prefLater, v);
  }

  Future<bool> _fetchManifests(SharedPreferences prefs) async {
    try {
      // 셋을 함께 받는다(차례로 받으면 그만큼 시작이 늦다)
      final audio = _get(audioManifestUrl).then<String?>((v) => v, onError: (Object _) => null);
      final (w, s) = await (_get(wordsManifestUrl), _get(sceneManifestUrl)).wait;
      if (w == null || s == null) return false;
      _wanted.clear();
      final wj = json.decode(w) as Map<String, dynamic>;
      _base = (wj['base'] as String? ?? _base).replaceAll(RegExp(r'/$'), '');
      for (final it in (wj['items'] as List? ?? const [])) {
        final k = (it as Map)['key_512'] as String?;
        if (k != null) _put(k);
      }
      _applyScene(s);
      await prefs.setString(_prefScene, s);
      // 음성 목록은 없어도 그림은 받는다(없으면 저장본으로)
      final a = await audio;
      if (a != null && a != _audioBody) {
        _audioBody = a;
        try {
          await File('${_dir!.path}/manifest_audio.json').writeAsString(a, flush: true);
        } catch (_) {}
      }
      if (_audioBody != null) _applyAudio(_audioBody!);
      final keys = _wanted.entries.map((e) => '${e.key}@${e.value}').toList()..sort();
      _wantedVersion = sha1.convert(utf8.encode(keys.join('\n'))).toString().substring(0, 16);
      return true;
    } catch (e) {
      debugPrint('ContentSync: 매니페스트 실패 $e');
      return false;
    }
  }

  void _applyScene(String body) {
    try {
      final sj = json.decode(body) as Map<String, dynamic>;
      _base = (sj['base'] as String? ?? _base).replaceAll(RegExp(r'/$'), '');
      final idx = <String, Map<int, String>>{};
      for (final it in (sj['items'] as List? ?? const [])) {
        final m = it as Map<String, dynamic>;
        final k = (_large ? m['key_1168'] : m['key_584']) as String? ?? m['key_1168'] as String?;
        final ep = m['episode'] as String?;
        final cut = m['cut'];
        if (k == null || ep == null || cut is! int) continue;
        idx.putIfAbsent(ep, () => {})[cut] = k;
        _put(k);
      }
      sceneIndex = idx;
    } catch (e) {
      debugPrint('ContentSync: 장면 매니페스트 해석 실패 $e');
    }
  }

  /// 음성 매니페스트 → audioIndex. 미리 받는 것은 학습자 성별판만(다른 판은 재생 때 주소로).
  void _applyAudio(String body) {
    try {
      final aj = json.decode(body) as Map<String, dynamic>;
      final idx = <String, Map<int, Map<String, AudioLine>>>{};
      for (final it in (aj['items'] as List? ?? const [])) {
        final m = it as Map<String, dynamic>;
        final k = m['key'] as String?, ep = m['episode'] as String?, turn = m['turn'], v = m['voice'] as String?;
        if (k == null || ep == null || turn is! int || v == null) continue;
        idx.putIfAbsent(ep, () => {}).putIfAbsent(turn, () => {})[v] = AudioLine(k, (m['ms'] as num?)?.toInt() ?? 0, m['text'] as String? ?? '');
        if (v == (_female ? 'f' : 'm')) _put(k);
      }
      audioIndex = idx;
    } catch (e) {
      debugPrint('ContentSync: 음성 매니페스트 해석 실패 $e');
    }
  }

  void _put(String keyWithV) {
    final i = keyWithV.indexOf('?v=');
    final key = i < 0 ? keyWithV : keyWithV.substring(0, i);
    final v = i < 0 ? '0' : keyWithV.substring(i + 3);
    _wanted[key] = v;
  }

  /// 모자란 파일을 내려받는다(여러 번 불러도 한 번만 돈다). 끝나면 버전을 저장.
  Future<void>? _running;
  Future<void> download() {
    final r = _running;
    if (r != null && _cancel) return r.then((_) => download()); // 멈추는 중이면 다 멈춘 다음 새로 시작
    return _running ??= _download().whenComplete(() => _running = null);
  }

  Future<void> _download() async {
    _cancel = false;
    final todo = _wanted.entries.where((e) => _index[e.key] != e.value).toList();
    var done = _wanted.length - todo.length;
    progress.value = SyncProgress('download', done, _wanted.length, true);
    final q = List.of(todo);
    var since = 0;
    Future<void> worker() async {
      while (q.isNotEmpty && !_cancel) {
        final e = q.removeAt(0);
        if (await _fetchFile(e.key, e.value)) {
          _index[e.key] = e.value;
          since++;
          done++;
        }
        progress.value = SyncProgress('download', done, _wanted.length, true);
        if (since >= 20) {
          since = 0;
          await _saveIndex();
        }
      }
    }
    await Future.wait([for (var i = 0; i < _concurrency; i++) worker()]);
    await _saveIndex();
    final left = _wanted.entries.where((e) => _index[e.key] != e.value).length;
    if (left == 0 && _wantedVersion != null) {
      (await SharedPreferences.getInstance()).setString(_prefVersion, _wantedVersion!);
    }
    progress.value = SyncProgress(left == 0 ? 'done' : 'download', _wanted.length - left, _wanted.length, false);
  }

  /// 받기를 멈춘다 — 받던 연결도 바로 끊는다.
  void cancel() {
    if (_running == null) return;
    _cancel = true;
    for (final c in _active.toList()) {
      c.close(force: true);
    }
  }

  final Set<HttpClient> _active = {};

  /// 받아야 하는데 아직 못 받은 파일 수(받기가 끝난 뒤 실패 개수 안내용).
  int get missing => _wanted.entries.where((e) => _index[e.key] != e.value).length;

  Future<bool> _fetchFile(String key, String v) async {
    try {
      final f = File('${_dir!.path}/$key');
      await f.parent.create(recursive: true);
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      _active.add(client);
      try {
        final req = await client.getUrl(Uri.parse('$_base/$key${v == '0' ? '' : '?v=$v'}'));
        req.headers.set(HttpHeaders.userAgentHeader, 'talkverse-es/0.1');
        final res = await req.close().timeout(const Duration(seconds: 40));
        if (res.statusCode != 200) return false;
        final tmp = File('${f.path}.part');
        final sink = tmp.openWrite();
        // 본문 받기에도 시간 제한 — 한 파일이 멈춰 진행 막대가 서지 않게(외부 리뷰 12-13)
        try {
          await res.pipe(sink).timeout(const Duration(seconds: 90));
        } catch (_) {
          await sink.close().catchError((_) {});
          if (await tmp.exists()) await tmp.delete();
          return false;
        }
        await tmp.rename(f.path);
        return true;
      } finally {
        _active.remove(client);
        client.close(force: true);
      }
    } catch (e) {
      debugPrint('ContentSync: 받기 실패 $key $e');
      return false;
    }
  }

  Future<void> _saveIndex() async {
    try {
      await File('${_dir!.path}/index.json').writeAsString(json.encode(_index), flush: true);
    } catch (_) {}
  }

  /// 그림 주소(또는 키) → 기기 파일이 있으면 FileImage, 없으면 NetworkImage.
  ImageProvider provider(String url) {
    final f = localFile(url);
    return f != null ? FileImage(f) : NetworkImage(url);
  }

  File? localFile(String url) {
    if (_dir == null) return null;
    var key = url;
    if (key.startsWith(_base)) key = key.substring(_base.length);
    final i = key.indexOf('?v=');
    final v = i < 0 ? '0' : key.substring(i + 3);
    if (i >= 0) key = key.substring(0, i);
    key = key.replaceFirst(RegExp(r'^/'), '');
    if (_index[key] != v) return null;
    final f = File('${_dir!.path}/$key');
    return f.existsSync() ? f : null;
  }

  Future<String?> _get(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.userAgentHeader, 'talkverse-es/0.1');
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      return await res.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }

  /// 아직 받지 않은 그림 수·음성 수·대략 크기(MB) — 한 개 평균은 2026-12-25 서버 파일을 종류마다 150개씩 재서 정했다.
  ({int pics, int sounds, int mb}) get remaining {
    var cuts = 0, words = 0, sounds = 0;
    for (final e in _wanted.entries) {
      if (_index[e.key] == e.value) continue;
      if (e.key.startsWith('scene/')) {
        cuts++;
      } else if (e.key.startsWith('audio/')) {
        sounds++;
      } else {
        words++;
      }
    }
    final kb = cuts * (_large ? 186 : 43) + words * 18 + sounds * 29;
    return (pics: cuts + words, sounds: sounds, mb: (kb / 1024).ceil());
  }
}

/// 그림 주소 → 기기 파일 우선 ImageProvider(모든 Image.network 자리에서 쓴다).
ImageProvider artProvider(String url) => ContentSync.instance.provider(url);
