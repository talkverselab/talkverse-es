#!/usr/bin/env python3
"""바꿔 말한 문장 검토·선택. 저장하는 본문은 모델 변형(조금 고쳐도 됨), 통과한 변형이 없는 줄만 밑글.
  python3 tools/newconv/review.py list [id…]   # 아직 결정 안 한 편을 줄마다 밑글 | 변형1 | 변형2 로 보임(자동 걸러진 것은 ✗ 이유)
  python3 tools/newconv/review.py apply        # 결정(data/review/newconv/pick.tsv)대로 final/<id>.json 을 씀
결정 파일 한 줄: id<TAB>줄<TAB>1|2|0<TAB>[고친 문장]<TAB>[F: 여성판]   — 적지 않은 줄은 자동 선택(걸러지지 않은 첫 변형, 핵심 표현이 남은 것 우선)."""
import glob, json, os, re, sys
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); os.chdir(R)
D = 'data/review/newconv/'; LIM = {'L1': 9, 'L2': 13, 'L3': 17, 'L4': 23}
OKCH = re.compile(r"^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ0-9 ¿?¡!.,;:…'\"«»()\-–—{}]+$")
LATAM = re.compile(r'\b(celular|carro|ahorita|computadora|jugo|chévere|ustedes|plata|acá|platicar|manejar|departamento|boleto|papa|chamba|vos)\b', re.I)
plain = lambda s: s.replace('**', '')
def flaws(v, t, ep, k=0):
    f = []; o = plain(t['tl'])
    h = hard(ep['id'], t['num'], k, ep['level']) if k else []
    if h: f.append('레벨:' + '·'.join(h))
    if not OKCH.match(v): f.append('글자')
    if ('{name}' in o) != ('{name}' in v): f.append('이름')
    if v.count('¿') != v.count('?') or v.count('¡') != v.count('!'): f.append('부호')
    if len(v.split()) > LIM[ep['level']]: f.append('길이')
    if v.strip().lower() == o.strip().lower(): f.append('같음')
    if LATAM.search(v) and not LATAM.search(o): f.append('중남미')
    return f
VW = json.load(open(D + 'var_words.json', encoding='utf-8')) if os.path.exists(D + 'var_words.json') else {}
import csv
RANK = {r['word']: i + 1 for i, r in enumerate(csv.DictReader(open('data/freq/es_lemma_freq.csv', encoding='utf-8')))}
CUT = {'L1': 218, 'L2': 794, 'L3': 1024, 'L4': 1339}
def hard(i, n, k, lv):          # 밑글에 없던 레벨 밖 낱말(원형)
    b = set(VW.get(f'{i}#{n}#0', {})); return [w for w in VW.get(f'{i}#{n}#{k}', {}) if w not in b and not w.startswith('#') and RANK.get(w, 10**9) > CUT[lv]]
def keeps(v, t): return all(x.lower() in v.lower() for x in re.findall(r'\*\*(.+?)\*\*', t['tl']))
def load(i):
    ep = json.load(open(f'{D}ep/{i}.json', encoding='utf-8')); raw = json.load(open(f'{D}para_raw/{i}.json', encoding='utf-8'))
    return ep, {int(r['n']): [str(x).replace('**', '').strip() for x in r.get('v', [])][:2] for r in raw}
PICK = {}
if os.path.exists(D + 'pick.tsv'):
    for l in open(D + 'pick.tsv', encoding='utf-8'):
        p = l.rstrip('\n').split('\t')
        if len(p) >= 3: PICK[(p[0], int(p[1]))] = p[2:]
