#!/usr/bin/env python3
"""학습 자료 뜻풀이 번역 검사·합치기 — data/i18n/content_work/<코드>/<묶음>.json(번호순 문자열 배열) → data/i18n/content_tr/<코드>/<묶음>.json {한국어: 번역}.
  python3 tools/i18n/check_content.py <코드> <묶음>   → 「문제」 줄이 없고 「통과」가 나오면 끝."""
import json, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
code, chunk = sys.argv[1], sys.argv[2]
src = json.loads((ROOT / f'data/i18n/content_chunks/{chunk}.json').read_text(encoding='utf-8'))
tr = json.loads((ROOT / f'data/i18n/content_work/{code}/{chunk}.json').read_text(encoding='utf-8'))
if not isinstance(tr, list) or len(tr) != len(src): sys.exit(f'길이가 다름: 원본 {len(src)} · 번역 {len(tr) if isinstance(tr, list) else "배열 아님"}')
PH = re.compile(r'\{[^{}]*\}'); HAN = re.compile('[가-힣ㄱ-ㅎㅏ-ㅣ]'); bad = []; out = {}
phk = lambda x: '|' + x.rsplit('|', 1)[1] if '|' in x else x  # {낱말|번호} 색칠 표시는 번호만 견준다
for r, v in zip(src, tr):
    k = r['ko']; why = None
    if not isinstance(v, str): why = '문자열 아님'
    elif v and sorted(map(phk, PH.findall(k))) != sorted(map(phk, PH.findall(v))): why = '자리표가 다름'
    elif v and HAN.search(v): why = '한글이 남음(색칠 표시 {낱말|번호} 안의 낱말도 번역한다)'
    elif v and HAN.search(PH.sub('', v)): why = '한글이 남음'
    elif v and k.count('\n') != v.count('\n'): why = '줄바꿈 수가 다름'
    if why: bad.append((r['n'], why, k[:40])); v = ''
    out[k] = v
d = ROOT / f'data/i18n/content_tr/{code}'; d.mkdir(parents=True, exist_ok=True)
(d / f'{chunk}.json').write_text(json.dumps(out, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
for b in bad: print('문제', *b)
print(code, chunk, '번역', sum(1 for v in out.values() if v), '빈 값', sum(1 for v in out.values() if not v), '통과' if not bad else f'문제 {len(bad)}')
