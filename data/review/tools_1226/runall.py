import subprocess,sys
from concurrent.futures import ThreadPoolExecutor
S='/private/tmp/claude-501/s/848220173317/scratchpad/'
L='en,ja,zh-Hant,th,id,ms,fil,my,km,lo,hi,uz,kk,mn,vi,pt,de,fr,it,nl'.split(',')
J=[(c,l) for l in L for c in ('words_1226c','words_1226d')]
with ThreadPoolExecutor(4) as ex:
    for o in ex.map(lambda a:subprocess.run([sys.executable,S+'tr_words2.py',*a],capture_output=True,text=True,cwd=S).stdout.strip(),J): print(o[-110:],flush=True)
