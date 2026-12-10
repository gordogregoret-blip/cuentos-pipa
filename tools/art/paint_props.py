#!/usr/bin/env python3
"""Pinta de cero (sin el dibujo provisorio) los objetos y las tarjetas de
decisión de los cuentos, en la misma acuarela que el elenco.

Los objetos se pintan sobre papel blanco y se les saca el fondo con rembg
(isnet-general-use); las tarjetas son escenas completas y quedan con fondo.
Cada nombre se prueba con varias semillas (build/paint_props/<n>_<seed>.png);
la elegida se escribe en stories/<cuento>/art/<n>.png (Art.gd la prefiere al
.svg) y queda anotada en tools/art/picks.json["props"].

    uv run --no-project --with pillow --with numpy --with rembg --with onnxruntime \
        python tools/art/paint_props.py pez piedra --seeds 1,2,3
    ... python tools/art/paint_props.py --pick pez=2,piedra=1
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import paint  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "build" / "paint_props"
PICKS = Path(__file__).parent / "picks.json"
MAX_SIDE = 1024

STYLE = ("traditional watercolor illustration from a classic children's picture book, visible soft brush "
         "strokes, wet-on-wet watercolor washes, pigment granulation, colored pencil details, soft painted "
         "shading and volume, warm natural light from the upper left, no outlines, painterly, by a "
         "professional picture book illustrator")
ISOLATED = ", isolated on a plain white paper background, centered, whole subject visible with white margin " \
           "around, nothing else"
NEG = (paint.NEGATIVE + ", thick black outlines, flat vector, sticker, clipart, digital art, cel shading, "
       "text, letters, words, label, sign, frame, border, multiple subjects, cropped, cut off, "
       "realistic, scary, sharp teeth")
NEG_ISOLATED = ", scenery, landscape, ground, grass, horizon"
ON_SKY = ", isolated on a plain flat light blue background, centered, whole subject visible with margin around"

SQ, WIDE, TALL, CARD = (1024, 1024), (1216, 832), (832, 1216), (1216, 768)

# nombre: (cuento, tamaño, descripción, recorte, negativo extra)
# recorte: True = rembg sobre papel blanco; False = tarjeta con su fondo;
#          "soft" = escena con bordes que se desvanecen (cascada);
#          "sky" = sobre cielo celeste y rembg (una nube blanca sobre papel blanco no se separa).
PROPS: dict[str, tuple[str, tuple[int, int], str, bool, str]] = {
    "huevo": ("dino", SQ, "a single big smooth dinosaur egg standing upright, warm cream color with soft pale "
              "speckles, gentle glow, simple", True, ", cracks"),
    "nido": ("dino", WIDE, "a single big empty round nest made of woven twigs and dry golden straw, seen from "
             "the side slightly above, wide and shallow, nothing inside", True, ", eggs, birds, chicks"),
    "puerta_verde": ("dino", TALL, "a small magic green wooden door with a rounded top and a little round golden "
                     "knob, standing alone, front view", True, ", wall, house, tree"),
    "huella_dorada": ("dino", SQ, "a single glowing golden dinosaur footprint with three rounded toes, shiny "
                      "gold, seen from above, simple", True, ""),
    "huellas": ("dino", WIDE, "a short trail of three small rounded dinosaur footprints pressed in soft brown "
                "mud, seen from above", True, ""),
    "helecho": ("dino", SQ, "a single lush green fern plant with curled fronds", True, ""),
    "burbuja": ("dino", SQ, "a single big round soap bubble, pale blue and see-through with soft rainbow "
                "reflections and a white shine", True, ""),
    "pez": ("dino", WIDE, "a cute round chubby orange fish like a soft plush toy for toddlers, big friendly eye, "
            "small fins, side view", True, ", water"),
    "cascada": ("dino", TALL, "a small gentle waterfall pouring over mossy round rocks into a little round pool",
                "soft", ""),
    "piedra": ("dino", WIDE, "a single smooth round grey stone boulder with a little moss", True, ""),
    "arcoiris": ("dino", WIDE, "a small soft rainbow arc with a fluffy white cloud at each end", True, ""),
    "arbol_canta": ("dino", TALL, "a whimsical round tree with a big lush green crown full of little colorful "
                    "flowers, short trunk", True, ", birds"),
    "arbol_plaza": ("dino", TALL, "a big old friendly tree with a thick wide trunk and a huge round lush green "
                    "crown", True, ", door"),
    "montana": ("dino", TALL, "a single tall rounded mountain with a soft snowy top and big flat stones like "
                "steps going up its side", True, ""),
    "mariposa": ("dino", SQ, "a cute small butterfly with soft blue and yellow wings, seen from above", True, ""),
    "nube": ("dino", WIDE, "a single soft fluffy white cloud with a pale grey shadow", "sky", ""),
    "semilla": ("dino", SQ, "a single big round brown seed with a tiny green sprout", True, ""),
    "luna": ("granja", SQ, "a glowing pale yellow full moon with soft craters", True, ", sky, stars"),
    "granero": ("granja", SQ, "a small cute bright red wooden barn like a toy, red walls, white trim and a white "
                "crossed door, little brown roof, front view, standing alone", True, ", grey, faded, fence, field"),
    "molino": ("granja", TALL, "a small wooden windmill with four white sails", True, ""),
    # Tarjetas de decisión: escenas con su fondo.
    "op_rio": ("dino", CARD, "a wide calm blue river full of round bubbles in a green valley", False, ""),
    "op_bosque": ("dino", CARD, "a cozy green forest path between round trees full of little flowers", False, ""),
    "op_piedras": ("dino", CARD, "big round flat stones like steps going up a green hill to a high nest", False,
                   ""),
    "op_brachi": ("dino", CARD, "a friendly chubby light blue brachiosaurus dinosaur like a plush toy lowering "
                  "its long neck in a meadow", False, ""),
    "op_rex": ("dino", CARD, "a shy friendly chubby green baby t-rex dinosaur like a plush toy smiling among "
               "bushes", False, ""),
    "op_solos": ("dino", CARD, "a small winding path going up a gentle green hill under a blue sky", False, ""),
}


def workflow(size, prompt: str, negative: str, seed: int) -> dict:
    w, h = size
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": paint.CKPT}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["1", 1]}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"text": negative, "clip": ["1", 1]}},
        "4": {"class_type": "EmptyLatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
        "5": {"class_type": "KSampler", "inputs": {
            "model": ["1", 0], "positive": ["2", 0], "negative": ["3", 0], "latent_image": ["4", 0],
            "seed": seed, "steps": 32, "cfg": 6.5, "sampler_name": "dpmpp_2m", "scheduler": "karras",
            "denoise": 1.0}},
        "6": {"class_type": "VAEDecode", "inputs": {"samples": ["5", 0], "vae": ["1", 2]}},
        "7": {"class_type": "SaveImage", "inputs": {"images": ["6", 0], "filename_prefix": "prop"}},
    }


def prompt_for(name: str) -> tuple[str, str]:
    _story, _size, desc, cut, neg = PROPS[name]
    if cut == "sky":
        return f"{desc}, {STYLE}{ON_SKY}", NEG + NEG_ISOLATED + neg
    if cut is True:
        return f"{desc}, {STYLE}{ISOLATED}", NEG + NEG_ISOLATED + neg
    return f"{desc}, {STYLE}", NEG + neg


def fit(img: Image.Image, max_side: int = MAX_SIDE) -> Image.Image:
    """Recorta a lo pintado (si tiene alfa) y achica hasta max_side."""
    if img.mode == "RGBA" and img.getbbox():
        img = img.crop(img.getbbox())
    k = max_side / max(img.size)
    return img.resize((round(img.width * k), round(img.height * k)), Image.LANCZOS) if k < 1 else img


_session = None


def cut_out(img: Image.Image) -> Image.Image:
    """Saca el papel blanco con rembg (isnet-general-use)."""
    global _session
    from rembg import new_session, remove
    if _session is None:
        _session = new_session("isnet-general-use")
    return remove(img, session=_session)


def soft_edges(img: Image.Image, feather: float = 0.35) -> Image.Image:
    """Escena entera con un óvalo que se desvanece hacia los bordes."""
    import numpy as np
    w, h = img.size
    y, x = np.mgrid[0:h, 0:w]
    d = np.sqrt(((x + 0.5) / w * 2 - 1) ** 2 + ((y + 0.5) / h * 2 - 1) ** 2)  # 0 centro, 1 borde medio
    t = np.clip((1.0 - d) / feather, 0, 1)
    a = (t * t * (3 - 2 * t) * 255).astype("uint8")
    out = img.convert("RGB").convert("RGBA")
    out.putalpha(Image.fromarray(a, "L"))
    return out


CUTTERS = {True: cut_out, "sky": cut_out, "soft": soft_edges}


def record_pick(name: str, seed: int, path: Path = PICKS) -> None:
    data = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    data.setdefault("props", {})[f"{PROPS[name][0]}/{name}"] = {"seed": seed}
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False, sort_keys=True) + "\n", encoding="utf-8")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--seeds", default="1,2,3")
    ap.add_argument("--pick", default="", help="nombre=seed,… escribe la elegida en stories/<cuento>/art/")
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    for name in args.names:
        for seed in (int(s) for s in args.seeds.split(",")):
            raw = OUT / f"{name}_{seed}_raw.png"
            if not raw.exists():
                p, n = prompt_for(name)
                paint.run(workflow(PROPS[name][1], p, n, seed)).save(raw)
            img = Image.open(raw).convert("RGB")
            cut = PROPS[name][3]
            done = fit(CUTTERS[cut](img) if cut else img)
            done.save(OUT / f"{name}_{seed}.png")
            print(name, seed, done.size, flush=True)
    for item in (x for x in args.pick.split(",") if x):
        name, seed = item.split("=")
        src = OUT / f"{name}_{seed}.png"
        dst = ROOT / "stories" / PROPS[name][0] / "art" / f"{name}.png"
        Image.open(src).save(dst)
        record_pick(name, int(seed))
        print("elegida", name, seed, "->", dst.relative_to(ROOT))


if __name__ == "__main__":
    main()
