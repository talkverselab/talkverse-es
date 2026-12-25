import json,os,re,subprocess,sys
from concurrent.futures import ThreadPoolExecutor
S='/private/tmp/claude-501/s/848220173317/scratchpad/mean/'
N={'en':'English','ja':'Japanese','zh-Hant':'Traditional Chinese (Taiwan)','th':'Thai','id':'Indonesian','ms':'Malay','fil':'Filipino (Tagalog)','my':'Burmese','km':'Khmer','lo':'Lao','hi':'Hindi','uz':'Uzbek (Latin)','kk':'Kazakh (Cyrillic)','mn':'Mongolian (Cyrillic)','vi':'Vietnamese','pt':'Portuguese (Brazil)','de':'German','fr':'French','it':'Italian','nl':'Dutch'}
def run(a):
    c,h=a; out=f'{S}{c}_{h}.out.json'
    if os.path.exists(out): return f'{c}_{h} skip'
    T=json.load(open(S+c+'.json')); m=(len(T)+1)//2; idx=range(0,m) if h==0 else range(m,len(T))
    tab='\n'.join(f'{i}\t{T[i][0]}\t{T[i][1]}\t{T[i][2]}' for i in idx)
    p=f"""스페인어 학습 앱의 낱말 뜻 표를 검사한다. 줄 = 번호 · 스페인어 낱말 · 한국어 뜻 · {N[c]} 번역(학습자가 보는 뜻). 번역은 한국어 뜻만 보고 만들어, 한국어 동음이의어 때문에 다른 뜻으로 옮겨진 것이 섞여 있다(예: nieve 눈 → eye, fiebre 열 → ten, puente 다리 → leg).
**모든 줄을 하나씩** 스페인어 낱말과 {N[c]} 번역을 견주어 **틀린 것만** 뽑는다: 스페인어 낱말의 뜻이 아닌 말, 품사가 어긋나 오해하게 하는 것, 이웃 줄과 뒤바뀐 것, 다른 언어(한국어·영어 등)가 섞인 것, 뜻 없는 말, 번역어가 {N[c]} 에 없는 말이거나 철자가 틀린 것.
두는 것: 표현만 다르거나 덜 자연스러운 것, 여러 뜻 가운데 하나만 적은 것, 낱말이 스페인어에서 드문 것, 활용형을 기본형으로 적은 것. 애매하면 뽑지 않는다.
도구는 쓰지 않는다. 답은 JSON 배열 하나만(앞뒤 글·울타리 없이): [{{"n":번호,"fix":"바른 {N[c]} 뜻(지금 번역과 같은 꼴로 짧게)","why":"까닭 한국어로 짧게"}}]. 없으면 [].

{tab}
"""
    env=dict(os.environ,CLAUDE_CONFIG_DIR=os.path.expanduser('~/.claude-debug'))
    r=subprocess.run([os.path.expanduser('~/.local/bin/claude'),'-p','--model','claude-opus-5-6','--output-format','json'],input=p,capture_output=True,text=True,cwd=S,env=env,timeout=3000)
    try:
        j=json.loads(r.stdout); assert any('opus-5-6' in k for k in j['modelUsage']),j['modelUsage'].keys()
        A=json.loads(re.search(r'\[.*\]',j['result'],re.S).group(0)); assert all(x['n'] in idx for x in A)
    except Exception as e: return f'{c}_{h} 실패 {e!r} {r.stdout[:200]} {r.stderr[:200]}'
    json.dump(A,open(out,'w'),ensure_ascii=False,indent=0); return f'{c}_{h} {len(A)}'
with ThreadPoolExecutor(4) as ex:
    for x in ex.map(run,[(c,h) for c in N for h in (0,1)]): print(x,flush=True)
