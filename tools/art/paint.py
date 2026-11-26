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
    "text, watermark, signature, blurry, noisy, jpeg artifacts, neon, oversaturated"
)
# Pista por tipo de pieza: qué es (ayuda a que la textura tenga sentido).
HINTS = {
    "pipa": "a small round yellow baby bird character",
    "coneja": "a cute bunny character", "oso": "a cute bear cub character",
    "perro": "a cute puppy character", "gato": "a cute kitten character",
    "bg_": "a calm open landscape background scene, soft atmospheric perspective, plenty of open sky",
}


def hint_for(name: str) -> str:
    for k, v in HINTS.items():
        if name.startswith(k):
            return v
    return "a cute storybook object"


def rasterize(svg: Path) -> Image.Image:
    out = subprocess.run([str(RESVG), str(svg), "-c", "--background", "none"], capture_output=True, check=True)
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


def workflow(image: str, prompt: str, seed: int, denoise: float, strength: float) -> dict:
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["1", 1]}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"text": NEGATIVE, "clip": ["1", 1]}},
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


def paint(svg: Path, seed: int, denoise: float, strength: float) -> Path:
    src = rasterize(svg)
    is_bg = svg.stem.startswith("bg_")
    canvas, box = to_canvas(src, 1344 if is_bg else 1024)
    name = upload(canvas, f"{svg.stem}.png")
    prompt = f"{hint_for(svg.stem)}, {STYLE}"
    out = run(workflow(name, prompt, seed, denoise, strength)).crop(box).resize(src.size, Image.LANCZOS)
    if is_bg:
        result = out.convert("RGBA")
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
    ap.add_argument("--strength", type=float, default=0.75, help="cuánto respeta el contorno")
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
        denoise = a.denoise if a.denoise is not None else (0.62 if svg.stem.startswith("bg_") else 0.5)
        t = time.time()
        dst = paint(svg, seed, denoise, a.strength)
        n += 1
        print(f"  ✓ {dst} ({time.time() - t:.0f}s)", flush=True)
    print(f"{n} pieza(s) pintadas")
    return 0


if __name__ == "__main__":
    sys.exit(main())
