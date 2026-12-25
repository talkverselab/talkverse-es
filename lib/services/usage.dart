import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../core/embed_env.dart';
import '../data/account.dart';
import '../data/entitlement.dart';
import '../usage_log.dart';
import 'dialogue_service.dart';

/// 화면 열람 기록(~/talkverse/_shared/talkverse_usage/USAGE_LOG.md, 2026-11-28) — 학습 화면 한 단위를 열 때 한 줄.
/// 화면 ID 는 `tools/usage_catalog_es.py` 가 내보내는 목록(tool/usage_catalog.json)과 글자까지 같아야 한다 — 여기를 고치면 그 도구도 함께.
///   회화 편 = 편 id(r0_love_a1) · 언어감각 = sense/<회 id>(L1-talk) · 자주 쓰는 문장 = l0/day<묶음 차례>
class Usage {
  Usage._();

  /// 환불 규정의 열람률 기준(%) — 숫자는 여기 한 곳. 서버가 rule 을 주면 그 값을 쓴다.
  static const refundCutPct = 30;
  static const refundUrl = 'https://talkverse.uk/refund/';

  /// 이용권 사는 화면(앱 안 결제)에 쓰는 한 줄 — 30% 문구는 쓰지 않는다(앱 안 결제 환불은 스토어가 정함, 사용자 확정 2026-11-28).
  static const storeRefundLine = '환불은 구입한 스토어의 정책에 따릅니다.'; // 외부 리뷰 12-13 — 앱이 환불 조건을 못 박지 않는다

  static bool _on = false;

  /// 앱 시작 때 한 번. 실패해도 앱에는 영향이 없다.
  static Future<void> init() async {
    if (_on) return;
    _on = true;
    int? build;
    try {
      build = int.tryParse((await PackageInfo.fromPlatform()).buildNumber);
    } catch (_) {}
    UsageLog.init(lang: Embed.code, token: () async => Account.signedIn ? await Account.accessToken() : null, appBuild: build);
    WidgetsBinding.instance.addObserver(_Flush());
  }

  /// 잠겨서 안내만 본 편은 세지 않는다.
  static void dialogue(Dialogue d) {
    if (!Entitlement.dialogueLocked(d)) UsageLog.view(d.id);
  }

  static void l0Day(int day) => UsageLog.view('l0/day$day');
  static void sense(String lessonId) => UsageLog.view('sense/$lessonId');

  /// 유료 화면 중 연 수·전체(로그인했고 서버가 답할 때만). 못 받으면 null.
  static Future<({int viewed, int total, int cut})?> summary() async {
    try {
      if (!Account.signedIn) return null;
      final at = await Account.accessToken();
      if (at == null || at.isEmpty) return null;
      await UsageLog.flush();
      final r = await http.get(Uri.parse('${Account.base}/v1/usage/summary?lang=${Embed.code}'), headers: {'Authorization': 'Bearer $at'}).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return null;
      final j = json.decode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      var viewed = 0, total = 0;
      for (final t in (j['tiers'] as List? ?? const [])) {
        if (t is! Map || t['tier'] == 'free') continue;
        viewed += (t['viewed'] as num?)?.toInt() ?? 0;
        total += (t['total'] as num?)?.toInt() ?? 0;
      }
      if (total <= 0) return null;
      final rule = j['rule'];
      final cut = rule is Map ? rule['none_from'] : null; // 비율(0~1) — "rule":{"full_days":7,"full_below":0.1,"none_from":0.3}
      return (viewed: viewed, total: total, cut: cut is num && cut > 0 && cut <= 1 ? (cut * 100).round() : refundCutPct);
    } catch (_) {
      return null;
    }
  }
}

class _Flush with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) UsageLog.flush();
  }
}
