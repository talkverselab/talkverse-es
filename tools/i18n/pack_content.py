#!/usr/bin/env python3
"""학습 자료 뜻풀이 번역 원고 → 서버 묶음.

  python3 tools/i18n/pack_content.py            # 묶음만 만들어 수를 본다(build/i18n_content/<코드>.json)
  python3 tools/i18n/pack_content.py --upload   # 서버 script/es/i18n_content/<코드>.json 에 올린다

원고 = data/i18n/content_tr/<코드>/*.json {한국어: 번역}. 앱(lib/core/ui_lang.dart)은 고른 언어의 묶음만 받아
화면 문구 묶음 뒤에 얹는다. 그래서 화면 문구와 같은 키는 뺀다(화면 문구가 이긴다).
`{name}` 이 든 문장은 앱이 이름을 넣은 뒤에 그리므로 틀(t)로 보낸다.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HAN = re.compile('[가-힣ㄱ-ㅎㅏ-ㅣ]')
PH = re.compile(r'\{[^{}]*\}')


def ph_key(x):
    # {낱말|번호} 색칠 표시는 안의 낱말이 번역되므로 번호만 견준다
    return '|' + x.rsplit('|', 1)[1] if '|' in x else x


def main():
    ui = set(json.loads((ROOT / 'data/i18n/ui_src.json').read_text(encoding='utf-8'))['s'])
    import csv
    words = {r['ko'] for r in csv.DictReader((ROOT / 'assets/data/freq/lang_es_top.csv').open(encoding='utf-8'))}  # 전부 — 2,000위 아래도 회화 낱말 칩에 나온다
    now_words, words = words, words | set(json.loads((ROOT / 'data/i18n/word_ko_old.json').read_text(encoding='utf-8')))  # 옛 빌드가 쓰는 옛 뜻도 c 에 남긴다
    out_dir = ROOT / 'build/i18n_content'
    out_dir.mkdir(parents=True, exist_ok=True)
    en_c = {}  # 영어 낱말 뜻(c) — 앱은 영어 c 를 먼저 깔고 고른 언어 c 를 얹으므로, 영어에만 있는 열쇠는 다른 언어 화면에 영어로 나온다
    for d in sorted((p for p in (ROOT / 'data/i18n/content_tr').iterdir() if p.is_dir()), key=lambda p: (p.name != 'en', p.name)):
        s, t, c, empty, han, ph = {}, [], {}, 0, 0, 0
        for p in sorted(d.glob('*.json')):
            for ko, tr in json.loads(p.read_text(encoding='utf-8')).items():
                if not tr: empty += 1; continue
                if HAN.search(PH.sub('', tr)): han += 1; continue
                if sorted(map(ph_key, PH.findall(ko))) != sorted(map(ph_key, PH.findall(tr))): ph += 1; continue
                if ko in ui:
                    # 화면 문구가 이긴다. 다만 낱말 뜻(freq)은 따로 실어 낱말 화면에서만 쓴다(「나」= Me / I)
                    if ko in words and not HAN.search(tr): c[ko] = tr
                    continue
                if '{name}' in ko:
                    t.append([ko.replace('{name}', '{0}'), tr.replace('{name}', '{0}')])
                else:
                    s[ko] = tr
        # 낱말 뜻만 따로 고친 것(data/i18n/word_fix) — 낱말 화면에서만 이기고 회화·화면 문구는 그대로
        fx = ROOT / f'data/i18n/word_fix/{d.name}.json'
        if fx.exists(): c.update(json.loads(fx.read_text(encoding='utf-8')))
        if d.name == 'en': en_c = c
        else:
            us = json.loads((ROOT / f'assets/data/i18n/{d.name}.json').read_text(encoding='utf-8'))['s']
            for ko in en_c.keys() - c.keys():
                v = us.get(ko) or s.get(ko)
                if not v: sys.exit(f'{d.name}: 「{ko}」 번역이 없어 영어로 나온다')
                c[ko] = v
        if d.name == 'en':
            # 영어 이름 틀은 영어 화면 문구 묶음(assets/data/i18n/en.json → 서버 i18n/en.json, 영어를 고른 사람만 읽음)에 싣는다.
            # 빌드 90 까지는 모든 언어가 영어 뜻풀이의 틀을 먼저 써서, 여기 두면 이름이 든 회화 문장이 영어로 나온다(12-26).
            up = ROOT / 'assets/data/i18n/en.json'
            u = json.loads(up.read_text(encoding='utf-8')); u['t'] = t
            up.write_text(json.dumps(u, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8')
            print(f'en: 이름 틀 {len(t)}개는 화면 문구 묶음에 — script_publish.py 를 먼저 올린 뒤 --upload'); t = []
        # 검사: 모든 낱말 뜻이 앱이 찾는 차례(c → 화면 문구 → 뜻풀이)로 낱말 번역 그대로 나오는가
        us = json.loads((ROOT / f'assets/data/i18n/{d.name}.json').read_text(encoding='utf-8'))['s']
        fixed = json.loads(fx.read_text(encoding='utf-8')) if fx.exists() else {}
        src = {k: v for p in sorted(d.glob('*.json')) for k, v in json.loads(p.read_text(encoding='utf-8')).items() if v}
        bad = [ko for ko in now_words if ko and (not (g := c.get(ko) or us.get(ko) or s.get(ko)) or g != (fixed.get(ko) or src.get(ko) or g))]
        if bad: sys.exit(f'{d.name}: 낱말 뜻이 없거나 다른 번역으로 나옴 {len(bad)} {bad[:8]}')
        f = out_dir / f'{d.name}.json'
        f.write_text(json.dumps({'s': s, 't': t, 'c': c}, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
        print(f'{d.name}: 문장 {len(s)} · 겹친 낱말 뜻 {len(c)} · 이름 틀 {len(t)} · 빈 값 {empty} · 한글 남아 뺌 {han} · 자리표 달라 뺌 {ph} · {f.stat().st_size // 1024}KB')
        if '--upload' in sys.argv:
            r = subprocess.run(['npx', '-y', 'wrangler@4', 'r2', 'object', 'put', f'talkverse-art/script/es/i18n_content/{d.name}.json', '--file', str(f),
                                '--content-type', 'application/json; charset=utf-8', '--remote'], cwd=ROOT, capture_output=True, text=True)
            if r.returncode != 0: sys.exit(f'올리기 실패 {d.name}\n{r.stdout[-300:]}{r.stderr[-300:]}')
            print('  올림')


if __name__ == '__main__':
    main()
