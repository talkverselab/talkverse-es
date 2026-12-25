import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart' show PurchaseStateWrapper, ReplacementMode;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/embed_env.dart';
import '../core/platform.dart';
import 'account.dart';

/// 판매 상품 하나(가격은 스토어가 정한다 — [krw] 는 스토어 가격을 못 받았을 때의 참고가).
/// 가격·상품 ID 규칙 = Talkverse 공통(2026-11-09 사용자 최종 확정, ~/talkverse/PRICING.md 앱 정가/할인가): 언어 1개 `lang_<코드>_1m`·`_3m`·`_1y`(자동 갱신 구독)·`_life`(비소모성),
/// 종합 패키지(모든 언어) `all_1y`·`all_life`. 앱 안에서는 사이트 가격을 안내·유도하지 않는다(스토어 규정).
class Plan {
  final String id;
  final int months; // 0 = 평생
  final bool bundle;
  final int krw; // 앱 할인가(스토어 판매가) — 스토어 가격을 못 받았을 때 표시
  final int listKrw; // 앱 정가(취소선 표기용, ~/talkverse/PRICING.md)
  const Plan(this.id, this.months, this.krw, {this.listKrw = 0, this.bundle = false});
  bool get lifetime => months == 0;
  bool get discounted => listKrw > krw;
  int get discountPct => discounted ? ((1 - krw / listKrw) * 100).round() : 0;
}

/// 앱 안 결제 — Talkverse 공용 클라이언트(한자앱 방식). 결제는 스토어(iOS StoreKit 2 · Android Play Billing),
/// 이용권 기록은 Talkverse ID(auth.talkverse.uk POST /me/purchases).
/// - 로그인 없이도 사고 복원할 수 있다(스토어가 기억 → 이 기기에 저장).
/// - 로그인돼 있으면 서버가 스토어에 확인해 계정 이용권으로 기록 → 다른 기기·다른 플랫폼에서도 열림. 로그인 전에 산 것은 로그인할 때 서버로 보낸다.
/// - 구독은 기기에 「구매 시각 + 기간 + 3일」까지만 열어 둔다(안드로이드는 스토어가 돌려줄 때마다 그때부터 적어도 3일). 자동 갱신되면 스토어가 새 거래를 보내 기한이 늘어난다(해지하면 그 기한에 닫힘).
///   기간의 최종 판단은 서버(계정 이용권)가 한다.
class Purchase {
  Purchase._();

  static String lang = 'es';
  static List<Plan> plans = const [];
  /// 상품 ID → 만료 시각(ms, 평생이면 0)
  static final owned = ValueNotifier<Map<String, int>>(const {});
  static final products = ValueNotifier<Map<String, ProductDetails>>(const {});
  /// 스토어 상품 조회가 끝났나(성공·실패 모두) — 결제 화면이 끝없이 돌지 않게(PAYWALL_SPEC §3).
  static final loaded = ValueNotifier<bool>(false);
  /// 구매 진행 상태 알림(화면이 듣고 안내): null = 없음, 'pending' · 'error' · 'done' · 'restored' · 'nothing'
  static final status = ValueNotifier<String?>(null);
  static StreamSubscription<List<PurchaseDetails>>? _sub;
  static bool _restoring = false, _restoredAny = false;
  /// 옛 평생 상품 ID(2026-11-02 첫 판) — 복원·영수증에 오면 `lang_<코드>_life` 로 친다.
  static const _legacy = {'lang_es': 'lang_es_life', 'com.talkverse.spanishUniverse.lifetime': 'lang_es_life'};

  static Plan? plan(String id) => plans.where((p) => p.id == id).firstOrNull;

