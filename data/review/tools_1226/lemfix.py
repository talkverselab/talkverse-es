import sys,re,json,glob,csv,io,collections,difflib
S='/private/tmp/claude-501/s/848220173317/scratchpad/'
Q=json.load(open(S+'lemq/q.json'))
fx=collections.defaultdict(dict)
for h in range(6):
    for x in json.load(open(S+f'lemq/{h}.out.json')):
        q=Q[x['n']]
        if x['kind']!='base' or q[5]=='euros': continue
        fx[f'{q[0]}:{q[1]}'][q[4]]=None if x['fix'] in ('os','eso','lucía') else x['fix']
json.dump(dict(sorted(fx.items())),open('data/lemma_fix.json','w'),ensure_ascii=False,indent=0)
W={r['word'].lower() for r in csv.DictReader(open('assets/data/freq/lang_es_top.csv'))}
tok=lambda s:re.findall(r'\{[a-z_]+\}|\w+',s)
nb=nf=0; odd=[]
for f in sorted(glob.glob('assets/data/dialogues/R*/**/*.json',recursive=True)):
    s0=open(f,encoding='utf-8').read(); d=json.loads(s0); ch=False
    for t in d['turns']:
        if not t.get('lemmas'): continue
        m=fx.get(f"{d['id']}:{t['num']}",{})
        if m:
            new=[]
            for x in t['lemmas']:
                if x[0] in m:
                    nb+=1
                    if m[x[0]] is None: continue
                    x=[x[0],m[x[0]]]+x[2:]
                new.append(x)
            t['lemmas']=new; ch=True
        if t.get('tl_f'):
            has=lambda w,s:re.search(r'(?<!\w)'+re.escape(w.lower())+r'(?!\w)',s.lower())
            if all(has(x[0],t['tl_f']) for x in t['lemmas']): continue
            a,b=tok(t['tl']),tok(t['tl_f']); mp={}
            for op,i1,i2,j1,j2 in difflib.SequenceMatcher(None,a,b).get_opcodes():
                if op=='replace' and i2-i1==j2-j1:
                    for i,j in zip(range(i1,i2),range(j1,j2)): mp[a[i]]=b[j]
            out=[]
            for x in t['lemmas']:
                if has(x[0],t['tl_f']): out.append(x); continue
                w=mp.get(x[0])
                if not w: odd.append((d['id'],t['num'],x,t['tl_f'][:60])); continue
                base=x[1]
                if x[1] in('tío','chico','amigo','hijo','niño','novio','hermano','abuelo','compañero','muchacho'):
                    fem={'tío':'tía','chico':'chica','amigo':'amiga','hijo':'hija','niño':'niña','novio':'novia','hermano':'hermana','abuelo':'abuela','compañero':'compañera','muchacho':'muchacha'}[x[1]]
                    base=fem
                out.append([w,base]+x[2:]); odd.append((x[0],x[1],w,base))
            t['lemmas_f']=out; nf+=1; ch=True
    if ch:
        ind=1 if s0.startswith('{\n "') else None
        n=json.dumps(d,ensure_ascii=False,indent=1)+('\n' if s0.endswith('\n') else '')
        assert json.dumps(json.loads(s0),ensure_ascii=False,indent=1).strip()==s0.strip(),f
        open(f,'w',encoding='utf-8').write(n)
print('기본형 고침',nb,'여성판 줄',nf); print(collections.Counter(map(str,odd)))
