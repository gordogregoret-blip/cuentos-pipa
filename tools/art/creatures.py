#!/usr/bin/env python3
"""Criaturas de los cuentos armadas por piezas, como el elenco.

Escribe la guía vectorial de cada pieza en art/cast/<id>_<pieza>.svg (formas y
colores simples: después paint_cast.py las pinta a la acuarela) y genera
src/cast/CreatureDefs.gd con los offsets (origen del viewBox = pivote) y las
piezas de cada rig. Una sola fuente: no se copian números a mano.

Convención del rig (igual que CharacterDefs): origen en los pies, y hacia
arriba negativo; piezas en orden de dibujo; las alas y las patas delanteras se
llaman brazo_izq/brazo_der (así wave, fly_to y los gestos andan sin cambios);
ojos y boca son los vectoriales compartidos, hijos de "cabeza".

    uv run --no-project python tools/art/creatures.py
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CAST = ROOT / "art" / "cast"
GD = ROOT / "src" / "cast" / "CreatureDefs.gd"

INK = "#4A2E22"
S = f'stroke="{INK}" stroke-width="8" stroke-linejoin="round" stroke-linecap="round"'
S6 = f'stroke="{INK}" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"'
CHEEK = "#F4A6A0"

SHARED_MOUTH = {"closed": "shared/boca_sonrisa.svg", "talk": "shared/boca_hablando.svg",
                "happy": "shared/boca_feliz.svg", "sad": "shared/boca_triste.svg"}


def svg(vb: tuple[int, int, int, int], body: str) -> str:
    x, y, w, h = vb
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x} {y} {w} {h}" width="{w}" height="{h}">\n'
            f"{body}\n</svg>\n")


def cheeks(dx: float, y: float, s: float = 1.0) -> str:
    return "".join(f'<ellipse cx="{sx * dx}" cy="{y}" rx="{20 * s}" ry="{12 * s}" fill="{CHEEK}"/>' for sx in (-1, 1))


def leg(color: str, w: int = 64, h: int = 90) -> tuple[tuple[int, int, int, int], str]:
    """Pata: pivote arriba (cadera), el pie abajo."""
    return ((-w // 2 - 6, -26, w + 12, h + 32),
            f'<rect x="{-w / 2}" y="-20" width="{w}" height="{h}" rx="{w * 0.44}" fill="{color}" {S}/>')


def beak(open_: bool, color: str = "#F59B2F") -> tuple[tuple[int, int, int, int], str]:
    """Pico redondeado de frente (pteras, gallo, pato): pivote en el centro."""
    if open_:
        b = (f'<path d="M-34 -10 Q0 -26 34 -10 Q0 4 -34 -10 Z" fill="{color}" {S6}/>'
             f'<path d="M-26 4 Q0 30 26 4 Q0 14 -26 4 Z" fill="#E0782A" {S6}/>')
    else:
        b = f'<path d="M-34 -8 Q0 -26 34 -8 Q0 22 -34 -8 Z" fill="{color}" {S6}/>'
    return (-42, -34, 84, 70), b


# ------------------------------------------------------------------ criaturas
# Cada criatura: piezas {archivo: (viewBox, svg)} y partes del rig en orden de
# dibujo: (nombre, archivo|"", pos, rot, extras).

def rex():
    c, d, belly = "#8FC27A", "#6FA35C", "#F3E3B5"
    files = {
        "rex_cola": ((-250, -60, 262, 140),
                     f'<path d="M0 -40 Q-150 -20 -236 60 Q-120 56 0 44 Z" fill="{c}" {S}/>'),
        "rex_pata": leg(d, 70, 96),
        "rex_cuerpo": ((-186, -496, 372, 440),
                       f'<ellipse cx="0" cy="-270" rx="176" ry="215" fill="{c}" {S}/>'
                       f'<ellipse cx="0" cy="-235" rx="108" ry="150" fill="{belly}"/>'),
        "rex_brazo": ((-24, -18, 48, 84), f'<rect x="-17" y="-12" width="34" height="70" rx="17" fill="{c}" {S}/>'),
        "rex_cabeza": ((-168, -262, 336, 276),
                       f'<path d="M-70 -228 q20 -40 40 0 q20 -40 40 0 q20 -40 40 0" fill="{d}" {S6}/>'
                       f'<ellipse cx="0" cy="-120" rx="158" ry="128" fill="{c}" {S}/>'
                       f'<ellipse cx="0" cy="-60" rx="92" ry="52" fill="{belly}"/>' + cheeks(100, -78)),
    }
    parts = [
        ("cola", "rex_cola", (-140, -150), 0.0, {"follow": 0.8, "sway": 0.05}),
        ("pata_izq", "rex_pata", (-62, -84), 0.0, {}),
        ("pata_der", "rex_pata", (62, -84), 0.0, {"mirror": True}),
        ("cuerpo", "rex_cuerpo", (0, -46), 0.0, {}),
        ("brazo_izq", "rex_brazo", (-128, -360), 0.5, {}),
        ("brazo_der", "rex_brazo", (128, -360), -0.5, {}),
        ("cabeza", "", (0, -520), 0.0, {}),
        ("cabeza_sprite", "rex_cabeza", (0, 0), 0.0, {"parent": "cabeza"}),
        ("ojo_izq", "shared/ojo_abierto.svg", (-58, -140), 0.0, {"parent": "cabeza"}),
        ("ojo_der", "shared/ojo_abierto.svg", (58, -140), 0.0, {"parent": "cabeza"}),
        ("boca", "shared/boca_sonrisa.svg", (0, -66), 0.0, {"parent": "cabeza"}),
    ]
    return files, parts, {"mouth": SHARED_MOUTH, "shadow": (380, 50), "quirk": "saltito", "height": 790}


def brachi():
    c, d, belly = "#A8C7E8", "#86A9D0", "#DCE9F5"
    files = {
        "brachi_cola": ((-262, -60, 274, 130),
                        f'<path d="M0 -40 Q-160 -10 -250 50 Q-130 50 0 40 Z" fill="{c}" {S}/>'),
        "brachi_pata": leg(d, 66, 100),
        "brachi_cuerpo": ((-222, -356, 444, 300),
                          f'<ellipse cx="0" cy="-205" rx="210" ry="138" fill="{c}" {S}/>'
                          f'<ellipse cx="0" cy="-160" rx="130" ry="70" fill="{belly}"/>'),
        "brachi_cuello": ((-58, -350, 150, 366),
                          f'<path d="M-46 4 Q-30 -200 6 -336 L80 -336 Q66 -200 50 4 Z" fill="{c}" {S}/>'),
        "brachi_cabeza": ((-104, -126, 208, 140),
                          f'<ellipse cx="0" cy="-56" rx="94" ry="64" fill="{c}" {S}/>' + cheeks(58, -34, 0.8)),
    }
    parts = [
        ("cola", "brachi_cola", (-170, -190), 0.0, {"follow": 0.8, "sway": 0.05}),
        ("pata_izq", "brachi_pata", (-150, -96), 0.0, {}),
        ("pata_der", "brachi_pata", (50, -96), 0.0, {}),
        ("cuello", "brachi_cuello", (120, -300), 0.0, {}),
        ("cuerpo", "brachi_cuerpo", (0, -60), 0.0, {}),
        ("brazo_izq", "brachi_pata", (-70, -96), 0.0, {}),
        ("brazo_der", "brachi_pata", (135, -96), 0.0, {"mirror": True}),
        ("cabeza", "", (163, -630), 0.0, {}),
        ("cabeza_sprite", "brachi_cabeza", (0, 0), 0.0, {"parent": "cabeza"}),
        ("ojo_izq", "shared/ojo_abierto.svg", (-34, -66), 0.0, {"parent": "cabeza"}),
        ("ojo_der", "shared/ojo_abierto.svg", (34, -66), 0.0, {"parent": "cabeza"}),
        ("boca", "shared/boca_sonrisa.svg", (0, -24), 0.0, {"parent": "cabeza"}),
    ]
    return files, parts, {"mouth": SHARED_MOUTH, "shadow": (460, 50), "quirk": "curioso", "height": 790}


def tina():
    c, d, frill, horn = "#F2B880", "#D99A62", "#E6A3B4", "#FFF6E8"
    files = {
        "tina_cola": ((-150, -50, 162, 110), f'<path d="M0 -34 Q-90 -10 -138 40 Q-70 40 0 34 Z" fill="{c}" {S}/>'),
        "tina_pata": leg(d, 62, 84),
        "tina_cuerpo": ((-226, -326, 452, 280),
                        f'<ellipse cx="0" cy="-185" rx="214" ry="128" fill="{c}" {S}/>'
                        f'<ellipse cx="0" cy="-140" rx="130" ry="60" fill="#F8D7B0"/>'),
        "tina_cabeza": ((-140, -268, 280, 330),
                        f'<ellipse cx="0" cy="-110" rx="130" ry="120" fill="{frill}" {S}/>'
                        f'<path d="M-52 -96 l-18 -92 l50 78 Z" fill="{horn}" {S6}/>'
                        f'<path d="M52 -96 l18 -92 l-50 78 Z" fill="{horn}" {S6}/>'
                        f'<ellipse cx="0" cy="-30" rx="104" ry="88" fill="{c}" {S}/>'
                        f'<path d="M0 6 l-12 -34 l24 0 Z" fill="{horn}" {S6}/>' + cheeks(66, -4, 0.9)),
    }
    parts = [
        ("cola", "tina_cola", (-200, -170), 0.0, {"follow": 0.8, "sway": 0.05}),
        ("pata_izq", "tina_pata", (-150, -80), 0.0, {}),
        ("pata_der", "tina_pata", (60, -80), 0.0, {}),
        ("cuerpo", "tina_cuerpo", (0, -50), 0.0, {}),
        ("brazo_izq", "tina_pata", (-75, -80), 0.0, {}),
        ("brazo_der", "tina_pata", (140, -80), 0.0, {"mirror": True}),
        ("cabeza", "", (190, -240), 0.0, {}),
        ("cabeza_sprite", "tina_cabeza", (0, 0), 0.0, {"parent": "cabeza"}),
        ("ojo_izq", "shared/ojo_abierto.svg", (-40, -46), 0.0, {"parent": "cabeza"}),
        ("ojo_der", "shared/ojo_abierto.svg", (40, -46), 0.0, {"parent": "cabeza"}),
        ("boca", "shared/boca_sonrisa.svg", (0, 22), 0.0, {"parent": "cabeza"}),
    ]
    return files, parts, {"mouth": SHARED_MOUTH, "shadow": (470, 50), "quirk": "saltito", "height": 560}


def ptera(baby: bool):
    k = 0.72 if baby else 1.0
    c, w, belly = ("#F7B3C2", "#F28FA3", "#FDE3E8") if baby else ("#C9A3E0", "#A884C9", "#EFE3F6")
    p = "ptera_bebe" if baby else "mama_ptera"

    def n(v: float) -> int:
        return int(round(v * k))

    files = {
        f"{p}_ala": ((n(-330), n(-170), n(346), n(250)),
                     f'<path d="M0 {n(-20)} Q{n(-210)} {n(-160)} {n(-320)} {n(-20)} Q{n(-250)} {n(-40)} {n(-200)} {n(20)} '
                     f'Q{n(-150)} {n(-10)} {n(-100)} {n(40)} Q{n(-50)} {n(10)} 0 {n(60)} Z" fill="{w}" {S}/>'),
        f"{p}_cuerpo": ((n(-110), n(-350), n(220), n(360)),
                        f'<ellipse cx="0" cy="{n(-190)}" rx="{n(98)}" ry="{n(150)}" fill="{c}" {S}/>'
                        f'<ellipse cx="0" cy="{n(-160)}" rx="{n(62)}" ry="{n(100)}" fill="{belly}"/>'
                        f'<ellipse cx="{n(-36)}" cy="{n(-30)}" rx="{n(26)}" ry="{n(18)}" fill="#F59B2F" {S6}/>'
                        f'<ellipse cx="{n(36)}" cy="{n(-30)}" rx="{n(26)}" ry="{n(18)}" fill="#F59B2F" {S6}/>'),
        f"{p}_cabeza": ((n(-112), n(-250), n(224), n(262)),
                        f'<path d="M{n(-20)} {n(-150)} Q{n(-90)} {n(-250)} {n(-40)} {n(-236)} Q{n(10)} {n(-200)} {n(20)} {n(-150)} Z" fill="{w}" {S6}/>'
                        f'<ellipse cx="0" cy="{n(-96)}" rx="{n(104)}" ry="{n(92)}" fill="{c}" {S}/>'
                        + cheeks(n(64), n(-60), k)),
    }
    parts = [
        ("brazo_izq", f"{p}_ala", (n(-60), n(-280)), 0.0, {"follow": 0.6, "sway": 0.04}),
        ("brazo_der", f"{p}_ala", (n(60), n(-280)), 0.0, {"mirror": True, "follow": 0.6, "sway": 0.04}),
        ("cuerpo", f"{p}_cuerpo", (0, 0), 0.0, {}),
        ("cabeza", "", (0, n(-310)), 0.0, {}),
        ("cabeza_sprite", f"{p}_cabeza", (0, 0), 0.0, {"parent": "cabeza"}),
        ("ojo_izq", "shared/ojo_abierto.svg", (n(-40), n(-118)), 0.0, {"parent": "cabeza"}),
        ("ojo_der", "shared/ojo_abierto.svg", (n(40), n(-118)), 0.0, {"parent": "cabeza"}),
        ("boca", "pico_cerrado.svg", (0, n(-50)), 0.0, {"parent": "cabeza"}),
    ]
    extra = {"mouth": {"closed": "pico_cerrado.svg", "talk": "pico_abierto.svg",
                       "happy": "pico_abierto.svg", "sad": "pico_cerrado.svg"},
             "shadow": (n(220), n(36)) if baby else (0, 0), "quirk": "aletear", "height": n(560),
             "wave_up": -1.9}
    return files, parts, extra


def coco():
    c, o = "#FFE08A", "#F59B2F"
    files = {
        "coco_pata": ((-40, -16, 80, 70), f'<path d="M-30 30 Q0 -10 30 30 Q0 44 -30 30 Z" fill="{o}" {S6}/>'
                                            f'<rect x="-8" y="-10" width="16" height="36" fill="{o}"/>'),
        "coco_cuerpo": ((-176, -330, 352, 300),
                        f'<ellipse cx="0" cy="-180" rx="166" ry="140" fill="{c}" {S}/>'
                        f'<ellipse cx="0" cy="-150" rx="100" ry="80" fill="#FFF0C2"/>'),
        "coco_ala": ((-70, -24, 96, 200), f'<path d="M0 -14 Q-70 40 -40 180 Q10 120 18 0 Z" fill="#F6CF62" {S}/>'),
        "coco_cabeza": ((-130, -246, 260, 256),
                        f'<ellipse cx="0" cy="-118" rx="120" ry="116" fill="{c}" {S}/>'
                        f'<path d="M-6 -232 q10 -30 22 0" fill="none" {S6}/>' + cheeks(70, -70)),
    }
    parts = [
        ("pata_izq", "coco_pata", (-60, -30), 0.0, {}),
        ("pata_der", "coco_pata", (60, -30), 0.0, {"mirror": True}),
        ("cuerpo", "coco_cuerpo", (0, 0), 0.0, {}),
        ("brazo_izq", "coco_ala", (-150, -240), 0.15, {"follow": 0.6, "sway": 0.02}),
        ("brazo_der", "coco_ala", (150, -240), -0.15, {"mirror": True, "follow": 0.6, "sway": 0.02}),
        ("cabeza", "", (0, -300), 0.0, {}),
        ("cabeza_sprite", "coco_cabeza", (0, 0), 0.0, {"parent": "cabeza"}),
        ("ojo_izq", "shared/ojo_abierto.svg", (-44, -140), 0.0, {"parent": "cabeza"}),
        ("ojo_der", "shared/ojo_abierto.svg", (44, -140), 0.0, {"parent": "cabeza"}),
        ("boca", "pico_cerrado.svg", (0, -70), 0.0, {"parent": "cabeza"}),
    ]
    extra = {"mouth": {"closed": "pico_cerrado.svg", "talk": "pico_abierto.svg",
                       "happy": "pico_abierto.svg", "sad": "pico_cerrado.svg"},
             "shadow": (300, 44), "quirk": "aletear", "height": 560, "wave_up": -1.9}
    return files, parts, extra


def kiko():
    c, comb, tail, o = "#FFF1DA", "#E8806E", "#7FC28E", "#F59B2F"
    files = {
        "kiko_cola": ((-150, -190, 170, 210),
                      f'<path d="M0 0 Q-60 -170 -130 -170 Q-90 -100 -110 -30 Q-60 -60 0 0 Z" fill="{tail}" {S}/>'),
        "kiko_pata": ((-40, -16, 80, 70), f'<path d="M-30 30 Q0 -10 30 30 Q0 44 -30 30 Z" fill="{o}" {S6}/>'
                                            f'<rect x="-8" y="-10" width="16" height="36" fill="{o}"/>'),
        "kiko_cuerpo": ((-160, -310, 320, 290),
                        f'<ellipse cx="0" cy="-170" rx="150" ry="132" fill="{c}" {S}/>'),
        "kiko_ala": ((-70, -24, 96, 190), f'<path d="M0 -14 Q-70 40 -40 170 Q10 110 18 0 Z" fill="#F3DDBB" {S}/>'),
        "kiko_cabeza": ((-110, -276, 220, 300),
                        f'<path d="M-50 -196 q14 -60 34 0 q14 -60 34 0 q14 -60 34 6" fill="{comb}" {S6}/>'
                        f'<ellipse cx="0" cy="-108" rx="100" ry="100" fill="{c}" {S}/>'
                        f'<ellipse cx="0" cy="-2" rx="16" ry="24" fill="{comb}" {S6}/>' + cheeks(60, -60, 0.9)),
    }
    parts = [
        ("cola", "kiko_cola", (-110, -170), 0.0, {"follow": 0.8, "sway": 0.06}),
        ("pata_izq", "kiko_pata", (-55, -30), 0.0, {}),
        ("pata_der", "kiko_pata", (55, -30), 0.0, {"mirror": True}),
        ("cuerpo", "kiko_cuerpo", (0, 0), 0.0, {}),
        ("brazo_izq", "kiko_ala", (-135, -220), 0.15, {"follow": 0.6, "sway": 0.02}),
        ("brazo_der", "kiko_ala", (135, -220), -0.15, {"mirror": True, "follow": 0.6, "sway": 0.02}),
        ("cabeza", "", (0, -280), 0.0, {}),
        ("cabeza_sprite", "kiko_cabeza", (0, 0), 0.0, {"parent": "cabeza"}),
        ("ojo_izq", "shared/ojo_abierto.svg", (-38, -130), 0.0, {"parent": "cabeza"}),
        ("ojo_der", "shared/ojo_abierto.svg", (38, -130), 0.0, {"parent": "cabeza"}),
        ("boca", "pico_cerrado.svg", (0, -62), 0.0, {"parent": "cabeza"}),
    ]
    extra = {"mouth": {"closed": "pico_cerrado.svg", "talk": "pico_abierto.svg",
                       "happy": "pico_abierto.svg", "sad": "pico_cerrado.svg"},
             "shadow": (280, 44), "quirk": "aletear", "height": 600, "wave_up": -1.9}
    return files, parts, extra


CREATURES = {"rex": rex, "brachi": brachi, "tina": tina, "mama_ptera": lambda: ptera(False),
             "ptera_bebe": lambda: ptera(True), "coco": coco, "kiko": kiko}


def gd_vec(v) -> str:
    return f"Vector2({v[0]}, {v[1]})"


def main() -> None:
    offsets: dict[str, tuple[int, int]] = {}
    shared = {"pico_cerrado": beak(False), "pico_abierto": beak(True)}
    for name, (vb, body) in shared.items():
        (CAST / f"{name}.svg").write_text(svg(vb, body), encoding="utf-8")
        offsets[f"{name}.svg"] = vb[:2]
    defs = []
    for cid, make in CREATURES.items():
        files, parts, extra = make()
        for name, (vb, body) in files.items():
            (CAST / f"{name}.svg").write_text(svg(vb, body), encoding="utf-8")
            offsets[f"{name}.svg"] = vb[:2]
        lines = []
        for pname, tex, pos, rot, ex in parts:
            d = [f'"name": "{pname}"']
            if tex:
                path = f"S + \"{tex[7:]}\"" if tex.startswith("shared/") else f'P + "{tex if tex.endswith(".svg") else tex + ".svg"}"'
                d.append(f'"tex": {path}')
            if pos != (0, 0):
                d.append(f'"pos": {gd_vec(pos)}')
            if rot:
                d.append(f'"rot": {rot}')
            for k, v in ex.items():
                d.append(f'"{k}": ' + ("true" if v is True else f'"{v}"' if isinstance(v, str) else str(v)))
            lines.append("\t\t\t{" + ", ".join(d) + "},")
        mouth = ", ".join(f'"{k}": ' + (f'S + "{v[7:]}"' if v.startswith("shared/") else f'P + "{v}"')
                          for k, v in extra["mouth"].items())
        more = "".join(f'\n\t\t"{k}": {v},' for k, v in (("wave_up", extra.get("wave_up")),) if v is not None)
        defs.append(
            f'\t"{cid}": {{\n\t\t"parts": [\n' + "\n".join(lines) + "\n\t\t],\n"
            f'\t\t"mouth": {{{mouth}}},\n\t\t"quirk": "{extra["quirk"]}",\n'
            f'\t\t"shadow": {gd_vec(extra["shadow"])},\n\t\t"height": {extra["height"]}.0,{more}\n\t}},')
    off = "\n".join(f'\t"{k}": {gd_vec(v)},' for k, v in sorted(offsets.items()))
    GD.write_text(
        "class_name CreatureDefs\nextends RefCounted\n"
        "## GENERADO por tools/art/creatures.py: no editar a mano.\n"
        "## Criaturas de los cuentos armadas por piezas (mismo formato que CharacterDefs).\n\n"
        'const P := "res://art/cast/"\nconst S := "res://art/cast/shared/"\n\n'
        f"const OFFSETS := {{\n{off}\n}}\n\n"
        f"const DEFS := {{\n" + "\n".join(defs) + "\n}\n", encoding="utf-8")
    print(f"{len(CREATURES)} criaturas, {len(offsets)} piezas -> {GD.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
