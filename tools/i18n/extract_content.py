#!/usr/bin/env python3
"""학습 자료 뜻풀이 뽑기 — assets/data 의 한국어 뜻풀이·설명을 번역 원본 `data/i18n/content_src/<갈래>.json` 으로.

  python3 tools/i18n/extract_content.py

· 갈래 차례 = 배우는 차례(L0 문장 → 문법 → … → 회화). 앞 갈래에 나온 문장은 뒤 갈래에서 뺀다.
· 한글 독음(rd·read·reading 등)·도구 메모(_meta)·낱말 칩(lemmas)·제외 사유(x)는 뽑지 않는다.
· 항목 = {"ko": 한국어, "vi": 같은 칸의 스페인어(칸 이름은 공용 도구와 맞춰 vi 그대로(있으면 — 번역할 때 뜻을 잡는 데 쓴다)}.
· 번역 원고 data/i18n/content_tr/<코드>/<갈래>.json {한국어: 번역} → tools/i18n/pack_content.py 가 서버 묶음으로.
"""
import glob
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / 'assets/data'
HAN = re.compile('[가-힣]')
VI = re.compile('[a-zA-ZáéíóúüñÁÉÍÓÚÜÑ]')
SKIP = {'rd', 'rd_n', 'rd_f', 'read', 'reading', '_meta', 'lemmas', 'lemmas_f', 'x', 'draft', 'review'}
CTX = ('es', 'tl', 'tx', 'word', 'text', 'tl_f', 'phrase', 'q', 'a', 'inf')
AREAS = ['sentences', 'grammar', 'vocab', 'freq', 'opi', 'dialogues']


def walk(o, out, key=''):
    if isinstance(o, dict):
        ctx = next((o[k] for k in CTX if isinstance(o.get(k), str) and VI.search(o[k]) and not HAN.search(o[k])), '')
        for k, v in o.items():
            if k in SKIP: continue
            if isinstance(v, str):
                # 여성판 뜻(ko_f 등)은 여성판 스페인어(tl_f)와 짝짓는다 — 남성판 tl 과 짝지으면 이름·성이 어긋난다
                c = o['tl_f'] if k.endswith('_f') and isinstance(o.get('tl_f'), str) else ctx
                if HAN.search(v): out.append((v, c))
            else:
                walk(v, out, k)
    elif isinstance(o, list):
        for v in o:
            if isinstance(v, str):
                if HAN.search(v): out.append((v, ''))
            else:
                walk(v, out, key)


def main():
    seen, dst = set(), ROOT / 'data/i18n/content_src'
    dst.mkdir(parents=True, exist_ok=True)
    for a in AREAS:
        files = [DATA / a] if a.endswith('.json') else sorted(Path(p) for p in glob.glob(str(DATA / a / '**/*.json'), recursive=True))
        out = []
        for p in files:
            walk(json.loads(p.read_text(encoding='utf-8')), out)
        if a == 'freq':  # 절벽 단어 뜻(낱말표 csv, 2,000위까지 화면에 나옴) + 앱 안 커리큘럼 단계 설명
            import csv
            out += [(r['ko'], r['word']) for r in csv.DictReader((DATA / 'freq/lang_es_top.csv').open(encoding='utf-8')) if int(r['rank']) <= 2000 and HAN.search(r.get('ko') or '')]
            walk(json.loads((ROOT / 'assets/curriculum_es.json').read_text(encoding='utf-8')), out)
        rows = []
        for ko, vi in out:
            if ko in seen: continue
            seen.add(ko); rows.append({'ko': ko, 'vi': vi} if vi else {'ko': ko})
        name = a.replace('.json', '')
        (dst / f'{name}.json').write_text(json.dumps(rows, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
        print(f'{name}: {len(rows)}문장 · {sum(len(r["ko"]) for r in rows):,}글자 · 스페인어 짝 {sum("vi" in r for r in rows)}')


if __name__ == '__main__':
    main()
