import 'package:flutter/material.dart' hide Text;

import '../services/usage.dart';
import '../core/l10n.dart';
import '../core/platform.dart';
import '../data/account.dart';
import '../data/purchase.dart';
import '../core/theme.dart';
import '../widgets/legal_links.dart';
import 'custom_script_screen.dart' show kCustomScriptLive;
import 'login_screen.dart';
import '../core/tr_text.dart';

const _line = Color(0xFFD5DBE3);

/// 이용권 시트 — 상품 고르기 + 인앱 결제(범위 ~/talkverse/PAYWALL_SPEC.md, 2026-11-23). 가격은 스토어 값만.
/// 스토어 규정: 가격·기간·자동 갱신·해지 방법을 구매 버튼 가까이, 평생은 「서비스 운영 기간 동안」, 구매 복원, 미리 선택된 상품 없음,
/// 약관·개인정보처리방침 링크. 앱 안에서 사이트 가격을 안내·유도하지 않는다.
class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  static Future<void> show(BuildContext context) {
    Purchase.status.value = null;
    Purchase.ensureLoaded();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.cal,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const PaywallScreen(),
    );
  }

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  String? _sel; // 미리 고르지 않는다

  String _title(Plan p) => switch ((p.bundle, p.months)) {
    (false, 1) => tr('1개월'),
    (false, 3) => tr('3개월'),
    (false, 12) => tr('1년'),
    (false, _) => tr('평생 이용권(서비스 운영 기간 동안)'),
    (true, 12) => tr('종합 패키지 1년 — 모든 언어'),
    (true, _) => tr('종합 패키지 평생 — 모든 언어(서비스 운영 기간 동안)'),
  };

  // 해지 안내 — 아이패드에서도 맞게 「설정」, 앱 이름은 스토어에 보이는 이름(외부 리뷰 12-13)
  String _cancelLine() => isIOS ? trf('구독 해지: 설정 → 내 이름(Apple ID) → 구독 → {0} → 구독 취소', [tr('스페인어유니버스')]) : trf('구독 해지: Google Play → 프로필 → 결제 및 정기 결제 → 정기 결제 → {0} → 해지', [tr('스페인어유니버스')]);

  // 머리 줄 + 언제나 보이는 닫기 단추(스토어 심사, 외부 리뷰 12-13)
  Widget _head(BuildContext c) => Row(
    children: [
      Expanded(
        child: Text(
          tr('스페인어유니버스'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.rojo),
        ),
      ),
      IconButton(
        tooltip: tr('닫기'),
        icon: const Icon(Icons.close, color: AppColors.tinta),
        onPressed: () => Navigator.maybePop(c),
      ),
    ],
  );

  String _terms(Plan p) {
    if (p.lifetime) return tr('한 번 결제 · 자동 갱신 없음');
    // 1개월·1년은 「매월·매년」 문구를 따로 둔다(영어 「every 1 months」 방지). 번역이 아직 없는 언어는 아래 일반 문구로.
    final one = p.months == 1 ? tr('매월 자동 갱신 · 언제든 해지') : (p.months == 12 ? tr('매년 자동 갱신 · 언제든 해지') : null);
    if (one != null && !RegExp('[가-힣]').hasMatch(one)) return one;
    return trf('{0}마다 자동 갱신 · 언제든 해지', [
      p.months == 12 ? tr('1년') : trf('{0}개월', [p.months]),
    ]);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: Purchase.status,
    builder: (c, st, _) {
      if (st == 'done' || st == 'restored') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (Navigator.canPop(c)) Navigator.pop(c);
        });
      }
      final busy = st == 'pending';
      return ListenableBuilder(
        listenable: Listenable.merge([Purchase.products, Purchase.loaded]),
        builder: (c, _) {
          // 스토어에서 상품을 못 받으면 끝없이 돌지 않고 다시 시도·닫기(PAYWALL_SPEC §3)
          if (Purchase.loaded.value && Purchase.products.value.isEmpty) return _storeFailed(c, st);
          final sel = _sel == null ? null : Purchase.plan(_sel!);
          final selPrice = sel == null ? null : Purchase.price(sel.id);
          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset(context)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _head(context),
                  Text(
                    tr('이용권 선택'),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.tinta),
                  ),
                  const SizedBox(height: 10),
                  // 혜택 = PAYWALL_SPEC §2 유료 목록
                  // 내부 코드(S6·L2 등) 대신 풀어 쓴다(외부 리뷰 12-13)
                  _row(Icons.check_circle, tr('회화·커리큘럼의 모든 편')),
                  _row(Icons.check_circle, tr('언어감각 익히기 뒤쪽 묶음까지 전 과정')),
                  if (kCustomScriptLive) _row(Icons.check_circle, tr('맞춤 회화 만들기')),
                  _row(Icons.check_circle, isIOS ? tr('로그인하면 아이폰·아이패드 어디서나') : tr('로그인하면 다른 기기에서도')),
                  _row(Icons.check_circle_outline, tr('무료: 1단계 회화 절반과 2~4단계 앞 다섯 편씩, 자주 쓰는 문장, 글자와 발음, 단어, 언어감각 앞 다섯 묶음')),
                  const SizedBox(height: 10),
                  // 상품을 아직 못 받았으면 상품 줄·구매 단추 대신 「연결 중」만(외부 리뷰 12-13 — 빈 제목·눌러도 멈추는 단추)
                  if (Purchase.products.value.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: 10),
                          Text(tr('스토어에 연결하는 중…'), style: const TextStyle(fontSize: 13, color: AppColors.tintaLight)),
                        ],
                      ),
                    )
                  else ...[
                    Text(
                      tr('스페인어유니버스 이용권'),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.tintaLight),
                    ),
                    const SizedBox(height: 6),
                    for (final p in Purchase.plans.where((x) => !x.bundle)) _planTile(p, busy),
                    const SizedBox(height: 8),
                    Text(
                      tr('종합 패키지 — Talkverse 모든 언어 앱'),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.tintaLight),
                    ),
                    const SizedBox(height: 6),
                    for (final p in Purchase.plans.where((x) => x.bundle)) _planTile(p, busy),
                    const SizedBox(height: 10),
                    if (st == 'error')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          tr('결제를 마치지 못했습니다. 다시 시도해 주세요.'),
                          style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700),
                        ),
                      ),
                    if (st == 'nothing')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          tr('복원할 구매가 없습니다.'),
                          style: const TextStyle(color: AppColors.tintaLight, fontWeight: FontWeight.w700),
                        ),
                      ),
                    if (sel != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          sel.lifetime
                              ? trf('{0} · {1} · 한 번 결제, 자동 갱신 없음', [_title(sel), selPrice ?? '—'])
                              : trf('{0} · {1} · 기간이 끝나면 같은 가격으로 자동 갱신됩니다. 갱신 24시간 전까지 해지하면 다음 결제가 되지 않습니다.', [_title(sel), selPrice ?? '—']),
                          style: const TextStyle(fontSize: 12, color: AppColors.tinta, height: 1.45, fontWeight: FontWeight.w600),
                        ),
                      ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.rojo,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(54),
                        textStyle: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: busy || sel == null || selPrice == null ? null : () => Purchase.buy(sel.id),
                      child: busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                          : Text(
                              sel == null
                                  ? tr('이용권을 골라 주세요')
                                  : selPrice == null
                                  ? tr('스토어에 연결하는 중…')
                                  : '${tr('구매')} · $selPrice',
                            ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    _cancelLine(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.tintaLight, height: 1.4),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      side: const BorderSide(color: _line),
                      minimumSize: const Size.fromHeight(44),
                    ),
                    onPressed: busy ? null : () => Purchase.restore(),
                    child: Text(
                      tr('이전 구매 복원'),
                      style: const TextStyle(color: AppColors.tinta, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ValueListenableBuilder(
                    valueListenable: Account.user,
                    builder: (c, u, _) => u == null
                        ? TextButton(
                            onPressed: () => LoginScreen.open(context),
                            child: Text(tr('로그인하면 다른 기기에서도 이용권이 열립니다 (선택)'), style: const TextStyle(fontSize: 12.5, color: AppColors.rojo)),
                          )
                        : Text(
                            tr('로그인됨 — 구매는 Talkverse 계정에 기록되어 다른 기기에서도 열립니다.'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12.5, color: AppColors.tintaLight),
                          ),
                  ),
                  Text(
                    isIOS ? tr('결제는 App Store 에서 처리됩니다. 표시 가격은 스토어 가격을 따르며 세금이 포함될 수 있습니다. 숨은 요금은 없습니다.') : tr('결제는 Google Play 에서 처리됩니다. 표시 가격은 스토어 가격을 따르며 세금이 포함될 수 있습니다. 숨은 요금은 없습니다.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11, color: AppColors.tintaLight, height: 1.4),
                  ),
                  Text(
                    tr(Usage.storeRefundLine),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11, color: AppColors.tintaLight, height: 1.4),
                  ),
                  const LegalLinks(),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  Widget _planTile(Plan p, bool busy) {
    final on = _sel == p.id;
    final known = Purchase.price(p.id);
    final price = known ?? '—'; // 가격은 스토어 값만(코드에 원화 두지 않음)
    final off = known == null; // 스토어 가격을 못 받은 상품은 고를 수 없다(외부 리뷰 12-13)
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        selected: on,
        button: true,
        label: '${_title(p)} $price ${_terms(p)}',
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: busy || off ? null : () => setState(() => _sel = p.id),
          child: Opacity(
            opacity: off ? 0.45 : 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: on ? AppColors.rojo.withValues(alpha: 0.08) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: on ? AppColors.rojo : _line, width: on ? 2 : 1),
              ),
              child: Row(
                children: [
                  Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, size: 20, color: on ? AppColors.rojo : AppColors.tintaLight),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title(p),
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.tinta),
                        ),
                        Text(_terms(p), style: const TextStyle(fontSize: 11.5, color: AppColors.tintaLight)),
                      ],
                    ),
                  ),
                  Text(
                    price,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.tinta),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _storeFailed(BuildContext c, String? st) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + bottomInset(c)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(c),
          Text(
            tr('이용권 선택'),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.tinta),
          ),
          const SizedBox(height: 12),
          Text(tr('스토어에 연결하지 못했어요. 잠시 뒤 다시 시도해 주세요.'), style: const TextStyle(fontSize: 14, color: AppColors.tinta, height: 1.45)),
          const SizedBox(height: 12),
          // 상품을 못 불러와도 기간·자동 갱신·해지 방법은 보인다(스토어 규정)
          for (final p in Purchase.plans.where((x) => !x.bundle))
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                '${_title(p)} — ${_terms(p)}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.tinta, height: 1.4, fontWeight: FontWeight.w600),
              ),
            ),
          const SizedBox(height: 6),
          Text(_cancelLine(), style: const TextStyle(fontSize: 11.5, color: AppColors.tintaLight, height: 1.4)),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.rojo, minimumSize: const Size.fromHeight(48), shape: const StadiumBorder()),
            onPressed: Purchase.reload,
            child: Text(tr('다시 시도')),
          ),
          const SizedBox(height: 6),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              shape: const StadiumBorder(),
              side: const BorderSide(color: _line),
              minimumSize: const Size.fromHeight(44),
            ),
            onPressed: () => Navigator.maybePop(c),
            child: Text(
              tr('닫기'),
              style: const TextStyle(color: AppColors.tinta, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 6),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              shape: const StadiumBorder(),
              side: const BorderSide(color: _line),
              minimumSize: const Size.fromHeight(44),
            ),
            onPressed: st == 'pending' ? null : () => Purchase.restore(),
            child: Text(
              st == 'pending' ? '…' : tr('이전 구매 복원'),
              style: const TextStyle(color: AppColors.tinta, fontWeight: FontWeight.w700),
            ),
          ),
          // 복원 결과를 이 화면에도 한 줄로(외부 리뷰 12-13)
          if (st == 'nothing')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('복원할 구매가 없습니다.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.tintaLight, fontWeight: FontWeight.w700),
              ),
            ),
          if (st == 'restored')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('구매를 복원했어요.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.tinta, fontWeight: FontWeight.w700),
              ),
            ),
          if (st == 'error')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('복원하지 못했어요. 잠시 뒤 다시 시도해 주세요.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700),
              ),
            ),
          const LegalLinks(),
        ],
      ),
    ),
  );

  Widget _row(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.rojo),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13.5, height: 1.35, color: AppColors.tinta, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
