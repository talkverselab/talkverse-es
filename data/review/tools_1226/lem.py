import json,glob,csv,re,collections,unicodedata
b=set(re.findall(r"'([^']+)'",open('lib/core/word_filter.dart').read().split('{',1)[1].split('};')[0]))
rows=[r for r in csv.DictReader(open('assets/data/freq/lang_es_top.csv')) if r['word'].lower() not in b]
W=collections.defaultdict(list)
for r in rows: W[r['word'].lower()].append(r)
print('표에 같은 낱말 둘',[k for k,v in W.items() if len(v)>1])
files=sorted(glob.glob('assets/data/dialogues/R*/**/*.json',recursive=True))
L=[]; ex=None
for f in files:
    d=json.load(open(f))
    def walk(o):
        if isinstance(o,dict):
            if 'lemmas' in o and isinstance(o.get('tl'),str):
                for k,t in (('lemmas','tl'),('lemmas_f','tl_f')):
                    if o.get(k): L.append((f.split('/')[-1][:-5],o.get('num'),o.get(t) or o['tl'],o.get('ko_f') if k=='lemmas_f' and o.get('ko_f') else o.get('ko'),o[k],k))
            for v in o.values(): walk(v)
        elif isinstance(o,list): [walk(v) for v in o]
    walk(d)
print(len(files),'편 칩 있는 줄',len(L),L[0])
if __name__=='__main__':
    shape=collections.Counter(type(x).__name__ if not isinstance(x,dict) else tuple(sorted(x)) for l in L for x in l[4]); print(shape)
