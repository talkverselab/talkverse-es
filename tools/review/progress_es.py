#!/usr/bin/env python3
"""「스페인어 절벽구간과 진행률」 페이지를 만든다(베트남어 페이지와 같은 틀: 레벨의 뜻·회화 목표 → 낱말 목표 → 구간 표·고를 안·특징 → 그래프 3개 → 낱말 목록).
  python3 tools/review/progress_es.py  → data/review/progress/es_cliff_progress.html (아티팩트로 올린다)
입력: data/freq/es_lemma_freq.csv(원형 빈도표, rank·word·freq·pos·status) · data/freq/es_texts_words.json(내 회화·L0 문장을 빈도표와 같은 방법으로 나눈 것)
구간은 아직 사용자 확정 전 — BASE(기본 안)로 표·그래프·목록을 그리고 「고를 안」 표를 함께 둔다. 확정되면 CUTS 를 그 값으로 고정."""
import csv, json, os, sys, html, datetime, collections
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); os.chdir(R)
sys.path.insert(0, 'tools'); from rd_es import rd
e = html.escape
W = list(csv.DictReader(open('data/freq/es_lemma_freq.csv', encoding='utf-8')))
FQ = [int(r['freq']) for r in W]; TOT = sum(FQ)
KO = {r['word']: r['ko'] for r in csv.DictReader(open('assets/data/freq/lang_es_top.csv', encoding='utf-8')) if int(r['rank']) <= 2500}
TX = json.load(open('data/freq/es_texts_words.json', encoding='utf-8'))
L4_WORDS = 1200


def ends(f, start, targets):
    base, s, out, ti = sum(f[start:]), 0, [], 0
    for i in range(start, len(f)):
        s += f[i]
        while ti < len(targets) and s / base * 100 >= targets[ti]: out.append(i); ti += 1
    return out


def levels(f):
    """베트남어에서 확정한 끊는 법: L0 = 전체의 60% → L1 = 나머지의 55% → L2·L3 = 그 나머지의 30·60% → L4 = 그 뒤 1,200개."""
    _, b = ends(f, 0, [55, 60]); (l1,) = ends(f, b, [55]); l2, l3 = ends(f, l1, [30, 60])
    return [b, l1, l2, l3, min(l3 + L4_WORDS, len(f))]


def levels_b(f):
    """12-01 방식(이탈리아어 창에서 쓴 것): L0·L1 은 같고, L2·L3·L4 = L0·L1 을 뺀 나머지의 60·70·80%."""
    _, b = ends(f, 0, [55, 60]); (l1,) = ends(f, b, [55]); l2, l3, l4 = ends(f, l1, [60, 70, 80])
    return [b, l1, l2, l3, l4]


NAMES = ['L0', 'L1', 'L2', 'L3', 'L4']; COL = ['c0', 'c2', 'c3', 'c5', 'c6']
POP = 2500
CUTS = levels_b(FQ[:POP])                         # 사용자 12-02 es 창: 이탈리아어 창에서 정한 조건(상위 2,500 원형 · 나머지의 60·70·80%)으로. L4 를 1,200개로 고정하지 않는다
PTOT = sum(FQ[:POP])
NA = '60 · 70 · 80%'
OPTS = [(f'상위 {n:,} 원형', NA, levels_b(FQ[:n])) for n in (2000, 2500, 3000, 5000)] + [('전체 원형 ' + f'{len(FQ):,}개', NA, levels_b(FQ))]
rank = {r['word']: int(r['rank']) for r in W}
lv_of = lambda rk: next((n for n, c in zip(NAMES, CUTS) if rk <= c), '밖')
LV = ['L0', 'L1', 'L2', 'L3', 'L4']; lvw = lambda n: n
col = {'L0': 'c0', 'L1': 'c2', 'L2': 'c3', 'L3': 'c5', 'L4': 'c6', '밖': 'c4'}
dlg = collections.Counter(); l0 = set(); eps = set()
for t in TX:
    ws = {w: k for w, k in t['words'].items() if not w.startswith('#')}
    if t['kind'] == 'dlg': dlg.update(ws); eps.add(t['id'])
    elif t['kind'] == 'l0': l0 |= set(ws)       # 'new' = 아직 앱에 없는 새 회화 밑글(아래 커버률 표에서만 센다)
NEP = len(eps); NL0 = sum(t['kind'] == 'l0' for t in TX); dtot = sum(dlg.values()); allseen = set(dlg) | l0
known = lambda c: sum(k for w, k in dlg.items() if rank.get(w, 10 ** 9) <= c) / dtot * 100
WS = {}
for l in LV:
    ws = [r for r in W[:CUTS[-1]] if lvw(lv_of(int(r['rank']))) == l]; learn = [r['word'] for r in ws if r['status'] == '학습']
    WS[l] = dict(learn=len(learn), ex=len(ws) - len(learn), upto=sum(w in l0 for w in learn), any=sum(w in allseen for w in learn))
