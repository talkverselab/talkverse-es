#!/usr/bin/env python3
"""다른 앱 묶음에서 가져온 번역(work/<코드>_from_vi.json {번호: 번역}) + 새로 번역한 것(work/<코드>_new.json {번호: 번역}) → work/<코드>.json(번호순 배열) → check_tr.py.
  python3 tools/i18n/merge_partial.py <코드>"""
import json, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]; W = ROOT / 'data/i18n/work'; code = sys.argv[1]
n = len(json.loads((ROOT / 'data/i18n/ui_src.json').read_text(encoding='utf-8'))['s'])
have = json.loads((W / f'{code}_from_vi.json').read_text(encoding='utf-8')); new = json.loads((W / f'{code}_new.json').read_text(encoding='utf-8'))
todo = {str(r['n']) for r in json.loads((W / f'{code}_todo.json').read_text(encoding='utf-8'))}
miss = sorted(todo - set(map(str, new)), key=int)
if miss: print('아직 번역 안 된 번호', len(miss), miss[:20])
out = [new.get(str(i), have.get(str(i), '')) for i in range(n)]
(W / f'{code}.json').write_text(json.dumps(out, ensure_ascii=False, indent=0), encoding='utf-8')
sys.exit(subprocess.run([sys.executable, str(ROOT / 'tools/i18n/check_tr.py'), code]).returncode or (1 if miss else 0))
