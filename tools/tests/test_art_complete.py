"""Guardián de "nada provisorio": todo objeto y tarjeta que muestran los cuentos
está pintado con tools/art/paint_props.py (queda anotado en picks.json) y su
PNG existe y no es gigante. Los dibujos provisorios (con cartel de nombre)
no pasan."""
import json
from pathlib import Path

import pytest
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PICKS = ROOT / "tools" / "art" / "picks.json"
STORIES = ("dino", "granja")
MAX_SIDE = 1024


def story_art(story: str) -> set[str]:
    d = json.loads((ROOT / "stories" / story / "story.json").read_text(encoding="utf-8"))
    out = set()
    for page in d["pages"].values():
        for t in page.get("tappables", []):
            if not t["art"].startswith("cast:") and t["art"] != "hotspot":
                out.add(t["art"])
        for ch in page.get("characters", []):
            if "/" in ch["id"]:
                out.add(ch["id"])
        for opt in page.get("decision", {}).get("options", []):
            out.add(opt["image"])
    return {Path(a).stem for a in out}


ART = [(s, stem) for s in STORIES for stem in sorted(story_art(s))]


def picks() -> dict:
    return json.loads(PICKS.read_text(encoding="utf-8")) if PICKS.exists() else {}


@pytest.mark.parametrize("story,stem", ART)
def test_every_story_art_is_painted(story, stem):
    assert f"{story}/{stem}" in picks().get("props", {}), f"{story}/{stem} sigue provisorio"
    assert (ROOT / "stories" / story / "art" / f"{stem}.png").exists()


@pytest.mark.parametrize("story,stem", ART)
def test_pngs_within_size(story, stem):
    png = ROOT / "stories" / story / "art" / f"{stem}.png"
    if png.exists():
        assert max(Image.open(png).size) <= MAX_SIDE