GOAL = {'L0': ('화자들이 가장 많이 쓰는 문장', '자주 쓰는 문장', None), 'L1': ('챗으로 갈 수 있는 교두보', '짧은 채팅(8줄)', 40), 'L2': ('친구를 만들 수 있는 교두보', '연애 위주의 긴 채팅·대화(8~12줄)', 30),
        'L3': ('일상 회화 가능', '장면 회화(12~16줄)', 40), 'L4': ('원하는 분야의 이야기 가능', '다섯 주제로 나눔', None)}
PCT = 95
meter = lambda a, b, c: f'<div class="mt"><span class="{c}" style="width:{(a / b * 100 if b else 0):.0f}%"></span></div><span class="mv">{a}/{b} · {(a / b * 100 if b else 0):.0f}%</span>'
dot = lambda l: f'<span class="dot {col[l]}"></span>'


def drow(l):
    g = GOAL[l]
    if l == 'L0': return f'<tr><th>{dot(l)}L0</th><td class="tx">{g[0]}</td><td class="tx">{g[1]}</td><td>문장 {NL0}개</td><td class="m">—</td><td class="tx">앱에 넣음 · 기기 음성</td></tr>'
    OLD = {'L1': 1, 'L2': 20, 'L3': 0, 'L4': NEP - 21}; NEWD = {'L1': 45, 'L2': 45, 'L3': 40}
    if l == 'L4': return f'<tr><th>{dot(l)}L4</th><td class="tx">{g[0]}</td><td class="tx">{g[1]}</td><td>{OLD[l]}편<span class="sub">옛 회화</span></td><td class="m">—</td><td class="tx">녹음 있음</td></tr>'
    return f'<tr><th>{dot(l)}{l}</th><td class="tx">{g[0]}</td><td class="tx">{g[1]}</td><td>{OLD[l]}편<span class="sub">옛 회화</span></td><td class="m">{meter(NEWD[l], g[2], col[l])}</td><td class="tx">{"옛 회화는 녹음 있음 · " if OLD[l] else ""}새 회화는 리뷰 뒤</td></tr>'


def wrow(l):
    w = WS[l]; goal = round(w['learn'] * PCT / 100); left = max(goal - w['upto'], 0)
    now = f'문장 {NL0}개' if l == 'L0' else (f'{NEP}편' if l == 'L4' else '0편'); plan = now if l in ('L0', 'L4') else f'{GOAL[l][2]}편<span class="sub">옛 0 + 새 {GOAL[l][2]}</span>'
    if l == 'L4':
        return f'<tr><th>{dot(l)}L4</th><td>{now}</td><td>{plan}<span class="sub">분류 전</span></td><td>{w["learn"]:,}</td><td>{w["ex"]}</td><td>—</td><td class="m"><span class="mv">{w["upto"]}개 · 목표 없음</span></td><td>—</td><td class="m">{meter(w["any"], w["learn"], col[l])}</td></tr>'
    return (f'<tr><th>{dot(l)}{l}</th><td>{now}</td><td>{plan}</td><td>{w["learn"]:,}</td><td>{w["ex"]}</td><td>{goal:,}</td>'
            f'<td class="m">{meter(w["upto"], goal, col[l])}</td><td>{left:,}</td><td class="m">{meter(w["any"], w["learn"], col[l])}</td></tr>')


def ctable():
    o = ''; prev = 0
    for n, c, cl in zip(NAMES, CUTS, COL):
        sh = sum(FQ[prev:c]) / TOT * 100
        o += f'<tr><th><span class="dot {cl}"></span>{n}</th><td>{prev + 1:,}~{c:,}위</td><td>{c - prev:,}</td><td>{sh:.1f}%p</td><td>{sum(FQ[:c]) / TOT * 100:.1f}%</td><td>{sh / (c - prev) * 100:.1f}</td><td class="grp">{known(c):.1f}%</td></tr>'
        prev = c
    return o


def bars():
    a = b = ''; prev = 0
    for n, c, cl in zip(NAMES, CUTS, COL):
        a += f'<span class="{cl}" style="flex:{c - prev}" title="{n}"></span>'; b += f'<span class="{cl}" style="flex:{sum(FQ[prev:c]) / TOT * 100:.1f}" title="{n}"><b>{n}</b></span>'; prev = c
    return f'<div class="bars" style="margin-top:6px"><span class="lab">낱말 수</span><div class="bar">{a}</div><span class="lab">덮는 몫</span><div class="bar">{b}<span class="rest" style="flex:{100 - sum(FQ[:CUTS[-1]]) / TOT * 100:.1f}"></span></div></div>'


