#!/usr/bin/env python3
"""Pinta el arte vectorial con calidad de libro ilustrado, sin cambiar sus formas.

Cada SVG se rasteriza (resvg), se agranda a ~1024 px y se pasa por SDXL en
ComfyUI con ControlNet Union (canny) para que respete el contorno exacto. El
resultado vuelve al tamaño del viewBox y se recorta con la silueta original,
así los pivotes del rig (CharacterDefs.OFFSETS) siguen valiendo y Pipa sale
idéntica en todas las páginas. Se guarda como <nombre>.png al lado del .svg;
el juego prefiere el .png si existe (src/core/Art.gd).

Uso (con ComfyUI corriendo en 127.0.0.1:8188):
  uv run --no-project --with pillow --with numpy python tools/art/paint.py art/cast stories/dino/art
  ... --only pipa_cabeza --denoise 0.5 --seed 7
"""
from __future__ import annotations

import argparse
import io
import json
import random
import re
import subprocess
import sys
import time
import urllib.request
import uuid
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

RESVG = Path(r"D:\AI\bin\resvg.exe")
COMFY = "http://127.0.0.1:8188"
CKPT = "sd_xl_base_1.0.safetensors"
CNET = "controlnet-union-sdxl-promax.safetensors"

STYLE = (
    "children's picture book illustration, soft gouache and watercolor painting, "
    "warm gentle lighting, subtle soft shading and volume, delicate paper texture, "
    "rich harmonious pastel colors, cute rounded friendly shapes, clean hand-painted edges, "
    "professional storybook art, high quality, highly detailed brushwork"
)
NEGATIVE = (
    "photo, 3d render, realistic, harsh shadows, dark, scary, ugly, deformed, extra limbs, "
    "text, watermark, signature, blurry, noisy, jpeg artifacts, neon, oversaturated, "
    "polka dots, floating dots, spots, confetti, bokeh"
)
# Pista por tipo de pieza: qué es (ayuda a que la textura tenga sentido).
HINTS = {
    "plaza": "a cozy village square in a meadow, soft grassy hills, gentle sky, open space in the middle, calm and inviting",
    "arbol": "a big magical storybook tree with a round lush leafy crown and a sturdy trunk",
    "huevo": "a single big smooth glowing egg with a plain empty shell, soft warm glow, nothing inside",
    "bg_granja_noche": "a peaceful farm landscape at night, deep blue night sky with soft stars, gentle moonlight, calm and cozy",
    "pipa": "a small round yellow baby bird character",
    "coneja": "a cute bunny character", "oso": "a cute bear cub character",
    "perro": "a cute puppy character", "gato": "a cute kitten character",
    "bg_cascada": "a green valley with a tall grey rocky cliff in the middle and a big gentle waterfall of light "
                  "blue water pouring down into a small round blue pool, soft rolling hills, calm",
    "bg_": "a calm open landscape background scene, soft atmospheric perspective, simple uncluttered soft ground in the foreground",
}


# Piezas que son criaturas (ya tienen cara en el vector): se respeta más el contorno.
CREATURES = {"rex", "brachi", "mama_ptera", "ptera_bebe", "pez", "mariposa", "tina", "coco", "kiko", "op_rex", "op_brachi"}
NO_FACE = "face, eyes, mouth, beak, nose, character"


def settings_for(name: str) -> tuple[float, float, str]:
    """(denoise, fuerza del contorno, negativo extra) según el tipo de pieza."""
    if name.startswith("bg_") or name == "plaza":
        return 0.85, 0.45, NO_FACE
    if name in CREATURES:
        return 0.55, 0.75, "extra eyes, duplicate face"
    return 0.65, 0.6, NO_FACE


def hint_for(name: str) -> str:
    for k, v in HINTS.items():
        if name.startswith(k):
            return v
    return "a cute storybook object"


