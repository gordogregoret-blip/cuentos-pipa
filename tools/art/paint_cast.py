#!/usr/bin/env python3
"""Pinta cada personaje ENTERO (una sola imagen, misma luz y pincelada) y lo
corta en las piezas del rig. La geometría sale de tools/art/rigs.json, que
vuelca Godot desde CharacterDefs (tools/art/dump_rigs.gd).

Las partes tapadas de cada pieza se rellenan desde lo visible de la misma pieza
(cv2.inpaint); ojos, bocas y pico son vectoriales y van encima, así que se
borran de la cabeza pintada con un relleno suave de la piel de alrededor.

    godot --headless -s tools/art/dump_rigs.gd
    uv run --no-project --with pillow --with numpy --with opencv-python-headless \
        python tools/art/paint_cast.py gato --nostroke --noise 0.25 --tag _final --write
"""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
import tempfile
from pathlib import Path
from typing import Callable

import cv2
import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).parent))
import paint  # noqa: E402

CAST = Path("art/cast")
SH = CAST / "shared"
OUT = Path("build/paint_cast")
RIGS = Path(__file__).parent / "rigs.json"
PAD = 60

PROMPTS = {
    "pipa": "a small round chubby egg-shaped chick character, cream feathers, dark brown hood-like cap of "
            "feathers, red-brown wings at its sides, wearing a short teal vest over its round cream belly, "
            "small orange feet",
    "oso": "a cute round brown bear cub character with a yellow bow tie",
    "perro": "a cute round chubby tan puppy character standing upright on two legs like a plush toy, front "
             "view, round belly, short arms, floppy brown ears and a teal collar with a gold tag",
    "gato": "a cute round chubby kitten character standing upright on two legs like a plush toy, front view, "
            "round belly, short arms, pointy ears",
    "coneja": "a cute round chubby bunny character standing upright on two legs like a plush toy, front view, "
              "round belly, short arms, long ears",
}
STYLE = ("full body, standing, traditional watercolor illustration from a classic children's picture book, "
         "visible soft brush strokes, wet-on-wet watercolor washes, pigment granulation, colored pencil "
         "details, soft painted shading and volume, warm natural light from the upper left, no outlines, "
         "painterly, by a professional picture book illustrator")
NEG = paint.NEGATIVE + ", thick black outlines, flat vector, flat colors, sticker, clipart, digital art, cel shading"


def load_rigs(path: Path = RIGS) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def flatten(rig: dict) -> list[dict]:
    """Piezas con textura en coordenadas del rig (compone la pose del padre)."""
    by_name = {p["name"]: p for p in rig["parts"]}

    def world(p: dict) -> tuple[tuple[float, float], float]:
        x, y = p["pos"]
        if not p.get("parent"):
            return (x, y), p["rot"]
        (px, py), pr = world(by_name[p["parent"]])
        c, s = math.cos(pr), math.sin(pr)
        return (px + c * x - s * y, py + s * x + c * y), pr + p["rot"]

    out = []
    for p in rig["parts"]:
        if not p["tex"]:
            continue
        pos, rot = world(p)
        out.append({**p, "pos": pos, "rot": rot})
    return out


NOSTROKE = False


def tex(name: str) -> Image.Image:
    p = CAST / name
    if not p.exists():
        p = SH / name
    stem = Path(name).stem
    if not NOSTROKE or stem.startswith(("ojo", "boca", "ceja", "pipa_pico")):
        return paint.rasterize(p)
    xml = re.sub(r'stroke-width="[^"]*"', 'stroke-width="0"', p.read_text(encoding="utf-8"))
    tmp = Path(tempfile.gettempdir()) / f"ns_{name}"
    tmp.write_text(xml, encoding="utf-8")
    return paint.rasterize(tmp)