def otable():
    o = ''
    for i, (name, how, c) in enumerate(OPTS):
        o += f'<tr><th>{name}{"<span class=sub>이 페이지의 구간(이탈리아어와 같은 조건)</span>" if i == 1 else ""}</th><td>{how}</td>' + ''.join(f'<td>{x:,}</td>' for x in c) + f'<td class="grp">{c[0]:,} · {c[1] - c[0]:,} · {c[2] - c[1]:,} · {c[3] - c[2]:,} · {c[4] - c[3]:,}</td><td>{sum(FQ[:c[4]]) / TOT * 100:.1f}%</td></tr>'
    old = [45, 69, 168, 570, 2000]
    o += f'<tr><th>지금 앱(옛 표 · 옛 끊는 법)<span class="sub">끝 2,000위</span></th><td>전체의 60 · 70 · 80%</td><td>{old[1]}</td><td>{old[2]}</td><td>{old[3]}</td><td>{old[4]:,}</td><td>—</td><td class="grp">{old[1]} · {old[2] - old[1]} · {old[3] - old[2]} · {old[4] - old[3]:,} · —</td><td>—</td></tr>'
    return o


XM = POP


def chart(x0, cuts, cols, lab):
    base = sum(FQ[x0:POP]); cum = []; t_ = 0
    for x in FQ[x0:XM]: t_ += x; cum.append(t_ / base * 100)
    Wd, H, l, r, t, b = 720, 300, 44, 14, 16, 34; pw = Wd - l - r; ph = H - t - b
    X = lambda rk: l + (rk - x0) / (XM - x0) * pw; Y = lambda p: t + ph - p / 100 * ph
    o = f'<svg viewBox="0 0 {Wd} {H}" role="img" aria-label="{lab}">'
    for p in (0, 20, 40, 60, 80, 100): o += f'<line x1="{l}" x2="{Wd - r}" y1="{Y(p):.1f}" y2="{Y(p):.1f}" class="g"/><text x="{l - 6}" y="{Y(p) + 4:.1f}" class="ax" text-anchor="end">{p}%</text>'
    prev = x0; cuts = [c for c in cuts if c < XM]
    for i, c in enumerate(cuts + [XM]):
        pts = [(X(prev), Y(0))] + [(X(k), Y(cum[k - x0 - 1] if k > x0 else 0)) for k in range(prev, c + 1, 2)] + [(X(c), Y(cum[c - x0 - 1])), (X(c), Y(0))]
        o += f'<polygon points="{" ".join(f"{a:.1f},{q:.1f}" for a, q in pts)}" fill="var(--{cols[i]})" opacity=".8"/>'
        if i < len(cuts):
            tx = min(max(X(c), l + 46), Wd - r - 46) + (i % 2) * 0   # 글자가 그림 밖으로 나가지 않게
            ty = max(Y(cum[c - x0 - 1]) - 26 - (14 if i % 2 else 0), 12)
            o += f'<line x1="{X(c):.1f}" x2="{X(c):.1f}" y1="{ty + 4:.1f}" y2="{Y(0):.1f}" class="cut"/><text x="{tx:.1f}" y="{ty:.1f}" class="ax" text-anchor="middle">{c:,}위 · {cum[c - x0 - 1]:.0f}%</text>'
        prev = c
    o += f'<polyline points="{" ".join(f"{X(k):.1f},{Y(cum[k - x0 - 1]):.1f}" for k in range(x0 + 1, XM + 1, 3))}" fill="none" stroke="var(--fg)" stroke-width="1.6"/>'
    for xt in (x0 + 1, 1000, 2000, XM):
        if x0 < xt <= XM: o += f'<text x="{min(max(X(xt), l + 16), Wd - r - 20):.1f}" y="{H - 12}" class="ax" text-anchor="middle">{xt:,}위</text>'
    return o + '</svg>'


