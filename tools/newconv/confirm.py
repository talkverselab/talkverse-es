#!/usr/bin/env python3
"""새 회화 밑글 확정 — 바꿔쓰기를 거치지 않은 편은 밑글이 곧 본문이다.
ep/ 의 밑글에 직접 고친 줄(base_edit.json)을 얹어 final/ 에 쓴다. 이미 final/ 에 있는 편(바꿔쓰기 검토를 마친 편)은 건드리지 않는다.
연애 편은 상대 이름이 Marta 면 여성 학습자판 상대 이름(speakers_f)을 Mateo 로 넣는다.
  python3 tools/newconv/confirm.py"""
import glob, json, os
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); os.chdir(R)
D = 'data/review/newconv/'; OPS = json.load(open(D + 'base_edit.json', encoding='utf-8'))['ops']
n = ed = 0
for f in sorted(glob.glob(D + 'ep/*.json')):
    ep = json.load(open(f, encoding='utf-8')); i = ep['id']; out = f'{D}final/{i}.json'
    done = os.path.exists(out)
    if done: ep = json.load(open(out, encoding='utf-8'))
    if '_love_' in i and ep['speakers'].get('B') == 'Marta': ep['speakers_f'] = {'B': 'Mateo'}
    if not done:
        T = {t['num']: t for t in ep['turns']}; touched = set()
        for o in OPS:
            if o[0] != i: continue
            t = T[o[1]]; k = o[2]; base = t['tl']
            if k == 'swap': t['tl'], t['tl_f'] = t['tl_f'], t['tl']
            elif k == 'del': t.pop(o[3], None)
            elif k == 'set': t[o[3]] = o[4]
            elif k == 'sub':
                assert o[4] in t[o[3]], (o, t[o[3]]); t[o[3]] = t[o[3]].replace(o[4], o[5])
                if o[3] == 'tl': t['chunks'] = [c.replace(o[4], o[5]) for c in t.get('chunks', [])]
            elif k == 'fsub':
                src = t.get('tl_f') or t['tl']; assert o[4] in src, (o, src); t['tl_f'] = src.replace(o[4], o[5])
            if t['tl'] != base and k != 'swap': t.setdefault('base', base); touched.add(o[1])
        for t in ep['turns']: t['src'] = 'base_edit' if t['num'] in touched else 'base'
        n += 1; ed += len(touched)
    ep.pop('draft', None); ep['written_by'] = 'cg' if any(t.get('src', '').startswith('gemma') for t in ep['turns']) else 'c'  # c = 밑글 그대로 · cg = 밑글 + 바꿔쓰기
    json.dump(ep, open(out, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(f'밑글 확정 {n}편 · 본문을 고친 줄 {ed} · final/ {len(glob.glob(D + "final/*.json"))}편')