def fwd(pos, rot, mirror, off):
    """Coeficientes AFFINE de PIL: píxel de la textura (u,v) -> punto del lienzo."""
    c, s = math.cos(rot), math.sin(rot)
    m = -1.0 if mirror else 1.0
    a, b = c * m, -s
    d, e = s * m, c
    cx = pos[0] + c * m * off[0] - s * off[1]
    cy = pos[1] + s * m * off[0] + c * off[1]
    return a, b, cx, d, e, cy


def inv(a, b, c, d, e, f):
    det = a * e - b * d
    ia, ib, id_, ie = e / det, -b / det, -d / det, a / det
    return ia, ib, -(ia * c + ib * f), id_, ie, -(id_ * c + ie * f)


def build(name: str, rigs: dict | None = None, load: Callable[[str], Image.Image] = tex):
    rig = (rigs or load_rigs())[name]
    items = []
    minx = miny = 1e9
    maxx = maxy = -1e9
    for p in flatten(rig):
        if p.get("hidden"):
            continue
        im = load(p["tex"])
        co = fwd(p["pos"], p["rot"], p["mirror"], rig["offsets"][p["tex"]])
        for u, v in [(0, 0), (im.width, 0), (0, im.height), (im.width, im.height)]:
            x = co[0] * u + co[1] * v + co[2]
            y = co[3] * u + co[4] * v + co[5]
            minx, maxx, miny, maxy = min(minx, x), max(maxx, x), min(miny, y), max(maxy, y)
        items.append((p["name"], Path(p["tex"]).stem, im, co, p["kind"]))
    ox, oy = -minx + PAD, -miny + PAD
    W, H = int(maxx - minx + 2 * PAD), int(maxy - miny + 2 * PAD)
    layers = []
    for pn, stem, im, co, kind in items:
        a, b, c, d, e, f = co
        world = (a, b, c + ox, d, e, f + oy)
        layer = im.transform((W, H), Image.AFFINE, inv(*world), Image.BICUBIC)
        layers.append((pn, stem, im, world, kind, layer))
    return (W, H), layers


def _skin_fill(pa: np.ndarray, known: np.ndarray, hole: np.ndarray, base: np.ndarray) -> np.ndarray:
    """Tapa `hole` con un promedio suave de la piel de su alrededor (sin vetas).

    Solo cuenta la piel parecida a la del borde del hueco (no la gorra ni el
    hocico de otro color), y en varias escalas: lejos de la piel conocida el
    promedio fino no tiene datos y se usa uno más ancho."""
    ring = cv2.dilate(hole.astype(np.uint8), np.ones((31, 31), np.uint8)).astype(bool) & known
    if not ring.any():
        return base
    med = np.median(pa[ring].astype(np.float32), axis=0)
    dist2 = ((pa.astype(np.float32) - med) ** 2).sum(axis=2)
    k = known.astype(np.float32) * np.exp(-dist2 / (2 * 45.0 ** 2))
    smooth = np.zeros(pa.shape, np.float32)
    got = np.zeros(k.shape + (1,), np.float32)
    for sigma in (14, 30, 60):
        num = cv2.GaussianBlur(pa.astype(np.float32) * k[..., None], (0, 0), sigma)
        den = cv2.GaussianBlur(k, (0, 0), sigma)[..., None]
        w = np.clip(den / 0.15, 0, 1) * (1 - got)
        smooth += w * num / (den + 1e-4)
        got += w
    smooth = np.clip(smooth / np.maximum(got, 1e-4), 0, 255)
    soft = cv2.GaussianBlur(hole.astype(np.float32), (0, 0), 4)[..., None]
    return base * (1 - soft) + smooth * soft


