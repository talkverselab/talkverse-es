#!/usr/bin/env python3
"""새 회화 원고(data/review/newconv/src/*.txt) → 편 JSON(data/review/newconv/ep/<id>.json).
원고 한 편:
  # id | 레벨 | 주제 | 제목 | 장면 | B 이름(설명) | 말투
  1 B: 스페인어 / 한국어 / 감정 [/ F: 여성판]
  표현: 표현 = 쉬운 스페인어 풀이 / 한국어 뜻      (여러 줄)
  받아쓰기: 2,5
  녹음: 4
검사: 턴 수·턴 길이(레벨 한도)·굵게 표시한 표현이 대사에 있는지·역부호."""
import glob, json, os, re, sys
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); os.chdir(R)
LIM = {'L1': (8, 10, 8), 'L2': (10, 12, 12), 'L3': (12, 14, 16), 'L4': (13, 16, 22)}
EMO = set('neutral polite stiff cheerful amused teasing excited surprised shout annoyed sad worried flustered shy gentle'.split())
plain = lambda s: s.replace('**', '')
def chunks(s):
    p = [x.strip() for x in re.findall(r'[^,.!?…]+[,.!?…]*\s*', plain(s)) if x.strip()]
    out = []
    for x in p:                       # 두 낱말 이하 조각은 앞 조각에 붙인다
        if out and len(x.split()) <= 1 and not x.startswith(('¿', '¡')): out[-1] += ' ' + x
        else: out.append(x)
    return out
bad = 0; n = 0
for f in sorted(glob.glob('data/review/newconv/src/*.txt')):
    for blk in re.split(r'\n(?=# )', open(f, encoding='utf-8').read().strip()):
        L = [l for l in blk.split('\n') if l.strip()]
        i, lv, th, title, scene, b, reg = [x.strip() for x in L[0][1:].split('|')]
        bn, bnote = re.match(r'(.+?)\((.*)\)$', b).groups() if '(' in b else (b, '')
        ep = {'id': i, 'level': lv, 'theme': th, 'title': title, 'scene': scene, 'speakers': {'A': '{name}', 'B': bn}, 'partner_note': bnote,
              'register': reg, 'expressions': [], 'turns': [], 'draft': 'claude'}
        err = []
        for l in L[1:]:
            m = re.match(r'(\d+) ([AB]): (.+)$', l)
            if m:
                parts = [x.strip() for x in m[3].split(' / ')]
                tl, ko, emo = parts[0], parts[1], parts[2]
                t = {'num': int(m[1]), 'speaker': m[2], 'tl': tl, 'ko': ko, 'emotion': emo, 'chunks': chunks(tl)}
                if len(parts) > 3 and parts[3].startswith('F:'): t['tl_f'] = parts[3][2:].strip()
                if emo not in EMO: err.append(f'{m[1]} 감정 {emo}')
                if len(plain(tl).split()) > LIM[lv][2]: err.append(f'{m[1]} 길이 {len(plain(tl).split())}')
                if tl.count('¿') != tl.count('?') or tl.count('¡') != tl.count('!'): err.append(f'{m[1]} 역부호')
                ep['turns'].append(t)
            elif l.startswith('표현:'):
                e, rest = l[3:].split(' = ', 1); d, ko = rest.split(' / ', 1)
                ep['expressions'].append({'es': e.strip(), 'def': d.strip(), 'ko': ko.strip()})
            elif l.startswith('받아쓰기:'):
                for k in l[5:].split(','): ep['turns'][int(k) - 1]['dict'] = True
            elif l.startswith('녹음:'): ep['turns'][int(l[3:]) - 1]['hook'] = True
            else: err.append('모르는 줄 ' + l[:20])
        nt = len(ep['turns'])
        if not LIM[lv][0] <= nt <= LIM[lv][1]: err.append(f'턴 수 {nt}')
        if [t['num'] for t in ep['turns']] != list(range(1, nt + 1)): err.append('번호')
        body = ' '.join(t['tl'] for t in ep['turns']).lower()
        for e in ep['expressions']:
            if '**' + e['es'].lower() not in body.replace('**¡', '¡**').replace('**¿', '¿**') and e['es'].lower() not in plain(body): err.append('표현 없음 ' + e['es'])
        if sum(t.get('dict', False) for t in ep['turns']) != 2 or sum(t.get('hook', False) for t in ep['turns']) != 1: err.append('받아쓰기·녹음 표시')
        if err: bad += 1; print(i, err)
        json.dump(ep, open(f'data/review/newconv/ep/{i}.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1); n += 1
print(f'{n}편, 문제 있는 편 {bad}')
