#!/usr/bin/env python3
"""새 회화 편을 한 편씩 공용 서버의 큰 언어 모델에 보내 줄마다 바꿔 말한 문장 2개를 받는다 → data/review/newconv/para_raw/<id>.json
한 번에 한 편, 제한 시간 30분, 실패하면 5분 뒤 다시(편당 3번까지). 이미 받은 편은 건너뛴다."""
import glob, json, os, re, sys, time, urllib.request
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); os.chdir(R)
URL = 'http://100.84.94.23:11434/api/chat'; MODEL = 'gemma4:31b-it-qat'
ASK = '''Eres un hablante nativo de español de España (Madrid). Abajo hay un diálogo corto para estudiantes de español.
Para CADA línea escribe 2 paráfrasis: otra forma natural de decir lo mismo en esa misma situación.
Reglas: mismo significado, mismo tono y trato (tú/usted), palabras igual de fáciles y frecuentes, longitud parecida (máximo {w} palabras), español de España (nada de vocabulario latinoamericano), signos ¿ ¡ siempre, conserva {{name}} tal cual, sin asteriscos, sin explicaciones.
Responde SOLO con JSON: [{{"n":1,"orig":"...","v":["...","..."]}}, ...]

Situación: {scene}
{lines}'''
W = {'L1': 9, 'L2': 13, 'L3': 17, 'L4': 23}
def ask(ep):
    lines = '\n'.join(f"{t['num']} {t['speaker']}: {t['tl'].replace('**', '')}" for t in ep['turns'])
    body = {'model': MODEL, 'stream': False, 'think': False, 'options': {'temperature': 0.7, 'num_ctx': 4096},
            'messages': [{'role': 'user', 'content': ASK.format(w=W[ep['level']], scene=ep['title'], lines=lines)}]}
    rq = urllib.request.Request(URL, json.dumps(body).encode(), {'Content-Type': 'application/json'})
    txt = json.load(urllib.request.urlopen(rq, timeout=1800))['message']['content']
    return json.loads(re.search(r'\[.*\]', txt, re.S).group(0))
def left(): return [f for f in sorted(glob.glob('data/review/newconv/ep/*.json')) if not os.path.exists(f.replace('/ep/', '/para_raw/'))]
fail = {}
while True:                       # 한 편 끝날 때마다 다시 훑는다(도는 동안 새로 쓴 편도 받게)
    todo = [f for f in left() if fail.get(f, 0) < 3]
    if not todo: break
    f = todo[0]; ep = json.load(open(f, encoding='utf-8')); t0 = time.time()
    try:
        v = ask(ep); assert len(v) == len(ep['turns'])
        json.dump(v, open(f.replace('/ep/', '/para_raw/'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
        print(ep['id'], 'OK', round(time.time() - t0), '초', '남은', len(todo) - 1, flush=True)
    except Exception as e:
        fail[f] = fail.get(f, 0) + 1; print(ep['id'], '실패', fail[f], repr(e)[:120], flush=True); time.sleep(300)
print('끝', flush=True)