def cut(painted: Image.Image, layers: list, size: tuple[int, int], face_px: int, write: bool) -> None:
    W, H = size
    alphas = [np.asarray(l[5].getchannel("A"), dtype=np.float32) / 255 for l in layers]
    face = np.zeros((H, W), np.uint8)
    for (pn, stem, im, world, kind, layer), al in zip(layers, alphas):
        if kind == "face":
            m = (al > 0.05).astype(np.uint8)
            if pn.startswith("ojo"):
                # Ojo pintado + ceja/párpado que la IA suele dibujarle encima.
                m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (face_px, face_px)))
                m |= np.roll(m, -face_px // 3, axis=0) | np.roll(m, face_px // 4, axis=0)
            else:
                m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15)))
            face |= m
    pa = np.asarray(painted.convert("RGB"))
    done = set()
    for i, (pn, stem, im, world, kind, layer) in enumerate(layers):
        if kind == "face" or stem in done:
            continue
        done.add(stem)
        mine = alphas[i] > 0.05
        above = np.zeros_like(mine)
        for j in range(i + 1, len(layers)):
            if layers[j][4] != "face":
                above |= alphas[j] > 0.5
        hole = (mine & above) | (mine & (face > 0) if pn == "cabeza_sprite" else np.zeros_like(mine))
        # Lo tapado se inventa desde lo visible de la MISMA pieza.
        known = mine & ~hole
        src = pa.copy()
        src[~known] = 0
        fill = cv2.inpaint(src, (~known).astype(np.uint8) * 255, 7, cv2.INPAINT_TELEA)
        if pn == "cabeza_sprite":
            # La cara: promedio suave de la piel de alrededor (sin vetas).
            fh = mine & (face > 0)
            out = fill.astype(np.float32)
            n, lab = cv2.connectedComponents(fh.astype(np.uint8))
            for ci in range(1, n):  # cada ojo y la boca por separado
                comp = lab == ci
                out = _skin_fill(pa, known, comp, out)
            fill = out.astype(np.uint8)
        piece = Image.fromarray(fill).transform(im.size, Image.AFFINE, world, Image.BICUBIC).convert("RGBA")
        piece.putalpha(im.getchannel("A").filter(ImageFilter.GaussianBlur(0.6)))
        piece.save(OUT / f"{stem}.png")
        if write:
            piece.save(CAST / f"{stem}.png")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="+")
    ap.add_argument("--denoise", type=float, default=0.75)
    ap.add_argument("--strength", type=float, default=0.75)
    ap.add_argument("--seed", type=int, default=3)
    ap.add_argument("--nostroke", action="store_true")
    ap.add_argument("--tag", default="")
    ap.add_argument("--noise", type=float, default=0.0)
    ap.add_argument("--reuse", action="store_true", help="recorta de nuevo la pintura guardada (sin ComfyUI)")
    ap.add_argument("--face", type=int, default=41)
    ap.add_argument("--write", action="store_true", help="escribe los .png al lado de los .svg")
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    global NOSTROKE
    NOSTROKE = args.nostroke
    rigs = load_rigs()
    for name in args.names:
        (W, H), layers = build(name, rigs)
        comp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for *_, layer in layers:
            comp.alpha_composite(layer)
        comp.save(OUT / f"{name}_vector.png")
        if args.reuse:
            painted = Image.open(OUT / f"{name}_painted{args.tag}.png").convert("RGBA")
        else:
            canvas, box = paint.to_canvas(comp, 1024)
            if args.noise:
                rng = np.random.default_rng(args.seed)
                arr = np.asarray(canvas, np.float32)
                n = cv2.GaussianBlur(rng.normal(0, 1, arr.shape[:2]).astype(np.float32), (0, 0), 6)
                n = n / (np.abs(n).max() + 1e-6)
                arr = arr * (1 + args.noise * n[..., None]) + rng.normal(0, 10 * args.noise, arr.shape)
                canvas = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
            up = paint.upload(canvas, f"cast_{name}.png")
            out = paint.run(paint.workflow(up, f"{PROMPTS[name]}, {STYLE}", args.seed, args.denoise,
                                           args.strength, NEG))
            painted = out.crop(box).resize((W, H), Image.LANCZOS).convert("RGBA")
            whole = painted.copy()
            whole.putalpha(comp.getchannel("A"))
            whole.save(OUT / f"{name}_painted{args.tag}.png")
        cut(painted, layers, (W, H), args.face, args.write)
        print(name, "ok", W, H)


if __name__ == "__main__":
    main()
