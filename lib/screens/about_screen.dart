import 'package:flutter/material.dart' hide Text;

import '../core/cliff.dart';
import '../core/l10n.dart';
import '../core/platform.dart';
import '../core/theme.dart';
import '../core/tr_text.dart';

/// 앱 소개 — 이 앱의 뼈대인 **절벽구간**을 설명한다(사용자 지시 2026-11-07, 일본어앱과 같은 구조. 스페인어는 문자 기준 절벽이 없어 단어 기준만).
/// 공개 저장소 규칙: 말뭉치 제공처·작품 이름은 적지 않는다. 숫자 출처 core/cliff.dart.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.washi,
        appBar: AppBar(
          title: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('앱 소개'), style: const TextStyle(color: AppColors.sumi, fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(tr('절벽구간 — 이 앱이 단어를 나누는 기준'), style: const TextStyle(color: AppColors.sumiLight, fontSize: 10)),
            ],
          ),
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)),
          children: [
            _Lead(text: tr('스페인어권 영화·드라마 대사에서 자주 나오는 말은 아주 적습니다. 처음 45개 단어가 대사의 55%를 차지하고, 570개면 80%입니다. 그 뒤로는 단어를 아무리 더 외워도 들리는 비율이 조금씩만 오릅니다 — 이 급한 경사를 「절벽」이라 부르고, 절벽이 끝나는 자리마다 구간(L0~L3)을 나눕니다.')),
            const SizedBox(height: 18),
            _H(tr('1. 단어 기준')),
            _CliffTable(note: tr('활용형을 원형으로 모은 기본형 1개 = 단어 1개(관사·전치사도 각각). L3 은 2,000위에서 끊습니다(누적 약 87.9%).')),
            const SizedBox(height: 18),
            _H(tr('2. 산출 방식')),
            _Para(tr('말뭉치 — 스페인어권에서 제작한 영화·드라마의 대사 자막 14,164개(7,565만 토큰). 사전에 없는 분석 오류는 뺐습니다.')),
            _Para(tr('빈도 — 각 단어의 등장 횟수 ÷ 전체 등장 횟수. 가중치 없음.')),
            _Para(tr('구간 — 빈도순으로 누적해 60%·70%·80%에 처음 닿는 순위가 L0·L1·L2 의 끝. 80% 밖은 L3. 이 비율은 Talkverse 19개 언어 공통 기준입니다(2026-11-03).')),
            const SizedBox(height: 18),
            _H(tr('3. 앱에서 쓰는 곳')),
            _Para(tr('절벽 단어 — L0→L3 순서로 20어씩 한 단원. 「회화 단어 포함」을 누르면 이 앱의 회화에 나오는 단어가 「회화」 구간으로 뒤에 붙습니다.')),
            _Para(tr('회화 — 문장의 단어를 누르면 단어창에 그 단어의 구간과 순위가 나옵니다.')),
            const SizedBox(height: 24),
            Center(child: Text(tr('절벽 v2 · 단어 2026-11-03'), style: const TextStyle(color: AppColors.sumiLight, fontSize: 11))),
          ],
        ),
      );
}

class _Lead extends StatelessWidget {
  final String text;
  const _Lead({required this.text});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.washiDeep, border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: const TextStyle(color: AppColors.sumi, fontSize: 14, height: 1.6)),
      );
}

class _H extends StatelessWidget {
  final String text;
  const _H(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(color: AppColors.sumi, fontSize: 16, fontWeight: FontWeight.w600)),
      );
}

class _Para extends StatelessWidget {
  final String text;
  const _Para(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(color: AppColors.sumiLight, fontSize: 13, height: 1.55)),
      );
}

/// 구간표 — 5줄(R1~R5): 순위 범위 · 개수 · 누적 %. 막대는 구간 등폭 5칸.
class _CliffTable extends StatelessWidget {
  final String note;
  const _CliffTable({required this.note});

  static const _pct = [55, 60, 70, 80];
  static const _colors = [AppColors.beni, AppColors.kinDeep, AppColors.matcha, AppColors.muted];

  @override
  Widget build(BuildContext context) {
    final unit = tr('어');
    final rows = <(String, String, String, String)>[];
    var prev = 0;
    for (var i = 1; i < 4; i++) {
      // L0 = 1위부터 둘째 절벽까지 한 구간
      final end = kWordCliffs[i];
      rows.add((kCliffNames[i], '${prev + 1}-$end', '${end - prev}$unit', '${_pct[i]}%'));
      prev = end;
    }
    rows.add((kCliffNames[4], '${prev + 1}-$kWordCap', '${kWordCap - prev}$unit', '$kWordCapPct%'));
    return Container(
      decoration: BoxDecoration(border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(8)),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: Container(
                      height: 10,
                      margin: EdgeInsets.only(right: i < 3 ? 2 : 0),
                      decoration: BoxDecoration(color: _colors[i], borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
              ],
            ),
          ),
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line, width: i == 0 ? 0 : 0.6))),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: _colors[i], borderRadius: BorderRadius.circular(2)),
                    child: Text(rows[i].$1, style: const TextStyle(color: AppColors.washi, fontSize: 10, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(rows[i].$2, style: const TextStyle(color: AppColors.sumi, fontSize: 13, fontWeight: FontWeight.w600))),
                  SizedBox(width: 64, child: Text(rows[i].$3, textAlign: TextAlign.right, style: const TextStyle(color: AppColors.sumiLight, fontSize: 12))),
                  SizedBox(
                    width: 84,
                    child: Text(trf('누적 {0}', [rows[i].$4]), textAlign: TextAlign.right, style: const TextStyle(color: AppColors.sumi, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
            child: Text(note, style: const TextStyle(color: AppColors.sumiLight, fontSize: 11, height: 1.5)),
          ),
        ],
      ),
    );
  }
}