def covsec():
    """새 회화까지 넣은 구간별 커버률(tools/newconv/coverage.py --show 의 표 그대로)."""
    import subprocess
    rows = [l.split() for l in subprocess.run([sys.executable, 'tools/newconv/coverage.py', '--show'], capture_output=True, text=True).stdout.splitlines()[1:]]
    note = {'L0': '자주 쓰는 문장으로', 'L1': '옛 회화 1편 + 새 회화 45편', 'L2': '옛 회화 20편 + 새 회화 45편', 'L3': '새 회화 40편', 'L4': '옛 회화 41편(새로 쓰지 않음)'}
    tb = ''.join(f'<tr><th><span class="dot {col[r[0]]}"></span>{r[0]}</th><td>{int(r[1]):,}</td><td>{int(r[2]):,}</td><td>{r[3]}</td><td>{"—" if r[0] == "L0" else r[4]}</td><td style="text-align:left">{note[r[0]]}</td></tr>' for r in rows)
    return f'''<section><h2>구간별 커버률 — 새 회화 확정 본문까지</h2>
<div class="tw"><table><thead><tr><th>구간</th><th>배울 낱말</th><th>회화·문장에서 만남</th><th>커버률</th><th>회화 편 수</th><th style="text-align:left">무엇으로</th></tr></thead><tbody>{tb}</tbody></table></div>
<p class="mut" style="margin-top:10px">그 구간의 낱말을 L0 문장과 그 레벨까지의 회화에서 한 번이라도 만나는 비율입니다. 새 회화 130편은 밑글이고 아직 앱에 넣지 않았습니다(바꿔 말하기와 리뷰가 남음). 옛 회화 62편은 새 구간 기준으로 21편만 L1·L2에 남기고 41편은 L4로 보았습니다. L1~L3에서 못 만난 낱말은 대부분 욕, 중남미 말, 원형이 잘못 묶인 낱말입니다.</p></section>'''


def frange(a, b): return f'{FQ[a]:,}~{FQ[b - 1]:,}번'
c = CUTS
FEAT = [
    ('L0', 'c0', '말의 뼈대', f'관사·전치사·대명사, ser·estar·haber·ir·tener·hacer 같은 기본 동사, 소유·정도·자리를 말하는 말. 「자주 쓰는 문장」으로 배우는 범위입니다. 낱말 하나가 {frange(0, c[0])} 나옵니다.', 'el · que · no · de · ser · yo · estar · ir · tener · su · bueno · bien · más · aquí · dar · venir'),
    ('L1', 'c2', '기본 동사·명사', f'날마다 쓰는 동사, 사람·시간·기분을 말하는 낱말. 명사와 동사가 비슷하게 많습니다. {frange(c[0], c[1])}.', ' · '.join(r['word'] for r in W[c[0]:c[1]][2::20] if r['status'] == '학습')),
    ('L2', 'c3', '생활 낱말', f'일·집·몸·감정을 말하는 낱말. 명사가 가장 많습니다. {frange(c[1], c[2])}.', ' · '.join(r['word'] for r in W[c[1]:c[2]][5::70] if r['status'] == '학습')),
    ('L3', 'c5', '장면 낱말', f'직업·장소·사건처럼 장면마다 달라지는 낱말. 명사가 절반쯤입니다. {frange(c[2], c[3])}이라 한 편에 한두 번만 나옵니다.', ' · '.join(r['word'] for r in W[c[2]:c[3]][3::28] if r['status'] == '학습')),
    ('L4', 'c6', '분야 낱말', f'어떤 분야에 들어가야 쓰는 낱말. 명사가 절반을 넘습니다. {frange(c[3], c[4])}뿐이라 순위가 우연에 가깝습니다.', ' · '.join(r['word'] for r in W[c[3]:c[4]][4::38] if r['status'] == '학습')),
]
frow = ''.join(f'<tr><th><span class="dot {cl}"></span>{n}</th><td class="tx"><b>{t}</b></td><td class="tx">{d}</td><td class="tx" lang="es">{x}</td></tr>' for n, cl, t, d, x in FEAT)


def tiles(a, b):
    o = ''
    for r in W[a:b]:
        w = r['word']; x = r['status'] != '학습'
        o += f'<li{" class=x" if x else ""}><span class="rk">{r["rank"]}</span><span class="vi" lang="es">{e(w)}</span><span class="rd">{e(rd(w))}</span><span class="ko">{e(r["status"] if x else KO.get(w, ""))}</span></li>'
    return o


lists = ''; prev = 0
for n, cc, cl in zip(NAMES, CUTS, COL):
    k = sum(r['status'] == '학습' for r in W[prev:cc]); ex = cc - prev - k
    lists += f'<details class="lv"><summary><span class="dot {cl}"></span><b>{n}</b><span class="sm">{prev + 1:,}~{cc:,}위 · 학습 {k:,}개{f" · 제외 {ex}개" if ex else ""}</span></summary><ul class="tiles">{tiles(prev, cc)}</ul></details>'
    prev = cc