_TAG = re.compile(r"<([a-zA-Z][\w:-]*)(\s[^<>]*?)?(/?)>")
_ATTR = re.compile(r'\s([\w:-]+)\s*=\s*("[^"]*"|\'[^\']*\')')


def _dedupe_attrs(xml: str) -> str:
    """Algunos SVG de placeholders repiten un atributo (Godot lo tolera, resvg no):
    se queda el primero."""
    def fix(m: re.Match) -> str:
        seen, attrs = set(), []
        for a in _ATTR.finditer(m.group(2) or ""):
            if a.group(1) not in seen:
                seen.add(a.group(1))
                attrs.append(f" {a.group(1)}={a.group(2)}")
        return f"<{m.group(1)}{''.join(attrs)}{m.group(3)}>"
    return _TAG.sub(fix, xml)


def rasterize(svg: Path) -> Image.Image:
    xml = _dedupe_attrs(svg.read_text(encoding="utf-8")).encode()
    out = subprocess.run([str(RESVG), "-", "-c", "--resources-dir", str(svg.parent)],
                         input=xml, capture_output=True, check=True)
    return Image.open(io.BytesIO(out.stdout)).convert("RGBA")


def _post(path: str, data: bytes, ctype: str) -> dict:
    req = urllib.request.Request(COMFY + path, data=data, headers={"Content-Type": ctype})
    with urllib.request.urlopen(req) as r:
        return json.loads(r.read())


def upload(img: Image.Image, name: str) -> str:
    buf = io.BytesIO()
    img.save(buf, "PNG")
    b = uuid.uuid4().hex
    body = (f"--{b}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{name}\"\r\n"
            f"Content-Type: image/png\r\n\r\n").encode() + buf.getvalue() + \
        f"\r\n--{b}\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n--{b}--\r\n".encode()
    return _post("/upload/image", body, f"multipart/form-data; boundary={b}")["name"]


def workflow(image: str, prompt: str, seed: int, denoise: float, strength: float, negative: str = NEGATIVE) -> dict:
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["1", 1]}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"text": negative, "clip": ["1", 1]}},
        "4": {"class_type": "LoadImage", "inputs": {"image": image}},
        "5": {"class_type": "Canny", "inputs": {"image": ["4", 0], "low_threshold": 0.2, "high_threshold": 0.6}},
        "6": {"class_type": "ControlNetLoader", "inputs": {"control_net_name": CNET}},
        "7": {"class_type": "SetUnionControlNetType", "inputs": {"control_net": ["6", 0], "type": "canny/lineart/anime_lineart/mlsd"}},
        "8": {"class_type": "ControlNetApplyAdvanced", "inputs": {
            "positive": ["2", 0], "negative": ["3", 0], "control_net": ["7", 0], "image": ["5", 0],
            "strength": strength, "start_percent": 0.0, "end_percent": 0.85, "vae": ["1", 2]}},
        "9": {"class_type": "VAEEncode", "inputs": {"pixels": ["4", 0], "vae": ["1", 2]}},
        "10": {"class_type": "KSampler", "inputs": {
            "model": ["1", 0], "positive": ["8", 0], "negative": ["8", 1], "latent_image": ["9", 0],
            "seed": seed, "steps": 30, "cfg": 6.0, "sampler_name": "dpmpp_2m", "scheduler": "karras",
            "denoise": denoise}},
        "11": {"class_type": "VAEDecode", "inputs": {"samples": ["10", 0], "vae": ["1", 2]}},
        "12": {"class_type": "SaveImage", "inputs": {"images": ["11", 0], "filename_prefix": "pipa_paint"}},
    }


def run(wf: dict) -> Image.Image:
    pid = _post("/prompt", json.dumps({"prompt": wf}).encode(), "application/json")["prompt_id"]
    while True:
        with urllib.request.urlopen(f"{COMFY}/history/{pid}") as r:
            h = json.loads(r.read())
        if pid in h:
            if h[pid].get("status", {}).get("status_str") == "error":
                raise RuntimeError(json.dumps(h[pid]["status"])[:800])
            img = next(iter(h[pid]["outputs"].values()))["images"][0]
            q = f"filename={img['filename']}&subfolder={img['subfolder']}&type={img['type']}"
            with urllib.request.urlopen(f"{COMFY}/view?{q}") as r:
                return Image.open(io.BytesIO(r.read())).convert("RGB")
        time.sleep(0.5)


