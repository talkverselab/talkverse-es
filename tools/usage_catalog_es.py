#!/usr/bin/env python3
"""화면 열람 기록의 화면 목록을 tool/usage_catalog.json 으로 내보낸다(USAGE_LOG.md §앱 5).
  python3 tools/usage_catalog_es.py [빌드 번호]
ID 는 lib/services/usage.dart, tier 는 lib/data/entitlement.dart 와 같은 기준:
  회화 = 편 id, 무료 = 편 파일의 free 표시(첫 단계 절반 · 그 뒤 단계 다섯 편씩). 자주 쓰는 문장 = l0/day<일차>(20문장씩), 무료. 언어감각 = sense/<회 id>, 무료 = 앞 freeSenseLevels 급(내용 없는 회·급은 뺌).
회화·언어감각이 늘거나 잠금 범위가 바뀌면 다시 내고 uk 에 알린다(올리기는 uk)."""
import glob, json, os, re, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
J = lambda p: json.load(open(p, encoding='utf-8'))
C = J(f'{R}/assets/curriculum_es.json')
free = {i for s in C['stages'] if s.get('free', s['n'] == 1) for i in s['dialogueIds']}
pages = []
for f in sorted(glob.glob(f'{R}/assets/data/dialogues/R*/*/*.json')):
    d = J(f)
    pages.append({'page': d['id'], 'tier': 'free' if d.get('free') else 'pro', 'title': d.get('title') or d['id']})
i = 0
for lv in J(f'{R}/assets/data/grammar/sense_course.json')['levels']:
    ls = [l for l in lv.get('lessons') or [] if l.get('sentences') or l.get('points')]
    if not any(l.get('kind') != 'ref' for l in ls):
        continue
    for l in ls:
        pages.append({'page': f"sense/{l['id']}", 'tier': 'free' if i < C['freeSenseLevels'] else 'pro', 'title': f"{re.sub('^L', 'S', lv['id'])} {l.get('title', '')}".strip()})
    i += 1
n = sum(len(s['sentences']) for s in J(f'{R}/assets/data/sentences/es_l0_sentences.json')['sets'])
for d in range(1, -(-n // 20) + 1):
    pages.append({'page': f'l0/day{d}', 'tier': 'free', 'title': f'자주 쓰는 문장 {d}일차'})
assert all(re.fullmatch(r'[\w./:#-]{1,120}', p['page'], re.A) for p in pages)
assert len({p['page'] for p in pages}) == len(pages), '겹치는 화면 ID'
out = {'pages': pages}
if len(sys.argv) > 1:
    out = {'build': int(sys.argv[1]), **out}
json.dump(out, open(f'{R}/tool/usage_catalog.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('화면', len(pages), {t: sum(p['tier'] == t for p in pages) for t in ('free', 'pro')})
