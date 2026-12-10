#!/usr/bin/env python3
"""Pinta algo nuevo adentro de un fondo ya pintado, solo en una zona.

SDXL (ComfyUI) repinta la zona con una máscara de bordes suaves; después se
pega sobre el fondo original con esa misma máscara, así fuera de la zona el
fondo queda idéntico. Las candidatas van a build/inpaint/<fondo>_<seed>.png;
--pick copia la elegida sobre stories/<cuento>/art/<fondo>.png.

    uv run --no-project --with pillow --with numpy python tools/art/inpaint_bg.py \
        stories/dino/art/bg_cascada.png --box 0.52,0.18,0.8,0.8 --prompt "..." --seeds 1,2,3
    ... --pick 2
"""
from __future__ import annotations

import argparse
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).parent))
import paint  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "build" / "inpaint"
WORK = (1344, 768)  # SDXL cerca de 16:9


def soft_mask(size: tuple[int, int], box: tuple[float, float, float, float], feather: float = 0.08) -> Image.Image:
    """Máscara L: 255 adentro de `box` (fracciones x0,y0,x1,y1), 0 afuera, con borde difuminado."""
    w, h = size
    x0, y0, x1, y1 = box
    m = Image.new("L", size, 0)
    f = feather * min(w, h)
    inner = (round(x0 * w + f), round(y0 * h + f), round(x1 * w - f), round(y1 * h - f))
    m.paste(255, inner)
    return m.filter(ImageFilter.GaussianBlur(f / 2))


def blend(bg: Image.Image, new: Image.Image, mask: Image.Image) -> Image.Image:
    return Image.composite(new.convert("RGB"), bg.convert("RGB"), mask)


def workflow(image: str, mask: str, prompt: str, seed: int, denoise: float) -> dict:
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": paint.CKPT}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["1", 1]}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"text": paint.NEGATIVE + ", text, letters, people, animals",
                                                         "clip": ["1", 1]}},
        "4": {"class_type": "LoadImage", "inputs": {"image": image}},
        "5": {"class_type": "LoadImageMask", "inputs": {"image": mask, "channel": "red"}},
        "6": {"class_type": "VAEEncode", "inputs": {"pixels": ["4", 0], "vae": ["1", 2]}},
        "7": {"class_type": "SetLatentNoiseMask", "inputs": {"samples": ["6", 0], "mask": ["5", 0]}},
        "8": {"class_type": "KSampler", "inputs": {
            "model": ["1", 0], "positive": ["2", 0], "negative": ["3", 0], "latent_image": ["7", 0],
            "seed": seed, "steps": 32, "cfg": 6.5, "sampler_name": "dpmpp_2m", "scheduler": "karras",
            "denoise": denoise}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["1", 2]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": "inpaint"}},
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("bg")
    ap.add_argument("--box", default="0.5,0.2,0.8,0.8")
    ap.add_argument("--prompt", default="")
    ap.add_argument("--seeds", default="1,2,3")
    ap.add_argument("--denoise", type=float, default=0.95)
    ap.add_argument("--pick", default="")
    args = ap.parse_args()
    bg_path = Path(args.bg)
    OUT.mkdir(parents=True, exist_ok=True)
    if args.pick:
        src = OUT / f"{bg_path.stem}_{args.pick}.png"
        shutil.copyfile(src, bg_path)
        print("elegida", src.name, "->", bg_path)
        return
    bg = Image.open(bg_path).convert("RGB")
    box = tuple(float(v) for v in args.box.split(","))
    mask = soft_mask(bg.size, box)
    img_name = paint.upload(bg.resize(WORK, Image.LANCZOS), f"inp_{bg_path.stem}.png")
    mask_name = paint.upload(mask.resize(WORK, Image.LANCZOS).convert("RGB"), f"inp_{bg_path.stem}_mask.png")
    for seed in (int(s) for s in args.seeds.split(",")):
        out = paint.run(workflow(img_name, mask_name, args.prompt, seed, args.denoise)).resize(bg.size, Image.LANCZOS)
        done = blend(bg, out, mask)
        done.save(OUT / f"{bg_path.stem}_{seed}.png")
        print(bg_path.stem, seed, flush=True)


if __name__ == "__main__":
    main()