ids = [os.path.basename(f)[:-5] for f in sorted(glob.glob(D + 'para_raw/*.json')) if open(f, encoding='utf-8').read(4) != 'HOLD']
if sys.argv[1] == 'lemmas':      # 변형과 밑글을 낱말 세는 기계로 보내 원형을 받아 둔다
    import subprocess
    L = []
    for i in ids:
        ep, V = load(i)
        for t in ep['turns']:
            for k, v in enumerate([plain(t['tl'])] + V.get(t['num'], [])):
                L.append(json.dumps({'id': f"{i}#{t['num']}#{k}", 'kind': 'var', 'region': ep['level'], 'text': v.replace('{name}', 'Alex')}, ensure_ascii=False) + '\n')
    tmp = '/private/tmp/claude-501/es_var.jsonl'; open(tmp, 'w', encoding='utf-8').writelines(L)
    subprocess.run(['ssh', 'gx10', 'cp es_freq/es_texts.jsonl es_freq/es_texts.keep'], check=True)
    subprocess.run(['scp', '-q', tmp, 'gx10:es_freq/es_texts.jsonl'], check=True)
    subprocess.run(['ssh', 'gx10', 'cd es_freq && venv/bin/python merge.py es es_core_news_md | tail -1; cp es/texts_words.json es/var_words.json; mv es_texts.keep es_texts.jsonl'], check=True)
    subprocess.run(['scp', '-q', 'gx10:es_freq/es/var_words.json', tmp + '.out'], check=True)
    json.dump({t['id']: t['words'] for t in json.load(open(tmp + '.out', encoding='utf-8'))}, open(D + 'var_words.json', 'w', encoding='utf-8'), ensure_ascii=False)
    print('원형 받음', len(L))
elif sys.argv[1] == 'list':
    want = sys.argv[2:] or [i for i in ids if not os.path.exists(f'{D}final/{i}.json')]
    for i in want:
        ep, V = load(i); print(f"## {i} [{ep['level']}] {ep['title']}")
        for t in ep['turns']:
            vs = V.get(t['num'], []); out = []
            for k, v in enumerate(vs, 1):
                f = flaws(v, t, ep, k); out.append(('✗' + ','.join(f) + ' ' if f else ('' if keeps(v, t) else '○ ')) + v)
            print(f"{t['num']}{'f' if t.get('tl_f') else ''} {t['tl']} | " + ' | '.join(out))
else:
    os.makedirs(D + 'final', exist_ok=True); st = {'gemma': 0, 'gemma_edit': 0, 'base': 0}; drop = 0; tot = 0
    for i in ids:
        ep, V = load(i)
        for t in ep['turns']:
            vs = V.get(t['num'], []); good = [v for k, v in enumerate(vs, 1) if not flaws(v, t, ep, k)]; tot += len(vs)
            p = PICK.get((i, t['num'])); t['base'] = t['tl']; fem = None
            if p:
                k = int(p[0]); rest = [x for x in p[1:] if x]
                fem = next((x[2:].strip() for x in rest if x.startswith('F:')), None); ed = next((x for x in rest if not x.startswith('F:')), None)
                if k == 0 and not ed: src, tl, alts = 'base', t['tl'], []
                elif ed: src, tl, alts = 'gemma_edit', ed, []
                else: src, tl, alts = 'gemma', vs[k - 1], []      # 손으로 고른 줄은 다른 변형을 남기지 않는다
            elif good:
                g = [v for v in good if keeps(v, t)]      # 핵심 표현(굵게)이 있는 줄은 그 표현이 남은 변형만
                if g: src, tl, alts = 'gemma', g[0], g[1:]
                else: src, tl, alts = 'base', t['tl'], []
            else: src, tl, alts = 'base', t['tl'], []
            if src != 'base':
                for x in re.findall(r'\*\*(.+?)\*\*', t['base']):       # 남아 있는 핵심 표현은 다시 굵게
                    tl = re.sub(re.escape(x), lambda m: '**' + m.group(0) + '**', tl, count=1, flags=re.I)
                if t.get('tl_f'):
                    if fem: t['tl_f'] = fem
                    else: src, tl, alts = 'base', t['base'], []      # 성별판이 있는 줄은 여성판을 같이 정하지 않으면 밑글 그대로
            t['tl'] = tl; t['src'] = src; t['alt'] = alts; st[src] += 1; drop += len(vs) - len(alts) - (src != 'base')
        json.dump(ep, open(f'{D}final/{i}.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(f"편 {len(ids)} · 줄 {sum(st.values())}: 변형 그대로 {st['gemma']} · 변형 고침 {st['gemma_edit']} · 밑글 둠 {st['base']} · 받은 변형 {tot} 중 버림 {drop}")
