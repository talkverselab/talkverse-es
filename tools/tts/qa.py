#!/usr/bin/env python3
"""생성된 문장 조각을 받아쓰기로 검사하고, 나쁜 조각의 재생성 작업을 만든다(mlx-whisper 필요).
  python qa.py <wav폴더> <편id>... [--jobs <moss_jobs.json>]   결과는 <wav폴더>/qa.json 에 쌓인다(조각 → sim·dur·tries·ok)
스페인어: 받아쓰기(whisper language es)와 본문을 소문자·악센트 없앰·글자만 남겨 견준다.
나쁨 = 비슷함 0.72 미만, 길이가 글자 수에 견줘 지나치게 길거나 짧음, 최대 음량 -30dB 미만(생성 실패).
재생성본은 PC 의 out/es/retake/<편>/<조각>.t<N>.wav — 받아 온 뒤 다시 돌리면 가장 잘 나온 판을 본 파일로 고른다. 세 번 해도 나쁘면 가장 나은 판을 쓰고 qa.json 에 ok=false 로 남긴다."""
import difflib, glob, hashlib, json, os, re, shutil, subprocess, sys, unicodedata
import mlx_whisper
import ttslib as L
M = 'mlx-community/whisper-large-v3-turbo'
PASS = 0.85  # uk 11-23: 3번 다시 만들어도 0.85 미만이면 목록에 넣지 않는다(pack.py 가 뺀다)
TRIES = int(os.environ.get('TTS_TRIES', '3'))  # 재생성 한도. 나중에 더 만들 때 6 처럼 올린다(tries 를 0 으로 돌리면 PC 가 있는 t1~t3 을 건너뛰어 옛 파일이 다시 온다)
LANG, REF, OUT = 'Spanish', 'ref_es', 'es'


def norm(s):
    """소문자·악센트 없앰·글자만(비교용)."""
    s = unicodedata.normalize('NFD', s.lower())
    return re.sub(r'[^a-z]', '', ''.join(c for c in s if unicodedata.category(c) != 'Mn'))


def dur(f):
    return float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f], capture_output=True, text=True).stdout or 0)


