#!/usr/bin/env python3
"""새 회화까지 넣어 구간별 절벽 낱말 커버률을 센다.
내 글(옛 회화·L0 문장·새 회화 밑글, 변형을 골랐으면 고른 본문)을 낱말 세는 기계로 보내 원형으로 바꿔 받아 data/freq/es_texts_words.json 을 다시 만든다.
  python3 tools/newconv/coverage.py          # 다시 세고 표
  python3 tools/newconv/coverage.py --show   # 받아 둔 것으로 표만"""
import csv, glob, json, os, subprocess, sys
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); os.chdir(R)
OLD = os.path.expanduser('~/freq_recount/es_texts.jsonl'); OUT = 'data/freq/es_texts_words.json'
if '--show' not in sys.argv:
    L = [l for l in open(OLD, encoding='utf-8') if '"kind": "new"' not in l]
    for f in sorted(glob.glob('data/review/newconv/final/*.json')):
        ep = json.load(open(f, encoding='utf-8'))
        for t in ep['turns']:
            L.append(json.dumps({'id': ep['id'], 'kind': 'new', 'region': ep['level'], 'text': t['tl'].replace('**', '').replace('{name}', 'Alex')}, ensure_ascii=False) + '\n')
    tmp = '/private/tmp/claude-501/es_texts_new.jsonl'; os.makedirs(os.path.dirname(tmp), exist_ok=True); open(tmp, 'w', encoding='utf-8').writelines(L)
    subprocess.run(['scp', '-q', tmp, 'gx10:es_freq/es_texts.jsonl'], check=True)
    subprocess.run(['ssh', 'gx10', 'cd es_freq && venv/bin/python merge.py es es_core_news_md | tail -1'], check=True)
    subprocess.run(['scp', '-q', 'gx10:es_freq/es/texts_words.json', OUT], check=True)
W = [r['word'] for r in csv.DictReader(open('data/freq/es_lemma_freq.csv', encoding='utf-8'))]
C = [0, 38, 218, 794, 1024, 1339]; TX = json.load(open(OUT, encoding='utf-8'))
KEEP = json.load(open('data/review/newconv/old_levels.json', encoding='utf-8')) if os.path.exists('data/review/newconv/old_levels.json') else {}
def lv(t):
    if t['kind'] == 'l0': return 0
    if t['kind'] == 'new': return int(t['id'][1])
    return KEEP.get(t['id'], 4)
seen = [set() for _ in range(5)]; n = [0] * 5
for t in TX:
    k = lv(t); seen[k] |= {w for w in t['words'] if not w.startswith('#')}; n[k] += t['kind'] != 'l0'
print('구간  낱말  그 레벨까지 만남  %   편 수')
for i in range(5):
    band = W[C[i]:C[i + 1]]; cum = set().union(*seen[:i + 1]); hit = [w for w in band if w in cum]
    print(f'L{i}  {len(band):5} {len(hit):6} {100 * len(hit) / len(band):5.1f}%  {n[i]}')
    if '-v' in sys.argv and i in (1, 2, 3): print('   아직:', ' '.join(w for w in band if w not in cum))
