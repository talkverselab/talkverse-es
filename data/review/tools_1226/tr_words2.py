#!/usr/bin/env python3
"""es 뜻풀이 남은 번역 — 언어마다 claude -p (Opus 5.6) 새 프로세스로 한 묶음씩, 차례로."""
import json, os, re, subprocess, sys
ES = os.path.expanduser('~/talkverse/es'); S = os.path.dirname(os.path.abspath(__file__))
CHUNK = sys.argv[1]; LANGS = sys.argv[2].split(',')
NAMES = {'en':'English','ja':'Japanese','zh-Hant':'Traditional Chinese (Taiwan)','th':'Thai','id':'Indonesian','ms':'Malay','fil':'Filipino (Tagalog)','my':'Burmese (Myanmar)','km':'Khmer','lo':'Lao','hi':'Hindi','uz':'Uzbek (Latin script)','kk':'Kazakh (Cyrillic)','mn':'Mongolian (Cyrillic)','vi':'Vietnamese','pt':'Portuguese (Brazil)','de':'German','fr':'French','it':'Italian','nl':'Dutch'}
brief = open(f'{ES}/data/i18n/TRANSLATE_CONTENT_BRIEF.md', encoding='utf-8').read()
items = json.load(open(f'{ES}/data/i18n/content_chunks/{CHUNK}.json', encoding='utf-8'))
for code in LANGS:
    out = f'{ES}/data/i18n/content_work/{code}/{CHUNK}.json'
    if os.path.exists(out): print(code, 'skip(있음)', flush=True); continue
    p = (f"아래 지침대로 한국어 뜻풀이를 **{NAMES[code]}** (코드 {code}) 로 번역한다. 도구는 쓰지 말고 글로만 답한다.\n"
         f"지침 중 파일 쓰기·검사 명령·보고 부분은 무시한다 — 그 대신 **JSON 배열 하나만** 출력한다: 길이 {len(items)}, i 번째 칸 = n=i 항목의 번역 문자열. 앞뒤 설명·코드 울타리 없이 배열만.\n이번 항목은 모두 **낱말 뜻**이다(vi 칸 = 그 스페인어 낱말). 괄호 속 풀이는 한국어 동음이의어를 가르려고 단 것이라, 대상 언어에서 뜻이 또렷하면 옮기지 않는다(예: 병(음료를 담는) → bottle, 눈(하늘에서 내리는) → snow, 안녕(작별) → goodbye). 말투·지역 표시(멕시코 입말 등), enterarse·sin embargo 풀이는 남긴다. (재귀)·(복수)·(감탄)·(입말)·(~와 함께) 같은 쓰임 표시와 「/」로 나눈 뜻은 하나도 빼지 말고 옮긴다. 한국어 뜻이 동음이의어면 반드시 스페인어 낱말의 뜻으로 옮긴다. 스페인어 낱말의 실제 뜻과 맞는지 꼭 확인한다.\n\n"
         f"=== 지침 ===\n{brief}\n\n=== 입력 항목 ({len(items)}개) ===\n{json.dumps(items, ensure_ascii=False)}\n")
    pf = f'{S}/work/{code}_{CHUNK}.prompt.txt'; open(pf, 'w', encoding='utf-8').write(p)
    rf = f'{S}/work/{code}_{CHUNK}.result.json'
    env = dict(os.environ)  # 이 세션의 계정 그대로
    with open(pf) as fi, open(rf, 'w') as fo:
        subprocess.run([os.path.expanduser('~/.local/bin/claude'), '-p', '--model', 'claude-opus-5-6', '--output-format', 'json'], stdin=fi, stdout=fo, cwd=f'{S}/work', env=env, timeout=3600)
    try:
        r = json.load(open(rf)); models = list((r.get('modelUsage') or {}).keys())
    except Exception as e:
        print(code, '결과 읽기 실패', e, flush=True); continue
    if not any('opus-5-6' in m for m in models):
        print(code, '모델 아님', models, flush=True); continue
    txt = r.get('result', ''); m = re.search(r'\[.*\]', txt, re.S)
    try:
        arr = json.loads(m.group(0))
    except Exception as e:
        print(code, 'JSON 실패', e, txt[:200], flush=True); continue
    os.makedirs(os.path.dirname(out), exist_ok=True)
    json.dump(arr, open(out, 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    c = subprocess.run(['/usr/bin/python3', 'tools/i18n/check_content.py', code, CHUNK], cwd=ES, capture_output=True, text=True)
    print(code, models, '|', (c.stdout or c.stderr).strip().splitlines()[-1], flush=True)