def peak(f):
    o = subprocess.run(['ffmpeg', '-hide_banner', '-i', f, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    m = re.search(r'max_volume: (-?[\d.]+) dB', o)
    return float(m.group(1)) if m else -99.0


def sig(f, text):
    h = hashlib.sha1(open(f, 'rb').read()); h.update(text.encode('utf-8') + b'num2')   # num2 = 숫자 읽기 후보 판(12-21) — 옛 점수 다시 매김
    return h.hexdigest()[:16]


def score(f, text):
    n = len(L.HAN.findall(text)); d = dur(f)
    if d <= 0 or peak(f) < -30:            # 거의 무음으로 나온 조각(생성 실패)
        return 0.0, d
    if d > 2.2 + 0.16 * n or d < 0.025 * n:  # 글자 하나 ≈ 0.06~0.1초
        return 0.0, d
    if n <= 4:                            # 낱말 하나는 받아쓰기를 믿을 수 없다 — 길이만 본다
        return (1.0 if d <= 2.0 else 0.0), d
    raw = mlx_whisper.transcribe(f, path_or_hf_repo=M, language='es', condition_on_previous_text=False)['text']
    w = norm(text)
    # 받아쓰기는 숫자를 아라비아 숫자로 쓴다(nueve, uno, cero → 9, 1, 0 · mil doscientos euros → 1200 €) — 읽기 후보로 바꿔 가장 가까운 것(12-21, id cefa0c9 와 같은 방식)
    return max(difflib.SequenceMatcher(None, w, norm(g)).ratio() for g in num_variants(raw)), d


_U = 'cero uno dos tres cuatro cinco seis siete ocho nueve diez once doce trece catorce quince dieciséis diecisiete dieciocho diecinueve veinte veintiuno veintidós veintitrés veinticuatro veinticinco veintiséis veintisiete veintiocho veintinueve'.split()
_T = 'treinta cuarenta cincuenta sesenta setenta ochenta noventa'.split()
_H = 'ciento doscientos trescientos cuatrocientos quinientos seiscientos setecientos ochocientos novecientos'.split()


def say(n):
    """스페인어 수 읽기(0 ~ 999,999,999)."""
    if n < 30:
        return _U[n]
    if n < 100:
        return _T[n // 10 - 3] + ('' if n % 10 == 0 else ' y ' + _U[n % 10])
    if n < 1000:
        return 'cien' if n == 100 else _H[n // 100 - 1] + ('' if n % 100 == 0 else ' ' + say(n % 100))
    if n < 1000000:
        k = n // 1000
        return ('mil' if k == 1 else say(k) + ' mil') + ('' if n % 1000 == 0 else ' ' + say(n % 1000))
    m = n // 1000000
    return ('un millón' if m == 1 else say(m) + ' millones') + ('' if n % 1000000 == 0 else ' ' + say(n % 1000000))


def num_reads(s):
    """숫자 덩어리 하나 → 읽기 후보(숫자 하나씩 · 수 전체 · 앞/뒤 두 자리로 나눈 시각·값)."""
    c = {' '.join(_U[int(x)] for x in s)}
    if len(s) <= 9:
        c.add(say(int(s)))
        if len(s) in (3, 4):
            a, b = say(int(s[:-2])), say(int(s[-2:]))
            c.update({a + ' ' + b, a + ' y ' + b, a + ' con ' + b})
    return sorted(c)


def num_variants(raw):
    import itertools
    t = re.sub(r'[€$]\s*(\d(?:[\d.,:]*\d)?)', r'\1 euros', raw).replace('€', ' euros ').replace('%', ' por ciento ')
    t = re.sub(r'(?<=\d)[.,:](?=\d)', '', t)
    parts = re.split(r'(\d+)', t)
    nums = [i for i, x in enumerate(parts) if x.isdigit()]
    if not nums:
        return [raw]
    out = []   # 전화번호처럼 한 자리 숫자가 여럿이면 후보가 하나씩이라 곱이 작다 — 256 개에서 끊는다
    for combo in itertools.islice(itertools.product(*[num_reads(parts[i]) for i in nums]), 256):
        q = list(parts)
        for i, r in zip(nums, combo):
            q[i] = ' ' + r + ' '
        out.append(''.join(q))
    return out[:256] + [raw]


def main():
    a = sys.argv[1:]; jobs_out = None
    if '--jobs' in a:
        i = a.index('--jobs'); jobs_out = a[i + 1]; a = a[:i] + a[i + 2:]
    wav, eps = a[0], a[1:]
    qf = f'{wav}/qa.json'; Q = json.load(open(qf, encoding='utf-8')) if os.path.exists(qf) else {}
    jobs = []; bad = 0
    for ep in eps:
        for name, voice, emo, text in L.seg_files(ep):
            k = f'{ep}/{name}'; f = f'{wav}/{k}'; q = Q.setdefault(k, {'tries': 0})
            if not os.path.exists(f):
                q.update(sim=0.0, ok=False); bad += 1; continue
            # 점수는 파일 내용·본문과 묶어 기억한다 — 같은 이름으로 다시 만든 조각에 옛 점수가 남지 않게(한국어앱 11-23 발견)
            if q.get('sig') != sig(f, text):
                q.clear(); q['tries'] = 0
                q['sim'], q['dur'] = score(f, text); q['sig'] = sig(f, text)
            for c in sorted(glob.glob(f'{wav}/retake/{k[:-4]}.t*.wav')):          # 받아 온 재생성본 중 더 나은 것을 본 파일로
                s, d = score(c, text)
                if s > q['sim']:
                    shutil.copy(c, f); q['sim'], q['dur'] = s, d; q['sig'] = sig(f, text)
                os.remove(c)
            q['ok'] = q['sim'] >= PASS
            if not q['ok']:
                bad += 1
                if jobs_out and q['tries'] < TRIES:      # 채점만 할 때(--jobs 없음)는 횟수를 쓰지 않는다
                    q['tries'] += 1
                    jobs.append({'out': f"{OUT}/retake/{k[:-4]}.t{q['tries']}.wav", 'text': text, 'language': LANG, 'reference': f'out/{REF}/{voice}_{emo}.wav', 'seed': 42 + 97 * q['tries']})
    json.dump(Q, open(qf, 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    if jobs_out:
        json.dump(jobs, open(jobs_out, 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    print(f'QA 편 {len(eps)} 나쁨 {bad} 재생성 {len(jobs)}')


if __name__ == '__main__':
    main()
