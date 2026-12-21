# 화면 언어(설명 언어) 29개

- 목록·읽기: `lib/core/ui_lang.dart`(한국어 원문 + 번역 28개 — en·ja·zh-Hant·th·id·ms·fil·my·km·lo·hi·uz·kk·mn·vi·pt·de·fr·it·nl + 12-13 추가 zh-Hans·ru·tr·pl·hu·el·ar·fa. 가르치는 말 es 는 없음). ar·fa 는 앱 틀(`embed.dart` builder)이 화면 전체를 오른쪽에서 왼쪽으로 그린다(`UiLang.rtl`, 두 항목 사이 화살표는 `arrowFwd`).
- 화면 문구는 코드에서 `tr('한국어')`·`trf('{0}개', [n])` 로 감싼다. 묶음에 없으면 한국어 그대로(영어·일본어는 옛 사전 `l10n_dict.dart` 도 봄).
- 번역 원고 `data/i18n/tr/<코드>.json` → `python3 tools/i18n/pack_ui.py` → 앱·서버 묶음 `assets/data/i18n/<코드>.json` → `python3 tools/script_publish.py --publish`(빌드 없이 고침).
- 새 문구가 생기면: `python3 tools/i18n/extract_ui.py`(언어마다 빠진 키 수를 알림) → 빠진 키만 번역(지침 `TRANSLATE_BRIEF.md`) → pack → publish.
- `work/` 는 번역 담당이 쓰는 번호순 배열(검사 `tools/i18n/check_tr.py <코드>`).
