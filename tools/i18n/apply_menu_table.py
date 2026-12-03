#!/usr/bin/env python3
"""전 앱 공용 화면 문구 번역표(~/talkverse/_shared/menu)를 우리 번역 원고(data/i18n/tr/<코드>.json)에 맞춘다.
원문이 같으면 표의 번역으로(shared 먼저, app/es 가 우선). 표의 "" 는 건드리지 않는다. 자기 언어(es) 화면도 이미 있어 그대로 둔다.
  python3 tools/i18n/apply_menu_table.py"""
import json, re
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
T = ROOT.parent / '_shared/menu'
SKIP = {'일'}  # 이 앱에서 「일」은 일요일 줄임 하나뿐(achievement_desk) — 표의 값은 work 라서 원고 번역을 둔다(uk 에 알림)
S = set(json.loads((ROOT / 'data/i18n/ui_src.json').read_text(encoding='utf-8'))['s'])
PH = re.compile(r'\{\d+\}'); HAN = re.compile('[가-힣]')
total = 0
for p in sorted((ROOT / 'data/i18n/tr').glob('*.json')):
    code = p.stem
    if code == 'es':
        continue
    tab = {}
    for q in (T / f'shared/{code}.json', T / f'app/es/{code}.json'):
        if q.exists():
            tab.update(json.loads(q.read_text(encoding='utf-8')))
    d = json.loads(p.read_text(encoding='utf-8'))
    s = d['s']; changed = added = bad = empty = 0
    for k in S:
        if k not in tab or k in SKIP:
            continue
        v = tab[k]
        if not v:
            empty += 1; continue
        if sorted(PH.findall(k)) != sorted(PH.findall(v)) or (HAN.search(v) and k != '언어 / Language'):
            bad += 1; print('  표 확인 필요', code, repr(k), repr(v)); continue
        if s.get(k) != v:
            changed += k in s; added += k not in s; s[k] = v
    p.write_text(json.dumps(d, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
    miss = len([k for k in S if k not in tab])
    total += changed + added
    print(f'{code}: 바꿈 {changed} · 새로 {added} · 비움 {empty} · 표에 없음 {miss} · 못 씀 {bad}')
print('전체', total, '/ 원문', len(S))
