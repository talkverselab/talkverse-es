#!/usr/bin/env python3
"""스페인어 필수 회화 10편 → 한 장짜리 보기 페이지(index.html). 한 화면 한 편, 채팅형.
  /usr/bin/python3 data/newdlg/TV/artifact/build.py [--reviewed]"""
import html, json, os, sys
D = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REVIEWED = '--reviewed' in sys.argv
WHY = {  # 01~05 는 원고에 why 칸이 없어 여기 둠
 'tv_01': '전화번호는 한 자리씩 읽는 숫자 0~9 를 한 번에 외우게 한다. 첫 만남에 바로 쓰는 말이다.',
 'tv_02': '스페인어 시간은 y cuarto · y media · menos cuarto 로 읽고, 한 시만 es la una 로 달라진다.',
 'tv_03': '약속을 잡으려면 요일이 먼저다. el lunes(이번 월요일)와 los lunes(월요일마다)가 관사 하나로 갈린다.',
 'tv_04': '값 묻기(¿cuánto cuesta?)와 유로·센트 읽기는 가게에서 매일 쓴다.',
 'tv_05': '집세·집값은 mil · cien mil · un millón 단위다. 큰 수를 끊어 읽는 법이 여기서 걸린다.',
}
CHIP = {'tv_06': '명사의 성', 'tv_07': 'tú 와 usted', 'tv_08': 'ser · estar', 'tv_09': '시제 1', 'tv_10': '시제 2'}
e = html.escape
eps = [json.load(open(f'{D}/tv_{i:02d}.json', encoding='utf-8')) for i in range(1, 11)]
chips, secs = [], []
for i, d in enumerate(eps, 1):
    topic, _, line = d['title'].partition(' · ')
    new = i > 5
    chips.append(f'<a href="#tv-{i:02d}">{i:02d} {e(CHIP.get(d["id"], topic))}</a>')
    sp = d['speakers']; others = ' · '.join(v for k, v in sp.items() if k != 'A')
    rows = []
    for t in d['turns']:
        a = t['speaker'] == 'A'
        who = '나' if a else sp[t['speaker']]
        rows.append(f'<li class="t {"a" if a else "b"}"><span class="who">{e(who)}</span><div class="bub"><p class="tl" lang="es">{e(t["tl"])}</p><p class="ko">{e(t["ko"])}</p></div></li>')
    prev = f'<a href="#tv-{i-1:02d}">← 이전 편</a>' if i > 1 else '<span></span>'
    nxt = f'<a href="#tv-{i+1:02d}">다음 편 →</a>' if i < 10 else '<span></span>'
    badge = '<span class="new">새 편</span>' if new else ''
    meta = f'상대 {e(others)} · {len(d["turns"])}줄' + (' · 존댓말(usted) 섞임' if d.get('register') == 'polite' else '')
    secs.append(f'''<section id="tv-{i:02d}" class="ep" aria-labelledby="h{i}">
<header><p class="no">{i:02d} / 10 {badge}</p>
<h2 id="h{i}"><span class="topic">{e(topic)}</span> {e(line)}</h2>
<p class="scene">{e(d["scene"])}</p>
<p class="why"><b>고른 까닭</b> {e(d.get("why") or WHY[d["id"]])}</p>
<p class="goal"><b>익히는 것</b> {e(d.get("goal", ""))}</p>
<p class="meta">{meta}</p></header>
<ol class="chat">{"".join(rows)}</ol>
<nav class="pn">{prev}{nxt}</nav>
</section>''')
state = '06~10 새 편(제미나이 검수 반영)' if REVIEWED else '06~10 새 편(검수 전)'
page = f'''<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>스페인어 필수 회화</title>
<meta name="claude:search" content="스페인어 학습 앱의 토크버스 필수 회화 10편 원고 모음. 한 화면에 한 편씩 채팅 모양으로 화자, 스페인어 원문, 한국어 뜻을 보여 주고 편 머리에 주제와 고른 까닭이 있다. 위쪽 번호 줄이나 이전·다음, 좌우 화살표 키로 편을 넘긴다. 숫자, 시간, 요일, 돈, 큰 숫자, 명사의 성, tú 와 usted, ser 와 estar, 시제 두 편.">
<style>
/* 한 화면 한 편: 위에 붙는 편 고르기 줄 + 가운데 680px 채팅 기둥 */
:root{{--bg:#f5f4f0;--card:#fffefb;--ink:#1d2330;--mut:#646b78;--line:#dedcd3;--acc:#a8650a;--on:#fff;--a:#fbe6bd;--b:#fff;--chip:#e9e6dc}}
@media(prefers-color-scheme:dark){{:root:not([data-theme="light"]){{color-scheme:dark;--bg:#16181d;--card:#1f2229;--ink:#ebe9e2;--mut:#9da3ae;--line:#343843;--acc:#f0b548;--on:#16181d;--a:#4a3a17;--b:#262a33;--chip:#262a33}}}}
:root[data-theme="dark"]{{color-scheme:dark;--bg:#16181d;--card:#1f2229;--ink:#ebe9e2;--mut:#9da3ae;--line:#343843;--acc:#f0b548;--on:#16181d;--a:#4a3a17;--b:#262a33;--chip:#262a33}}
*{{box-sizing:border-box}}body{{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 system-ui,-apple-system,"Apple SD Gothic Neo","Noto Sans KR",sans-serif}}
.top{{position:sticky;top:0;z-index:2;background:var(--bg);border-bottom:1px solid var(--line);padding:10px 16px 8px}}
.top h1{{font-size:17px;margin:0 0 8px}}.top h1 small{{font-weight:400;color:var(--mut);font-size:13px;margin-left:6px}}
.chips{{display:flex;gap:6px;overflow-x:auto;padding-bottom:4px}}
.chips a{{flex:none;padding:5px 10px;border-radius:999px;background:var(--chip);color:var(--ink);text-decoration:none;font-size:13px;white-space:nowrap}}
.chips a[aria-current]{{background:var(--acc);color:var(--on)}}
a:focus-visible{{outline:2px solid var(--acc);outline-offset:2px}}
main{{max-width:680px;margin:0 auto;padding:16px 16px 48px}}
.ep{{display:none}}.ep.on{{display:block}}
.no{{margin:0;color:var(--mut);font-size:13px;font-variant-numeric:tabular-nums}}.new{{color:var(--acc);border:1px solid var(--acc);border-radius:4px;padding:0 5px;font-size:12px;margin-left:6px}}
h2{{font-size:22px;line-height:1.3;margin:4px 0 10px;text-wrap:balance}}.topic{{color:var(--acc)}}
.scene{{margin:0 0 8px}}.why,.goal{{margin:0 0 8px;padding:10px 12px;background:var(--card);border:1px solid var(--line);border-radius:10px;font-size:14.5px}}.why b,.goal b{{color:var(--acc);margin-right:6px}}
.meta{{margin:0 0 14px;color:var(--mut);font-size:13px}}
.chat{{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:10px}}
.t{{display:flex;flex-direction:column;max-width:86%}}.t.a{{align-self:flex-end;align-items:flex-end}}
.who{{font-size:12px;color:var(--mut);margin:0 6px 2px}}
.bub{{padding:9px 13px;border-radius:16px;border:1px solid var(--line);background:var(--b)}}.t.a .bub{{background:var(--a);border-color:transparent}}
.tl{{margin:0;font-size:17px;font-weight:600}}.ko{{margin:2px 0 0;font-size:14px;color:var(--mut)}}.t.a .ko{{color:var(--ink);opacity:.75}}
.pn{{display:flex;justify-content:space-between;margin-top:24px}}.pn a{{color:var(--acc);text-decoration:none;padding:8px 4px}}
</style></head><body>
<div class="top"><h1>스페인어 필수 회화<small>10편 · 01~05 있던 편 · {state}</small></h1><nav class="chips" aria-label="편 고르기">{"".join(chips)}</nav></div>
<main>{"".join(secs)}</main>
<script>
function show(){{var id=/^#tv-\\d\\d$/.test(location.hash)?location.hash.slice(1):'tv-01';
document.querySelectorAll('.ep').forEach(function(s){{s.classList.toggle('on',s.id===id)}});
document.querySelectorAll('.chips a').forEach(function(a){{if(a.getAttribute('href')==='#'+id){{a.setAttribute('aria-current','true');a.scrollIntoView({{block:'nearest',inline:'center'}})}}else a.removeAttribute('aria-current')}});
window.scrollTo(0,0)}}
addEventListener('hashchange',show);show();
addEventListener('keydown',function(e){{var n=+((location.hash.match(/\\d\\d/)||['01'])[0]);if(e.key==='ArrowRight'&&n<10)location.hash='tv-'+String(n+1).padStart(2,'0');if(e.key==='ArrowLeft'&&n>1)location.hash='tv-'+String(n-1).padStart(2,'0')}});
</script></body></html>
'''
open(f'{D}/artifact/index.html', 'w', encoding='utf-8').write(page)
print('ok', len(page))