  /// 이 언어를 열 수 있는가 — 언어 상품(lang_<코드>_*) 또는 종합(all_*) 중 기한이 남은 것이 있으면.
  static bool owns(String code) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return owned.value.entries.any((e) => (e.key.startsWith('lang_${code}_') || e.key.startsWith('all_')) && (e.value == 0 || e.value > now));
  }

  static Future<void> configure(String code, List<Plan> list) async {
    lang = code;
    plans = list;
    final p = await SharedPreferences.getInstance();
    final m = <String, int>{};
    // 저장: 옛 키 iap_owned2 + PAYWALL_SPEC §4 의 `<언어>_entitlement_v1`(이 언어 상품) · `all_entitlement_v1`(종합, 22개 언어 공통 — 접두 없음)
    for (final key in [pk('iap_owned2'), pk('entitlement_v1'), kAllKey]) {
      final raw = p.getString(key);
      if (raw == null) continue;
      try {
        (jsonDecode(raw) as Map).forEach((k, v) {
          final e = (v as num).toInt();
          final cur = m['$k'];
          if (cur == null || (cur != 0 && (e == 0 || e > cur))) m['$k'] = e;
        });
      } catch (_) {}
    }
    if ((p.getStringList(pk('iap_owned')) ?? const []).contains(code)) m['lang_${code}_life'] = 0; // 옛 저장 방식(평생 하나)
    owned.value = m;
    Account.user.addListener(_onAccount);
    if (!(isIOS || isAndroid)) {
      loaded.value = true;
      return;
    }
    // 통합 앱에서는 구매 스트림을 통합 앱 하나만 듣는다 — 그쪽이 [onPurchaseUpdates] 로 넘겨준다(EMBED_GUIDE §5)
    if (!Embed.embedded) _sub ??= InAppPurchase.instance.purchaseStream.listen(_onUpdates, onError: (_) => status.value = 'error');
    await reload();
    // 시작 때 복원 조회(PAYWALL_SPEC §4)는 안드로이드만 — iOS 는 Apple ID 암호 창이 뜰 수 있어 미완료 거래 자동 수신(purchaseStream) + 「구매 복원」 단추만(uk 11-23).
    try {
      if (isAndroid && !Embed.embedded) await InAppPurchase.instance.restorePurchases();
    } catch (_) {}
  }

  static const kAllKey = 'all_entitlement_v1';

  /// 스토어 상품을 (다시) 받는다. 실패해도 [loaded] 는 true 가 된다.
  static Future<void> reload() => _reloading ??= _reload().whenComplete(() => _reloading = null);
  static Future<void>? _reloading; // 받는 중이면 같은 것을 기다린다(겹침 방지)

  static Future<void> _reload() async {
    loaded.value = false;
    try {
      // 스토어 확인 전체 10초 제한 — 넘으면 「다시 시도 · 닫기」 화면(uk 12-10)
      await () async {
        if (await InAppPurchase.instance.isAvailable()) {
          final r = await InAppPurchase.instance.queryProductDetails({for (final x in plans) x.id});
          products.value = {for (final d in r.productDetails) d.id: d};
        }
      }().timeout(const Duration(seconds: 10));
    } catch (_) {}
    loaded.value = true;
  }

  /// 이용권 창을 열 때: 상품을 아직 못 받았으면 지금 받기 시작한다(받는 중이면 그대로 기다림).
  static void ensureLoaded() {
    if (!(isIOS || isAndroid) || plans.isEmpty) return;
    if (products.value.isEmpty) reload();
  }

  /// 스토어 표시 가격(예 ₩3,900). 상품을 못 받았으면 null.
  static String? price(String id) => products.value[id]?.price;

  static Future<bool> buy(String id) async {
    final d = products.value[id];
    if (d == null) {
      status.value = 'error';
      return false;
    }
    status.value = 'pending';
    // 자동 갱신 구독도 이 호출로 산다(in_app_purchase 는 구독·비소모성을 같은 경로로 처리).
    try {
      final ok = await InAppPurchase.instance.buyNonConsumable(purchaseParam: await _param(d));
      if (!ok) status.value = 'error';
      return ok;
    } catch (_) {
      status.value = 'error'; // 스토어 호출 예외 — 'pending' 에 멈추지 않게(외부 리뷰 12-13)
      return false;
    }
  }

  /// 이 언어의 자동 갱신 구독인가(프로 `lang_<코드>_*` · 프로+시험 `lang_<코드>_exam_*` 의 1m·3m·1y). 평생·종합은 아니다.
  @visibleForTesting
  static bool isLangSub(String id) => id.startsWith('lang_${lang}_') && !id.endsWith('_life');

  /// 안드로이드: [id] 를 살 때 Play 에 「이 구독을 바꾸는 것」이라고 넘길 지금 구독. 없으면 null(새로 사기).
  /// [active] = Play 가 지금 살아 있다고 알려 준 구매 — 구매 시각은 갱신돼도 처음 산 때 그대로라 기한을 셈하지 않는다.
  @visibleForTesting
  static GooglePlayPurchaseDetails? subToReplace(String id, List<GooglePlayPurchaseDetails> active) {
    if (!isLangSub(id)) return null;
    final subs = [
      for (final p in active)
        if (isLangSub(p.productID) && p.productID != id && p.billingClientPurchase.purchaseState == PurchaseStateWrapper.purchased) p
    ]..sort((a, b) => b.billingClientPurchase.purchaseTime.compareTo(a.billingClientPurchase.purchaseTime));
    return subs.firstOrNull;
  }

  /// 안드로이드에서 다른 구독으로 바꿀 때는 지금 구독을 넘긴다(Play 결제 — 이중 결제 방지). 지금 구독은 사기 직전에 스토어에 묻는다(uk 12-25).
  /// 확인하지 못하면 예외를 던진다 — 모른 채 사면 두 구독이 겹칠 수 있으므로 사지 않고 'error'.
  static Future<PurchaseParam> _param(ProductDetails d) async {
    if (!isAndroid || !isLangSub(d.id)) return PurchaseParam(productDetails: d);
    final r = await InAppPurchase.instance
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
        .queryPastPurchases()
        .timeout(const Duration(seconds: 10));
    if (r.error != null) throw r.error!;
    final old = subToReplace(d.id, r.pastPurchases);
    if (old == null) return PurchaseParam(productDetails: d);
    return GooglePlayPurchaseParam(
        productDetails: d,
        changeSubscriptionParam: ChangeSubscriptionParam(oldPurchaseDetails: old, replacementMode: ReplacementMode.withTimeProration));
  }

  /// 구매 복원(스토어 심사 요구). 결과는 [status] 로: 'restored' 또는 'nothing'.
  static Future<void> restore() async {
    _restoring = true;
    _restoredAny = false;
    status.value = 'pending';
    try {
      await InAppPurchase.instance.restorePurchases().timeout(const Duration(seconds: 30));
    } catch (_) {
      _restoring = false;
      status.value = 'error'; // 스토어 예외·시간 초과
      return;
    }
    // 복원할 것이 없으면 스트림에 아무것도 안 오는 플랫폼이 있다 — 잠시 뒤 결과를 정한다
    Future.delayed(const Duration(seconds: 4), () {
      if (_restoring) {
        _restoring = false;
        status.value = _restoredAny ? 'restored' : 'nothing';
      }
    });
  }

  static String? _known(String productId) {
    final id = _legacy[productId] ?? productId;
    return plan(id) != null || id.startsWith('lang_') || id.startsWith('all_') ? id : null;
  }

  /// 통합 앱의 공용 결제가 받은 구매 갱신을 넘기는 입구(이 언어 상품·종합 상품만 처리된다). completePurchase 는 통합 앱이 한다.
  static Future<void> onPurchaseUpdates(List<PurchaseDetails> list) => _onUpdates([
        for (final pd in list)
          if (_mine(pd.productID)) pd,
      ]);

  static bool _mine(String productId) {
    final id = _legacy[productId] ?? productId;
    return id.startsWith('lang_${lang}_') || id.startsWith('all_');
  }

  /// 단독 앱 구매 스트림 수신을 끊는다.
  static Future<void> detachStream() async {
    await _sub?.cancel();
    _sub = null;
  }

  static Future<void> _onUpdates(List<PurchaseDetails> list) async {
    for (final pd in list) {
      final id = _known(pd.productID);
      switch (pd.status) {
        case PurchaseStatus.pending:
          status.value = 'pending';
        case PurchaseStatus.error:
          status.value = 'error';
        case PurchaseStatus.canceled:
          status.value = null;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (id != null) {
            final exp = await _grant(id, pd);
            final live = exp == 0 || exp > DateTime.now().millisecondsSinceEpoch;
            if (pd.status == PurchaseStatus.purchased) {
              status.value = 'done';
            } else if (live) {
              // 기한이 남은 것만 「복원됨」으로 센다(외부 리뷰 12-13)
              _restoredAny = true;
              status.value = 'restored';
              if (_restoring) _restoring = false;
            }
          }
      }
      if (pd.pendingCompletePurchase && !Embed.embedded) await InAppPurchase.instance.completePurchase(pd); // 통합 앱이면 완료 처리는 통합 앱이
    }
  }

  @visibleForTesting
  static int expiry(String id, PurchaseDetails pd, {DateTime? now}) {
    final months = plan(id)?.months ?? (id.endsWith('_1m') ? 1 : id.endsWith('_3m') ? 3 : id.endsWith('_1y') ? 12 : 0);
    if (months == 0) return 0;
    final t = DateTime.fromMillisecondsSinceEpoch(int.tryParse(pd.transactionDate ?? '') ?? DateTime.now().millisecondsSinceEpoch);
    final byTxn = DateTime(t.year, t.month + months, t.day + 3, t.hour, t.minute).millisecondsSinceEpoch;
    // 안드로이드: Play 는 살아 있는 구독만 돌려주고 구매 시각은 갱신돼도 처음 산 때 그대로다 → 돌려준 구독은 지금부터 적어도 3일은 연다(uk 12-25)
    if (pd is GooglePlayPurchaseDetails) {
      final live = (now ?? DateTime.now()).add(const Duration(days: 3)).millisecondsSinceEpoch;
      return live > byTxn ? live : byTxn;
    }
    return byTxn;
  }

  /// 이용권을 기록하고 그 기한(ms, 평생 0)을 돌려준다.
  static Future<int> _grant(String id, PurchaseDetails pd) async {
    final exp = expiry(id, pd);
    final cur = owned.value[id];
    final keep = cur != null && (cur == 0 || (exp != 0 && cur > exp)); // 더 긴 기한이 있으면 유지
    if (!keep) owned.value = {...owned.value, id: exp};
    final p = await SharedPreferences.getInstance();
    await p.setString(pk('iap_owned2'), jsonEncode(owned.value));
    await p.setString(pk('entitlement_v1'), jsonEncode({for (final e in owned.value.entries) if (e.key.startsWith('lang_')) e.key: e.value}));
    final all = {for (final e in owned.value.entries) if (e.key.startsWith('all_')) e.key: e.value};
    if (all.isNotEmpty) {
      final prev = p.getString(kAllKey);
      // 종합 이용권 칸은 모든 언어 앱이 같이 쓴다 — 덮어쓰지 않고 합친다(더 긴 기한을 남김)
      final merged = <String, int>{};
      try {
        if (prev != null) (jsonDecode(prev) as Map).forEach((k, v) => merged['$k'] = (v as num).toInt());
      } catch (_) {}
      all.forEach((k, v) {
        final c = merged[k];
        if (c == null || (c != 0 && (v == 0 || v > c))) merged[k] = v;
      });
      await p.setString(kAllKey, jsonEncode(merged));
    }
    // 서버로 보낼 영수증 — 로그인 전이면 쌓아 두었다가 로그인 때 보낸다
    final rec = {
      'platform': isIOS ? 'ios' : 'android',
      'product_id': pd.productID,
      if (isIOS) 'transaction_id': pd.purchaseID,
      if (isAndroid) 'purchase_token': pd.verificationData.serverVerificationData,
    };
    await p.setStringList(pk('iap_pending'), {...?p.getStringList(pk('iap_pending')), jsonEncode(rec)}.toList());
    await _flush();
    return exp;
  }

  static void _onAccount() {
    if (Account.signedIn) _flush();
  }

  /// 쌓인 영수증을 계정에 붙인다. 실패한 것은 남겨 두고 다음에 다시.
  static Future<void> _flush() async {
    final at = Account.signedIn ? await Account.accessToken() : null;
    if (at == null) return;
    final p = await SharedPreferences.getInstance();
    final left = <String>[];
    var sent = false;
    for (final s in [...?p.getStringList(pk('iap_pending'))]) {
      try {
        final r = await http.post(Uri.parse('${Account.base}/me/purchases'),
            headers: {'Authorization': 'Bearer $at', 'Content-Type': 'application/json'},
            body: jsonEncode({...jsonDecode(s) as Map<String, dynamic>, 'client_id': Account.clientId})).timeout(const Duration(seconds: 15));
        if (r.statusCode == 200) {
          sent = true;
        } else if (r.statusCode != 400) {
          left.add(s); // 401·403·404·409·429·5xx = 일시 오류일 수 있음 → 다시
        } // 400(잘못된 영수증)만 버린다
      } catch (_) {
        left.add(s);
      }
    }
    await p.setStringList(pk('iap_pending'), left);
    if (sent) await Account.refresh(); // 이용권 다시 받기
  }
}
