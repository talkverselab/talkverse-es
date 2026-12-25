#!/usr/bin/env python3
"""화면 문구 원본 뽑기 — lib 의 tr('…')·trf('…') 글과 옛 사전(lib/core/l10n_dict.dart)의 키 → data/i18n/ui_src.json {"s": [한국어…]}.
보간 틀({0} {1})도 s 에 함께 둔다(trf 가 틀을 통째로 찾아 바꾼 뒤 값을 채운다).
  python3 tools/i18n/extract_ui.py          # 원본을 다시 쓰고, 언어마다 빠진 키 수를 알린다
  python3 tools/i18n/extract_ui.py --seed   # 처음 한 번: 옛 영어·일본어 사전을 번역 원고(data/i18n/tr/en.json·ja.json)로 옮김
새 문구가 생기면: 이 도구 → 빠진 키만 번역해 data/i18n/tr/<코드>.json 에 더함(지침 data/i18n/TRANSLATE_BRIEF.md) → tools/i18n/pack_ui.py → tools/script_publish.py --publish."""
import glob, json, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
un = lambda s: s.replace("\\'", "'").replace('\\n', '\n').replace('\\$', '$').replace('\\\\', '\\')
PAIR = re.compile(r"'((?:[^'\\]|\\.)*)'\s*:\s*'((?:[^'\\]|\\.)*)'")  # 한 줄에 여러 쌍도 있다


def dicts():
    src = (ROOT / 'lib/core/l10n_dict.dart').read_text(encoding='utf-8')
    names = ['kDictEn', 'kDictJa', 'kDictZh']; out = {}
    for i, n in enumerate(names):
        a = src.index(f'const Map<String, String> {n}'); b = src.index(f'const Map<String, String> {names[i + 1]}') if i + 1 < len(names) else len(src)
        out[n] = {un(k): un(v) for k, v in PAIR.findall(src[a:b])}
    return out


# 지금 코드에는 없지만 빌드 90 까지의 내려받기 화면이 쓰는 문구 — 서버 묶음에서 빠지면 옛 앱에 한국어로 나온다
OLD_BUILDS = {'나중에 — 그림 없이 먼저 열기', '그림 {0}장을 받지 못했어요. 인터넷 연결을 확인해 주세요.'}


def literals():
    lit = set(OLD_BUILDS)
    for f in glob.glob(str(ROOT / 'lib/**/*.dart'), recursive=True):
        if f.endswith('l10n_dict.dart'): continue
        t = Path(f).read_text(encoding='utf-8')
        lit |= {un(m.group(1)) for m in re.finditer(r"\btrf?\(\s*'((?:[^'\\]|\\.)*)'", t)}
        lit |= {m.group(1).replace('\\n', '\n') for m in re.finditer(r'\btrf?\(\s*"((?:[^"\\]|\\.)*)"', t)}
    # 화면에 tr() 로 띄우는 자료 속 이름 — L0 동네 지도 장소 이름·상황 묶음 제목(12-13)
    for rel, pick in (('assets/data/map_places.json', lambda d: [x.get('name', '') for x in (d['places'] if isinstance(d, dict) else d)]),
                      ('assets/data/sentences/es_l0_bundles.json', lambda d: [x.get('title', '') for x in (d['sets'] if isinstance(d, dict) else d)])):
        f = ROOT / rel
        if f.exists():
            lit |= set(pick(json.loads(f.read_text(encoding='utf-8'))))
    # 필수 회화(편 파일에 series 가 있는 편)의 제목·묶음 이름 — 목록 맨 위 줄에 tr() 로 띄운다(12-14)
    for f in glob.glob(str(ROOT / 'assets/data/dialogues/R*/*/*.json')):
        try:
            d = json.loads(Path(f).read_text(encoding='utf-8'))
        except Exception:
            continue
        if d.get('series'):
            lit |= {d['series'], d.get('title', '')}
    return lit


def main():
    D = dicts(); keys = sorted((literals() | set(D['kDictEn'])) - {''})
    keys = [k for k in keys if re.search('[가-힣]', k)]
    (ROOT / 'data/i18n').mkdir(parents=True, exist_ok=True)
    (ROOT / 'data/i18n/ui_src.json').write_text(json.dumps({'s': keys}, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
    print('원본', len(keys))
    if '--seed' in sys.argv:
        for code, n in (('en', 'kDictEn'), ('ja', 'kDictJa')):
            p = ROOT / f'data/i18n/tr/{code}.json'; p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(json.dumps({'s': {k: D[n].get(k, '') for k in keys}}, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
    for p in sorted(glob.glob(str(ROOT / 'data/i18n/tr/*.json'))):
        d = json.loads(Path(p).read_text(encoding='utf-8')).get('s', {})
        miss = [k for k in keys if not d.get(k)]
        print(Path(p).stem, '빠진 키', len(miss))


if __name__ == '__main__':
    main()
