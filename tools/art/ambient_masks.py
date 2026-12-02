#!/usr/bin/env python3
"""Máscaras de ambiente de los fondos (stories/dino/art/<fondo>_amb.png).

R = agua (ondula y brilla), G = pasto (se mece; más fuerte hacia arriba de
cada mancha, donde están las puntas). Los polígonos están en coordenadas de
pantalla (0..1) medidas sobre los fondos en acuarela. Los fondos pintados no
tienen agua (el río y la cascada son objetos aparte), así que hoy solo hay pasto.

    uv run --no-project --with pillow --with numpy python tools/art/ambient_masks.py
    ... ambient_masks.py --fixture   # test/fixtures/stories/mini/art/rio_amb.png
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SIZE = (480, 270)
BLUR = 6

# fondo: {"water": [polígono, …], "grass": [polígono, …]}
MASKS: dict[str, dict[str, list[list[tuple[float, float]]]]] = {
    "bg_bosque": {"grass": [[(0, 0.8), (0.3, 0.74), (0.6, 0.78), (1, 0.72), (1, 1), (0, 1)]]},
    "bg_valle": {"grass": [
        [(0.05, 0.82), (0.25, 0.82), (0.25, 0.9), (0.05, 0.9)],
        [(0.78, 0.72), (0.98, 0.72), (0.98, 0.82), (0.78, 0.82)],
        [(0.58, 0.9), (0.78, 0.9), (0.78, 1), (0.58, 1)],
    ]},
    "bg_rio": {"grass": [[(0, 0.88), (0.22, 0.86), (0.25, 1), (0, 1)]]},
}


def make_mask(water: list, grass: list, size=SIZE) -> Image.Image:
    w, h = size
    layers = []
    for polys, tips in ((water, False), (grass, True)):
        img = Image.new("L", size, 0)
        d = ImageDraw.Draw(img)
        for poly in polys:
            d.polygon([(x * w, y * h) for x, y in poly], fill=255)
        a = np.asarray(img, dtype=np.float32) / 255.0
        if tips and a.any():
            # Más movimiento arriba de cada mancha (las puntas), nada en la base.
            rows = np.where(a.any(axis=1))[0]
            top, bottom = rows.min(), rows.max() + 1
            ramp = np.clip((bottom - np.arange(h)) / max(1, bottom - top), 0, 1)[:, None]
            a = a * (0.35 + 0.65 * ramp)
        img = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(BLUR))
        layers.append(img)
    zero = Image.new("L", size, 0)
    return Image.merge("RGB", (layers[0], layers[1], zero))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--fixture", action="store_true")
    args = ap.parse_args()
    if args.fixture:
        out = ROOT / "test" / "fixtures" / "stories" / "mini" / "art" / "rio_amb.png"
        make_mask([[(0, 0.6), (1, 0.6), (1, 0.8), (0, 0.8)]], [[(0, 0.85), (1, 0.85), (1, 1), (0, 1)]],
                  (64, 36)).save(out)
        print("escrito", out.relative_to(ROOT))
        return
    for bg, m in MASKS.items():
        out = ROOT / "stories" / "dino" / "art" / f"{bg}_amb.png"
        make_mask(m.get("water", []), m.get("grass", [])).save(out)
        print("escrito", out.relative_to(ROOT))


if __name__ == "__main__":
    main()
