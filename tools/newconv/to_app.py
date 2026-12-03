#!/usr/bin/env python3
"""새 회화 확정본(data/review/newconv/final/)을 앱 자료로 옮기고 커리큘럼 단계를 L1~L4 네 단계로 다시 짠다.
  python3 tools/newconv/to_app.py
- 편 파일: assets/data/dialogues/R<1~3>/<island>/<id>.json (새 L1·L2·L3 → R1·R2·R3 폴더, 주제 meet→friends · shop→life · taste→culture)
- 본문의 굵은 표시(**)는 떼고 그 말을 tags 의 expr: 로 남긴다. 독음 rd 는 tools/rd_es.py. 원본에만 두는 칸(src·base·alt·written_by …)은 싣지 않는다.
- 단계: 1 = L1(옛 1 + 새 45) · 2 = L2(옛 20 + 새 45) · 3 = L3(새 40) · 4 = L4(옛 41). 무료 = 1단계 절반 · 2~4단계 다섯 편씩(편 파일 free).
"""
import glob, json, os, re, sys
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); os.chdir(R)
sys.path.insert(0, 'tools')
from rd_es import rd
ISL = {'friends': 'friends', 'love': 'love', 'meet': 'friends', 'shop': 'life', 'taste': 'culture', 'work': 'work'}
EMO = {'friends': '🤝', 'love': '💘', 'meet': '👋', 'shop': '🛍️', 'taste': '🎵', 'work': '💼'}
MALE = {'Diego', 'Javi', 'Camarero', 'Vecino', 'Monitor', 'Agente', 'Chef', 'Vendedor', 'Jefe', 'Desconocido', 'Mecánico', 'Tío', 'Empleado',
        'Taxista', 'Casero', 'Alguien', 'Don Luis', 'Turista', 'Guardia', 'Señor', 'Padre', 'Mateo'}
strip = lambda s: s.replace('**', '')
def turn(t):
    o = {'num': t['num'], 'speaker': t['speaker'], 'tl': strip(t['tl']), 'rd': rd(strip(t['tl'])), 'ko': t['ko']}
    if t.get('tl_f'): o['tl_f'] = strip(t['tl_f']); o['rd_f'] = rd(o['tl_f'])
    if t.get('ko_f'): o['ko_f'] = t['ko_f']
    ex = re.findall(r'\*\*(.+?)\*\*', t['tl'])
    o['note'] = ''; o['tags'] = ['expr:' + e.lower() for e in ex]; o['new'] = []; o['emotion'] = t.get('emotion', 'neutral')
    return o
new = {}
for f in sorted(glob.glob('data/review/newconv/final/*.json')):
    e = json.load(open(f, encoding='utf-8')); lv = int(e['level'][1]); th = e['theme']
    d = {'id': e['id'], 'region': f'R{lv}', 'island': ISL[th], 'kind': 'short' if lv == 1 else 'long', 'title': e['title'], 'emoji': EMO[th],
         'scene': e['scene'], 'speakers': e['speakers']}
    if e.get('speakers_f'): d['speakers_f'] = e['speakers_f']
    b = e['speakers'].get('B', '')
    d['genders'] = {'B': 'male' if b in MALE else 'female'}
    if e.get('speakers_f'): d['genders_f'] = {'B': 'male' if e['speakers_f']['B'] in MALE else 'female'}
    d['register'] = e.get('register', 'casual'); d['purpose'] = [th]; d['domain'] = [th]
    d['expressions'] = [x['es'] for x in e.get('expressions', [])]; d['expr_notes'] = e.get('expressions', [])
    d['turns'] = [turn(t) for t in e['turns']]
    new[e['id']] = (lv, th, d)
# 단계
KEEP = json.load(open('data/review/newconv/old_levels.json', encoding='utf-8'))
cur = json.load(open('assets/curriculum_es.json', encoding='utf-8'))
old_order = [i for s in cur['stages'] for i in s['dialogueIds'] if i not in new]
TH = ['meet', 'friends', 'taste', 'shop', 'work', 'love']
def inter(lv):   # 주제를 돌아가며 섞는다
    ids = [i for i, (l, _, _) in new.items() if l == lv]
    return sorted(ids, key=lambda i: (int(i.rsplit('_', 1)[1]), TH.index(new[i][1])))
st = {1: inter(1) + [i for i in old_order if KEEP.get(i) == 1], 2: inter(2) + [i for i in old_order if KEEP.get(i) == 2], 3: inter(3),
      4: [i for i in old_order if KEEP.get(i, 4) == 4]}
DESC = {1: '짧은 대화로 말문 트기 — 인사·약속·가게', 2: '친구를 사귀는 긴 대화 — 연애·여행·일', 3: '일상 회화 — 장면이 있는 긴 대화', 4: '원하는 분야의 이야기 — 주제별 긴 대화'}
tpl = cur['stages'][0]
cur['stages'] = [{**tpl, 'n': n, 'title': f'{n}단계', 'desc': DESC[n], 'dialogueIds': st[n], 'free': n == 1} for n in (1, 2, 3, 4)]
cur['rev'] = cur['rev'] + 1 if '--keep-rev' not in sys.argv else cur['rev']
json.dump(cur, open('assets/curriculum_es.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
free = set(st[1][:(len(st[1]) + 1) // 2]) | {i for n in (2, 3, 4) for i in st[n][:5]}
json.dump({'rule': 'L0 전부 · 1단계 절반 · 2~4단계 다섯 편씩(2026-12-03 새 회화 반영)', 'free': sorted(free)}, open('data/review/free_episodes_es.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
# 쓰기: 새 편 + 옛 편의 free 표시 다시
for i, (lv, th, d) in new.items():
    if i in free: d = {'id': d['id'], 'free': True, **{k: v for k, v in d.items() if k != 'id'}}
    p = f"assets/data/dialogues/R{lv}/{d['island']}/{i}.json"; os.makedirs(os.path.dirname(p), exist_ok=True)
    json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
for f in glob.glob('assets/data/dialogues/R*/*/*.json'):
    d = json.load(open(f, encoding='utf-8'))
    if d['id'] in new: continue
    was = d.get('free') is True; now = d['id'] in free
    if was != now:
        d.pop('free', None)
        if now: d = {'id': d['id'], 'free': True, **{k: v for k, v in d.items() if k != 'id'}}
        json.dump(d, open(f, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('새 편', len(new), '· 단계', {n: len(v) for n, v in st.items()}, '· 무료', len(free), '· 커리큘럼 rev', cur['rev'])
