import json,os,re,subprocess
from concurrent.futures import ThreadPoolExecutor
S='/private/tmp/claude-501/s/848220173317/scratchpad/lemq/'
Q=json.load(open(S+'q.json')); K=6; m=-(-len(Q)//K)
def run(h):
    out=f'{S}{h}.out.json'
    if os.path.exists(out): return f'{h} skip'
    idx=range(h*m,min((h+1)*m,len(Q))); rows=[]; prev=None
    for i in idx:
        q=Q[i]
        if q[:2]!=prev: rows.append(f'\n[{q[0]} {q[1]}] {q[2]}  = {q[3]}'); prev=q[:2]
        rows.append(f'{i}\t{q[4]} → {q[5]} : {q[6] or "(단어장에 없음)"}')
    p=f"""스페인어 학습 앱의 회화 문장마다 「낱말 칩」이 달려 있다. 학습자가 문장의 낱말을 누르면 기본형과 그 뜻이 나온다. 분석기가 자동으로 붙여서 기본형이 틀린 것이 섞여 있다(예: ¿a qué hora cenas? 의 cenas → cena(저녁 식사) 는 틀림, cenar 가 맞다).
형식: [편 줄] 문장 = 한국어 뜻, 그 아래 번호⇥문장 속 형태 → 기본형 : 단어장 뜻.
**모든 칩을 하나씩** 보고 문제인 것만 뽑는다.
- "base": 이 문장에서 그 형태의 사전 기본형이 아니다(품사·동사 원형이 틀림, 스페인어에 없는 꼴 등). fix 에 바른 기본형(소문자, 대명사가 붙은 동사는 동사 원형만, 명사는 단수, 형용사는 남성 단수, 과거분사가 형용사로 쓰이면 형용사 남성 단수 꼴)을 적는다.
- "sense": 기본형은 맞지만 단어장 뜻이 이 문장의 뜻과 전혀 달라 학습자가 잘못 배운다(다의어의 다른 뜻). fix 에는 이 문장에서의 한국어 뜻을 짧게 적는다.
두는 것: 뜻이 조금 넓거나 좁은 것, 여성형·복수형 표시 차이, 단어장에 없지만 기본형이 맞는 것, 인사·감탄사를 표면형 그대로 둔 것, 과거분사를 형용사 꼴로 둔 것. 애매하면 뽑지 않는다.
도구는 쓰지 않는다. 답은 JSON 배열 하나만(앞뒤 글·울타리 없이): [{{"n":번호,"kind":"base|sense","fix":"…","why":"짧게"}}]. 없으면 [].
"""+'\n'.join(rows)
    env=dict(os.environ,CLAUDE_CONFIG_DIR=os.path.expanduser('~/.claude-debug'))
    r=subprocess.run([os.path.expanduser('~/.local/bin/claude'),'-p','--model','claude-opus-5-6','--output-format','json'],input=p,capture_output=True,text=True,cwd=S,env=env,timeout=3000)
    try:
        j=json.loads(r.stdout); assert any('opus-5-6' in k for k in j['modelUsage'])
        A=json.loads(re.search(r'\[.*\]',j['result'],re.S).group(0)); assert all(x['n'] in idx for x in A)
    except Exception as e: return f'{h} 실패 {e!r} {r.stdout[:200]}'
    json.dump(A,open(out,'w'),ensure_ascii=False,indent=0); return f'{h} {len(A)}'
with ThreadPoolExecutor(4) as ex:
    for x in ex.map(run,range(K)): print(x,flush=True)
for h in range(K):
    for x in json.load(open(f'{S}{h}.out.json')):
        q=Q[x['n']]; print(x['kind'],'|',q[4],'→',q[5],':',q[6],'>',x['fix'],'|',q[2][:70])
