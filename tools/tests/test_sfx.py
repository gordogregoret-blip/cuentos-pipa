"""Efectos y música de la app, más la normalización de audio.

Los .ogg finales vienen de packs CC0 (ver docs/credits.md), no de make_sfx.py: acá se verifica
que existan, sean ogg Vorbis mono y tengan una duración razonable. Las recetas sintetizadas se
siguen probando como herramienta.
"""
import json
import subprocess
from pathlib import Path

import numpy as np
import pytest

import audio_norm
import make_sfx
import validate

ROOT = Path(__file__).resolve().parents[2]


def _probe(path: Path) -> dict:
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_name,channels:format=duration",
                        "-of", "json", str(path)], capture_output=True, text=True, check=True)
    data = json.loads(r.stdout)
    st = data["streams"][0]
    return {"codec": st["codec_name"], "channels": st["channels"], "duration": float(data["format"]["duration"])}


def _story_sfx() -> list[Path]:
    out = set()
    for story in ROOT.glob("stories/*/story.json"):
        data = json.loads(story.read_text(encoding="utf-8"))
        out |= {story.parent / f for f in validate.art_files(data) if f.startswith("sfx/")}
    return sorted(out)


@pytest.mark.parametrize("path", _story_sfx(), ids=lambda p: f"{p.parent.parent.name}/{p.name}")
def test_story_sfx_are_short_mono_vorbis(path):
    assert path.exists(), path
    info = _probe(path)
    assert info["codec"] == "vorbis"
    assert info["channels"] == 1
    assert 0.08 < info["duration"] <= 2.5


def test_plaza_music_is_a_long_vorbis_loop():
    info = _probe(ROOT / "audio" / "music" / "plaza.ogg")
    assert info["codec"] == "vorbis"
    assert 15 <= info["duration"] <= 300


@pytest.mark.parametrize("name", sorted(make_sfx.RECIPES))
def test_recipes_are_soft_and_short(name):
    x = make_sfx.RECIPES[name]()
    assert x.dtype == np.float32
    assert 0.08 < len(x) / make_sfx.SR <= 1.6
    attack = int(0.008 * make_sfx.SR)
    assert np.max(np.abs(x[:attack])) < 0.5, "sin ataques bruscos"
    assert np.max(np.abs(x[-attack:])) < 0.05, "termina en silencio"


def test_normalize_hits_minus_16_lufs(tmp_path):
    wav = tmp_path / "a.wav"
    make_sfx.write_wav(wav, make_sfx.RECIPES["campanita"]())
    out = tmp_path / "a.ogg"
    audio_norm.normalize(wav, out, "96k")
    lufs = audio_norm.measure_lufs(out)
    assert lufs == pytest.approx(-16.0, abs=1.0)
    probe = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_name", "-of", "csv=p=0", str(out)],
                           capture_output=True, text=True).stdout.strip()
    assert probe == "vorbis"
