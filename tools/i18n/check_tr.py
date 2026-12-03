#!/usr/bin/env python3
"""번역 담당이 쓴 번호순 번역(data/i18n/work/<코드>.json = 문자열 배열, 원본과 같은 길이)을 검사하고 번역 원고 data/i18n/tr/<코드>.json 으로 합친다.
  python3 tools/i18n/check_tr.py <코드>   → 문제 줄을 알리고, 문제가 없으면 「통과」와 함께 원고를 쓴다(문제가 있어도 원고는 쓰되 그 줄은 빈 값)."""
import json, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
code = sys.argv[1]
src = json.loads((ROOT / 'data/i18n/ui_src.json').read_text(encoding='utf-8'))['s']
tr = json.loads((ROOT / f'data/i18n/work/{code}.json').read_text(encoding='utf-8'))
if not isinstance(tr, list) or len(tr) != len(src): sys.exit(f'길이가 다름: 원본 {len(src)} · 번역 {len(tr) if isinstance(tr, list) else "배열 아님"}')
PH = re.compile(r'\{\d+\}'); HAN = re.compile('[가-힣]'); bad = []; out = {}
for i, (k, v) in enumerate(zip(src, tr)):
    why = None
    if not isinstance(v, str): why = '문자열 아님'
    elif v and sorted(PH.findall(k)) != sorted(PH.findall(v)): why = '자리표가 다름'
    elif v and HAN.search(v) and k != '언어 / Language': why = '한글이 남음'
    elif v and k.count('\n') != v.count('\n'): why = '줄바꿈 수가 다름'
    if why: bad.append((i, why, k[:40])); v = ''
    out[k] = v
(ROOT / f'data/i18n/tr/{code}.json').write_text(json.dumps({'s': out}, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
days = [out.get(k, '') for k in '월화수목금토일']
if len(set(days)) != 7 or not all(days): bad.append((-1, '요일 일곱 개가 비었거나 겹침', ' '.join(days)))
for b in bad: print('문제', *b)
print(code, '번역', sum(1 for v in out.values() if v), '빈 값', sum(1 for v in out.values() if not v), '통과' if not bad else f'문제 {len(bad)}')
