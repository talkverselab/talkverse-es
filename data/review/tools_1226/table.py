import csv,json,re,glob,os
S='/private/tmp/claude-501/s/848220173317/scratchpad/'
b=set(re.findall(r"'([^']+)'",open('lib/core/word_filter.dart').read().split('{',1)[1].split('};')[0]))
rows=[(r['word'],r['ko'],'w') for r in csv.DictReader(open('assets/data/freq/lang_es_top.csv')) if r['word'].lower() not in b]
rows+=[(v['inf'],v['ko'],'w') for v in json.load(open('assets/data/grammar/verbs_core.json'))['verbs']]
rows+=[(w['word'],w['ko'],'t') for w in json.load(open('assets/data/freq/conv_words_es.json'))['words']]
rows+=[(e['es'],e['ko'],'t') for u in json.load(open('assets/data/grammar/alphabet_es.json'))['units'] for e in u.get('examples',[])]
def maps(c):
    j=json.load(open(f'build/i18n_content/{c}.json')); u=json.load(open(f'assets/data/i18n/{c}.json'))
    en=json.load(open('build/i18n_content/en.json'))
    s={**en['s'],**j['s'],**u['s']}; k={**en['c'],**j['c'],**u.get('c',{})}
    return s,k
def table(c):
    s,k=maps(c); out=[]; seen=set()
    for w,ko,m in rows:
        t=(k.get(ko) if m=='w' else None) or s.get(ko)
        key=(w.lower(),ko,t)
        if key in seen: continue
        seen.add(key); out.append((w,ko,t,m))
    return out
langs=sorted(f[:-5] for f in os.listdir('build/i18n_content') if f.endswith('.json'))
if __name__=='__main__':
    for c in langs:
        T=table(c); json.dump(T,open(S+f'mean/{c}.json','w'),ensure_ascii=False)
        print(c,len(T),'없음',[(w,ko) for w,ko,t,m in T if not t][:5])