OUT_END = POP
lists += f'<details class="lv"><summary><span class="dot c4"></span><b>학습범위 밖</b><span class="sm">{CUTS[-1] + 1:,}~{OUT_END:,}위</span></summary><ul class="tiles">{tiles(CUTS[-1], OUT_END)}</ul></details>'
nogloss = sum(1 for r in W[:CUTS[-1]] if r['status'] == '학습' and r['word'] not in KO); exn = sum(r['status'] != '학습' for r in W[:CUTS[-1]])
cov = lambda c: sum(FQ[:c]) / TOT * 100
covp = lambda c: sum(FQ[:c]) / PTOT * 100
import glob, os, subprocess
NV = {l: 0 for l in ('L1', 'L2', 'L3')}; NC = dict(NV); FS = dict(n=0, gemma=0, gemma_edit=0, base=0, base_edit=0)
for f_ in glob.glob('data/review/newconv/final/*.json'):
    ep_ = json.load(open(f_, encoding='utf-8')); NC[ep_['level']] += 1; NV[ep_['level']] += ep_.get('written_by') == 'cg'
    for t_ in ep_['turns']: FS['n'] += 1; FS[t_['src']] += 1
pg_ = json.load(open('tool/usage_catalog.json', encoding='utf-8'))['pages']
UC = dict(n=len(pg_), free=sum(x['tier'] == 'free' for x in pg_), pro=sum(x['tier'] == 'pro' for x in pg_))
UI = dict(n=len(json.load(open('data/i18n/ui_src.json', encoding='utf-8'))['s']), content=sum(len(json.load(open(x, encoding='utf-8'))) for x in glob.glob('data/i18n/content_tr/en/*.json') if 'marks' not in x))
def get_(u):
    return json.loads(subprocess.run(['curl', '-s', '-m', '30', '-A', 'curl/8', u], capture_output=True, text=True).stdout)
am_ = {(x['episode'], x['turn'], x['voice']) for x in get_('https://auth.talkverse.uk/art/es/audio/manifest')['items']}
need_ = [(d_['id'], t_['num'], v) for f_ in glob.glob('assets/data/dialogues/R*/*/*.json') for d_ in [json.load(open(f_, encoding='utf-8'))] for t_ in d_['turns'] for v in 'mf']
AU = dict(need=len(need_), have=sum(x in am_ for x in need_))
art_ = {x['word'].lower() for x in get_('https://auth.talkverse.uk/art/es/manifest')['items']}; sc_ = get_('https://auth.talkverse.uk/art/es/scene/manifest')['items']
top_ = [r for r in csv.DictReader(open('assets/data/freq/lang_es_top.csv', encoding='utf-8')) if int(r['rank']) <= 2000]; lw_ = [r['word'].lower() for r in W[:CUTS[-1]] if r['status'] == '학습']
AR = dict(all=len(art_), app=sum(r['word'].lower() in art_ for r in top_), learn=len(lw_), new=sum(w in art_ for w in lw_), scene=len(sc_), scene_ep=len({x['episode'] for x in sc_}))
REV = json.load(open('assets/data/script_rev.json', encoding='utf-8'))['rev']
BUILD = json.loads(subprocess.run(['gh', 'run', 'list', '-w', 'Release APK', '-L', '1', '--json', 'number'], capture_output=True, text=True).stdout or '[{"number":"?"}]')[0]['number']
BD_ = [l.rstrip('\n').split('\t') for l in open(os.path.expanduser('~/talkverse/BUILD_DONE.tsv'), encoding='utf-8')] if os.path.exists(os.path.expanduser('~/talkverse/BUILD_DONE.tsv')) else []
BD_ = [x for x in BD_ if x and x[0] == 'es']
INAPP = len([f_ for f_ in glob.glob('assets/data/dialogues/R*/*/l[1-3]_*.json')])
TOP2 = (f'<p><b>회화: 다 씀 {sum(NC.values())}편</b> — 새 회화 {sum(NC.values())}편 모두 확정, 앱에 {INAPP}편 넣음(옛 회화 {NEP}편과 합쳐 {NEP + INAPP}편)</p>'
        f'<p><b>빌드: {BD_[-1][1] + " 끝" if BD_ else "아직"}</b>' + (f' — <a href="{BD_[-1][3]}">{BD_[-1][3]}</a>' if BD_ else ' — 만드는 중') + '</p>')