def to_canvas(src: Image.Image, target: int = 1024) -> tuple[Image.Image, tuple[int, int, int, int]]:
    """Agranda la pieza para que su lado mayor mida ~target (múltiplo de 64) sobre
    un fondo neutro claro; devuelve el lienzo y la caja donde quedó."""
    w, h = src.size
    k = target / max(w, h)
    nw, nh = max(64, round(w * k / 8) * 8), max(64, round(h * k / 8) * 8)
    cw, ch = -(-nw // 64) * 64, -(-nh // 64) * 64
    canvas = Image.new("RGB", (cw, ch), (246, 240, 228))
    big = src.resize((nw, nh), Image.LANCZOS)
    ox, oy = (cw - nw) // 2, (ch - nh) // 2
    canvas.paste(big, (ox, oy), big)
    return canvas, (ox, oy, ox + nw, oy + nh)


EDGE = 0.03


def trim_paper_edge(img: Image.Image, edge: float = EDGE) -> Image.Image:
    """SDXL suele dejar un borde de "papel" blanco en los fondos acuarelados:
    se recorta un margen y se vuelve al tamaño original."""
    w, h = img.size
    dx, dy = round(w * edge), round(h * edge)
    return img.crop((dx, dy, w - dx, h - dy)).resize((w, h), Image.LANCZOS)


def paint(svg: Path, seed: int, denoise: float, strength: float, negative: str = NEGATIVE) -> Path:
    src = rasterize(svg)
    is_bg = svg.stem.startswith("bg_") or svg.stem == "plaza"
    canvas, box = to_canvas(src, 1344 if is_bg else 1024)
    name = upload(canvas, f"{svg.stem}.png")
    prompt = f"{hint_for(svg.stem)}, {STYLE}"
    out = run(workflow(name, prompt, seed, denoise, strength, negative)).crop(box).resize(src.size, Image.LANCZOS)
    if is_bg:
        result = trim_paper_edge(out).convert("RGBA")
    else:
        # Misma silueta que el vector (borde apenas suavizado para que no quede dentado).
        alpha = src.getchannel("A").filter(ImageFilter.GaussianBlur(0.6))
        result = out.convert("RGBA")
        result.putalpha(alpha)
    dst = svg.with_suffix(".png")
    result.save(dst, optimize=True)
    return dst


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dirs", nargs="+", type=Path)
    ap.add_argument("--only", nargs="*", default=None, help="nombres (sin .svg) a pintar")
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--denoise", type=float, default=None, help="0.35 sutil … 0.7 libre")
    ap.add_argument("--strength", type=float, default=None, help="cuánto respeta el contorno (0.4 libre … 0.8 fiel)")
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args(argv)
    svgs = [p for d in a.dirs for p in sorted(d.glob("*.svg"))]
    if a.only:
        svgs = [p for p in svgs if p.stem in a.only]
    n = 0
    for svg in svgs:
        if svg.with_suffix(".png").exists() and not a.force:
            continue
        seed = a.seed if a.seed is not None else random.Random(svg.stem).randrange(1 << 31)
        d0, s0, extra = settings_for(svg.stem)
        denoise = a.denoise if a.denoise is not None else d0
        strength = a.strength if a.strength is not None else s0
        t = time.time()
        dst = paint(svg, seed, denoise, strength, f"{NEGATIVE}, {extra}")
        n += 1
        print(f"  ✓ {dst} ({time.time() - t:.0f}s)", flush=True)
    print(f"{n} pieza(s) pintadas")
    return 0


if __name__ == "__main__":
    sys.exit(main())
