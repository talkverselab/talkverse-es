#!/usr/bin/env python3
"""역할로만 적힌 회화 조연에게 흔한 스페인 이름 붙이기(사용자 2026-12-25) — 편 JSON 의 speakers 이름표만 바꾼다(대사·음성 그대로).
다시 돌려도 이미 바뀐 편은 건너뛴다. 이름 → 목소리는 tools/tts/make_plan.py CAST."""
import json, glob, os, re
NAMES = {  # 편: {화자: (옛 이름표, 새 이름)}
 'tv_02': {'C': ('Camarero', 'Sergio')},
 'l1_meet_03': {'B': ('Señor', 'Ramiro')}, 'l1_meet_07': {'B': ('Vecino', 'Julián')},
 'l1_shop_01': {'B': ('Dependienta', 'Laura')}, 'l1_shop_02': {'B': ('Vendedor', 'Vicente')},
 'l1_shop_03': {'B': ('Camarero', 'Álvaro')}, 'l1_shop_04': {'B': ('Camarera', 'Paula')},
 'l1_shop_06': {'B': ('Farmacéutica', 'Mercedes')}, 'l1_love_02': {'B': ('Alguien', 'Iván')},
 'l1_love_08': {'B': ('Padre', 'Andrés')}, 'l1_work_04': {'B': ('Jefa', 'Silvia')},
 'l1_work_06': {'B': ('Profesora', 'Ana')}, 'l2_meet_02': {'B': ('Vecino', 'Fernando')},
 'l2_meet_03': {'B': ('Peluquera', 'Vanesa')}, 'l2_shop_01': {'B': ('Recepcionista', 'Irene')},
 'l2_shop_02': {'B': ('Camarera', 'Sara')}, 'l2_shop_03': {'B': ('Guardia', 'Tomás')},
 'l2_shop_04': {'B': ('Doctora', 'Isabel')}, 'l2_shop_05': {'B': ('Camarero', 'Hugo')},
 'r2_life_b1': {'C': ('Vecina', 'Rosa')}, 'r4_g06_life': {'C': ('Vecina', 'Rosa')},
 'l2_work_01': {'B': ('Recepcionista', 'Cristina')}, 'l2_work_05': {'B': ('Jefa', 'Mónica')},
 'l3_taste_02': {'B': ('Monitor', 'Adrián')}, 'l3_taste_03': {'B': ('Chef', 'Joaquín')},
 'l3_taste_04': {'B': ('Vendedora', 'Amparo')}, 'l3_friends_09': {'B': ('Tío', 'Manolo')},
 'l3_meet_03': {'B': ('Señora', 'Encarna')}, 'l3_meet_04': {'B': ('Desconocido', 'Rubén')},
 'l3_meet_05': {'B': ('Taxista', 'Emilio')}, 'l3_meet_06': {'B': ('Madre', 'Teresa')},
 'l3_meet_07': {'B': ('Turista', 'Julien')},  # 프랑스어를 쓰는 관광객 → 프랑스 이름
 'l3_meet_08': {'B': ('Conductora', 'Inés')}, 'l3_meet_09': {'B': ('Empleado', 'Óscar')},
 'l3_meet_10': {'B': ('Bibliotecaria', 'Raquel')}, 'r3_s04_friends': {'B': ('Madre de Javi', 'Pepa')},
 'l3_shop_01': {'B': ('Agente', 'Ricardo')}, 'l3_shop_02': {'B': ('Camarera', 'Alba')},
 'l3_shop_03': {'B': ('Empleada', 'Patricia')}, 'l3_shop_04': {'B': ('Casero', 'Ernesto')},
 'l3_shop_05': {'B': ('Operadora', 'Natalia')}, 'l3_shop_06': {'B': ('Mecánico', 'Rafa')},
 'r3_s01_life': {'B': ('Casera', 'Consuelo')}, 'l3_work_01': {'B': ('Directora', 'Beatriz')},
 'r4_work_b1': {'B': ('Directora', 'Beatriz')}, 'l3_work_05': {'B': ('Jefe', 'Gonzalo')},
 'r4_g05_culture': {'C': ('Vigilante', 'Eduardo')}, 'r4_g04_friends': {'C': ('Camarera', 'Noelia')},
 'r4_g10_friends': {'D': ('Camarero', 'Marcos')}, 'r4_g08_study': {'B': ('Secretaria', 'Gloria')},
 'r4_g03_work': {'B': ('Compañera', 'Eva'), 'C': ('Jefe', 'Alberto')},
 'r5_t08_culture': {'C': ('Abuela', 'Dolores'), 'D': ('Primo', 'Nacho')},
 'r5_t01_life': {'C': ('Agente', 'Roberto')}, 'r5_t03_life': {'C': ('Doctora', 'Elvira')},
 'r5_t06_travel': {'C': ('Empleada', 'Claudia')},
 'r5_t02_work': {'B': ('Jefa', 'Lorena'), 'C': ('Compañero', 'Víctor'), 'D': ('Repartidor', 'Dani')},
}
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if __name__ == '__main__':
    n = 0
    for f in glob.glob(f'{R}/assets/data/dialogues/R*/*/*.json') + [f'{R}/data/newdlg/TV/tv_02.json']:
        m = NAMES.get(os.path.basename(f)[:-5])
        if not m: continue
        raw = open(f, encoding='utf-8').read(); d = json.loads(raw); s = raw
        for k, (old, new) in m.items():
            if d['speakers'][k] == new: continue
            assert d['speakers'][k] == old, (f, k, d['speakers'][k])
            i = s.index('"speakers"')
            s = s[:i] + re.sub(rf'("{k}"\s*:\s*)"{re.escape(old)}"', rf'\1"{new}"', s[i:], count=1)
        if s != raw:
            e = json.loads(s)
            for k, (old, new) in m.items(): assert e['speakers'][k] == new; d['speakers'][k] = new
            assert d == e, f  # 이름표 말고는 달라진 것이 없음
            open(f, 'w', encoding='utf-8').write(s); n += 1
    print('고친 파일', n)