now = datetime.datetime.now().strftime('%Y년 %-m월 %-d일 %H:%M')
STYLE = open('tools/review/progress_style.html', encoding='utf-8').read()
page = f'''<title>스페인어 절벽구간과 진행률</title>
{STYLE}<main>
<header><h1>스페인어 절벽구간과 진행률</h1>
{TOP2}
<p class="mut">{now} 기준입니다. 스페인어권에서 만든 영화·드라마 대사만으로 낱말 횟수를 다시 세어(대사 {TOT / 1e4:,.0f}만 낱말, 원형 {len(FQ):,}종) 절벽구간을 새로 끊었습니다. 구간은 이탈리아어와 같은 조건(상위 2,500 원형을 100%로 놓고, L2 · L3 · L4는 L0 · L1을 뺀 나머지의 60 · 70 · 80%)으로 끊었습니다. L4를 낱말 1,200개로 고정하지 않고 언어마다 자료에서 나오는 값을 씁니다. 회화는 {NEP}편, 「자주 쓰는 문장」은 {NL0}문장입니다.</p></header>
<section><h2>레벨의 뜻과 회화 목표</h2>
<div class="tw"><table><thead><tr><th>레벨</th><th style="text-align:left">뜻</th><th style="text-align:left">형식</th><th>지금 있는 것</th><th style="text-align:left">새로 쓰는 회화 / 목표</th><th style="text-align:left">음성</th></tr></thead><tbody>{''.join(drow(l) for l in LV)}</tbody></table></div>
<p class="mut" style="margin-top:10px">옛 회화 {NEP}편을 새 구간 낱말 기준으로 다시 나누면 L1 1편 · L2 20편 · L4 {NEP - 21}편입니다. 「새로 쓰는 회화 / 목표」는 새로 쓴 밑글 편 수와 목표 편 수이고, 목표 편 수는 기준일 뿐이라 조금 적거나 많아도 됩니다. L0 「자주 쓰는 문장」은 검수 없이 쓴 초안을 바로 앱에 넣은 것입니다. 구간별 낱말 수와 커버률은 아래 「절벽구간」에 있습니다.</p></section>
<section><h2>새 회화 진행</h2>
<div class="tw"><table><thead><tr><th>레벨</th><th>앱에 든 회화</th><th>새로 쓴 밑글</th><th>밑글 확정</th><th>그중 바꿔쓰기를 거친 편</th><th>앱에 넣음</th></tr></thead><tbody>
<tr><th>{dot('L0')}L0 문장</th><td>{NL0}문장</td><td>—</td><td>리뷰 없이 게시</td><td>—</td><td>{NL0}</td></tr>
<tr><th>{dot('L1')}L1</th><td>1편</td><td>45편</td><td>{NC['L1']}/45</td><td>{NV['L1']}</td><td>45</td></tr>
<tr><th>{dot('L2')}L2</th><td>20편</td><td>45편</td><td>{NC['L2']}/45</td><td>{NV['L2']}</td><td>45</td></tr>
<tr><th>{dot('L3')}L3</th><td>0편</td><td>40편</td><td>{NC['L3']}/40</td><td>{NV['L3']}</td><td>40</td></tr>
<tr><th>{dot('L4')}L4</th><td>41편</td><td>—</td><td>—</td><td>—</td><td>—</td></tr>
</tbody></table></div>
<p class="mut" style="margin-top:10px">새 회화 130편은 밑글을 본문으로 확정해 앱과 서버에 넣었습니다(12-03). 한 번 더 읽어 어색한 줄 {FS['base_edit']}줄을 직접 고쳤고, 연애 편은 여성 학습자판에서 상대 이름과 성이 드러나는 줄을 맞췄습니다. 먼저 바꿔쓰기 모델을 거친 {sum(NV.values())}편({FS['gemma'] + FS['gemma_edit']}줄)은 그대로 두었습니다. 앱의 단계는 L1~L4 네 단계(46 · 65 · 40 · 41편)입니다. 새 편에는 아직 녹음·장면 그림·낱말 연결·문법 메모가 없고 기기 음성으로 읽습니다. 원어민 검수는 하지 않았습니다.</p></section>
<section><h2>지금 상태</h2>
<div class="tw"><table><thead><tr><th style="text-align:left">갈래</th><th style="text-align:left">지금</th><th style="text-align:left">남은 것</th></tr></thead><tbody>
<tr><th style="text-align:left">무료 범위</th><td class="tx">L0 문장 전부 · 1단계 46편 중 23편 · 2~4단계 5편씩(회화 38편) · 언어감각 S5까지</td><td class="tx">화면 목록 {UC['n']}개(무료 {UC['free']} · 이용권 {UC['pro']}). 전에 무료이던 옛 회화 가운데 4단계 앞 5편만 무료로 남음</td></tr>
<tr><th style="text-align:left">화면 언어</th><td class="tx">21개(한국어 + 번역 20개). 화면 문구 {UI['n']}개를 20개 언어로 번역해 서버에 올림. 학습 자료 뜻풀이는 영어 {UI['content']:,}문장</td><td class="tx">뜻풀이의 나머지 19개 언어는 결정 전. 번역은 기계 검사만 했고 원어민 검수는 하지 않음</td></tr>
<tr><th style="text-align:left">음성</th><td class="tx">회화 {AU['need']:,}줄 중 {AU['have']:,}줄 녹음 있음. L0 문장 {NL0}줄과 언어감각 101줄은 기기 음성</td><td class="tx">녹음 나중에 한꺼번에 만들 줄 3,416개 표시(새 회화 3,048 · L0 문장 262 · 언어감각 95 · 옛 회화 11). 언어감각 6줄은 원문을 고친 뒤. 녹음을 올리면 빌드 없이 나오도록 앱 연결은 끝남</td></tr>
<tr><th style="text-align:left">낱말 그림</th><td class="tx">서버 그림 {AR['all']:,}장. 앱의 절벽 단어 2,000개 중 {AR['app']:,}개에 그림 있음 · 새 구간 학습 낱말 {AR['learn']:,}개 중 {AR['new']:,}개</td><td class="tx">그림 없는 낱말 {2000 - AR['app']}개(앱 기준). 회화 장면 컷은 {AR['scene_ep']}편 {AR['scene']}장</td></tr>
<tr><th style="text-align:left">마지막 빌드</th><td class="tx">빌드 {BUILD}(앱 안 업데이트와 무선 설치 페이지 같은 번호). 서버 원고 rev {REV}</td><td class="tx">화면 문구는 20개 언어 중 4개만 새 번역 원고가 있고 앱에는 아직 옛 번역. iOS는 통합 앱이 담당</td></tr>
</tbody></table></div>
<h2 style="margin-top:22px">사용자가 정할 것</h2>
<div class="tw"><table><thead><tr><th>#</th><th style="text-align:left">무엇</th><th style="text-align:left">지금 해 둔 것</th></tr></thead><tbody>
<tr><td>1</td><td class="tx">5단계에도 무료 다섯 편을 열어 둘지</td><td class="tx">2~5단계 네 곳에 다섯 편씩 열어 둠(서버 원고만 고치면 바뀜)</td></tr>
<tr><td>2</td><td class="tx">홈의 L0~L4 차례·새 단어·문법 한 장·달성률 같은 화면을 지금 옛 회화 기준으로 넣을지, 새 회화 리뷰 뒤에 넣을지</td><td class="tx">아직 넣지 않음</td></tr>
<tr><td>3</td><td class="tx">스페인어에 OPI 메뉴를 넣을지, 언제 넣을지</td><td class="tx">넣지 않음</td></tr>
<tr><td>4</td><td class="tx">새 회화 130편을 앱에서 보고 고칠 곳 알려 주기</td><td class="tx">앱에 넣음(빌드 48)</td></tr>
<tr><td>5</td><td class="tx">스페인(카스티야) 말씨를 그대로 둘지 — 출시국에 멕시코와 남미 9개국이 있음</td><td class="tx">스페인 말씨로 씀</td></tr>
</tbody></table></div></section>
<h1 style="margin-top:14px">절벽구간</h1>
{covsec()}
<section><h2>구간 — L0 · L1 · L2 · L3 · L4</h2>
{bars()}
<div class="tw" style="margin-top:14px"><table><thead><tr><th>구간</th><th>빈도 순위</th><th>낱말 수</th><th>덮는 몫</th><th>전체 누적</th><th>낱말 100개당 %p</th><th class="grp">지금 회화 {NEP}편에서 아는 낱말(누적)</th></tr></thead><tbody>{ctable()}</tbody></table></div>
<h2 style="margin-top:22px">모집단에 따라 달라지는 끝 순위</h2>
<div class="tw"><table><thead><tr><th>모집단</th><th>L2 · L3 · L4 끊는 법</th><th>L0 끝</th><th>L1 끝</th><th>L2 끝</th><th>L3 끝</th><th>L4 끝</th><th class="grp">낱말 수 L0 · L1 · L2 · L3 · L4</th><th>L4 끝까지 덮는 몫</th></tr></thead><tbody>{otable()}</tbody></table></div>
<p class="mut" style="margin-top:10px">끊는 법은 모든 줄이 같고, 100%로 놓는 낱말 범위만 다릅니다. 모집단을 넓히면 드문 낱말이 들어와 구간 끝이 뒤로 밀립니다. 같은 조건(상위 2,500 원형)의 이탈리아어는 50 · 253 · 836 · 1,066 · 1,378, 포르투갈어는 45 · 260 · 863 · 1,093 · 1,405입니다. 맨 아래 줄은 지금 앱에 들어 있는 값입니다. 옛 표는 이름과 잘못 잡힌 말까지 100%에 넣고 60 · 70 · 80%에서 끊었습니다. 새 표에서 같은 순위가 덮는 몫은 69위 {cov(69):.0f}% · 168위 {cov(168):.0f}% · 570위 {cov(570):.0f}%입니다.</p>
<h2 style="margin-top:22px">구간별 특징</h2><div class="tw"><table><thead><tr><th>구간</th><th style="text-align:left">성격</th><th style="text-align:left">어떤 낱말인가</th><th style="text-align:left">보기</th></tr></thead><tbody>{frow}</tbody></table></div>
<p class="mut" style="margin-top:10px">학습 범위는 1~{CUTS[-1]:,}위이고, 그 뒤는 학습범위 밖입니다.</p>
<p class="mut" style="margin-top:6px">끊는 법: 빈도 상위 2,500 원형이 덮는 대사를 100%로 놓습니다. L0는 그 60%. L1은 L0를 뺀 나머지의 55%. L2 · L3 · L4는 L0 · L1을 뺀 나머지의 60 · 70 · 80%. 끝 순위는 문턱을 넘기 직전 순위입니다. 표의 「덮는 몫」과 「전체 누적」은 2,500위 밖 낱말까지 넣은 전체 대사에 대한 값입니다.</p>
<p class="mut" style="margin-top:6px">세는 법: 활용형은 원형 하나로 모았습니다(quiero · quieres → querer). 사람·땅 이름과 사전에 없는 말은 모집단에서 뺐습니다(대사의 {100 - TOT / 57897675 * 100:.1f}%). 자동으로 원형을 찾은 것이라 잘못 모인 낱말이 조금 남아 있습니다.</p></section>
<section><h2>그래프 1 — L0 포함, 전체 낱말로</h2><div class="fig">{chart(0, CUTS[:1], ['c0', 'c4'], 'L0 포함')}<div class="leg"><span><span class="dot c0"></span>L0</span><span><span class="dot c4"></span>그 뒤</span></div></div>
<p class="mut" style="margin-top:8px">세로는 상위 2,500 원형이 덮는 대사를 100%로 놓은 누적 몫입니다. 낱말 {CUTS[0]}개가 {covp(CUTS[0]):.0f}%를 덮습니다.</p></section>
<section><h2>그래프 2 — L0 제외, {CUTS[0] + 1}위부터 남은 낱말로</h2><div class="fig">{chart(CUTS[0], CUTS[1:2], ['c2', 'c4'], 'L0 제외')}<div class="leg"><span><span class="dot c2"></span>L1</span><span><span class="dot c4"></span>그 뒤</span></div></div>
<p class="mut" style="margin-top:8px">L0가 덮는 {covp(CUTS[0]):.0f}%를 빼고 남은 {100 - covp(CUTS[0]):.0f}%를 100%로 놓았습니다. 그 55%에 닿는 {CUTS[1]:,}위가 L1의 끝입니다.</p></section>
<section><h2>그래프 3 — L0 · L1 제외, {CUTS[1] + 1}위부터 남은 낱말로</h2><div class="fig">{chart(CUTS[1], CUTS[2:5], ['c3', 'c5', 'c6', 'c4'], 'L0·L1 제외')}<div class="leg"><span><span class="dot c3"></span>L2</span><span><span class="dot c5"></span>L3</span><span><span class="dot c6"></span>L4</span><span><span class="dot c4"></span>학습범위 밖</span></div></div>
<p class="mut" style="margin-top:8px">L0 · L1이 덮는 {covp(CUTS[1]):.0f}%를 빼고 남은 {100 - covp(CUTS[1]):.0f}%를 100%로 놓았습니다. 60 · 70 · 80%에서 끊어 L2 · L3 · L4가 됩니다.</p></section>
<section><h2>낱말 목록 — {CUTS[-1]:,}위가 기준</h2>
<p class="mut">학습 범위 안에서 가르치지 않을 낱말 {exn}개는 지우지 않고 「비속어로 제외」 · 「영어로 제외」라고 적었고, {CUTS[-1] + 1:,}위부터 {OUT_END:,}위까지는 「학습범위 밖」으로 두었습니다. 뜻이 비어 있는 낱말 {nogloss:,}개는 아직 뜻풀이를 만들지 않은 것입니다. 독음은 자동으로 붙였습니다.</p>
<div style="margin-top:14px">{lists}</div></section>
</main>'''
i = page.index('<main>')
page = '<!DOCTYPE html>\n<html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">\n' + page[:i] + '</head><body>\n' + page[i:] + '\n</body></html>\n'
open('data/review/progress/es_cliff_progress.html', 'w', encoding='utf-8').write(page)
print('끝 순위', CUTS, '옵션', OPTS, {l: WS[l] for l in LV}, '아는 낱말', [round(known(x), 1) for x in CUTS], len(page) // 1024, 'KB', '뜻 없음', nogloss)
