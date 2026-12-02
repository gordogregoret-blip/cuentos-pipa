"""paint_cast: geometría de piezas desde rigs.json (sin ComfyUI)."""
import math

from PIL import Image

import paint_cast


def test_affine_roundtrip():
    co = paint_cast.fwd((10, -20), 0.3, True, (-50, -60))
    a, b, c, d, e, f = co
    ia, ib, ic, id_, ie, if_ = paint_cast.inv(*co)
    # inv ∘ fwd = identidad
    assert math.isclose(ia * a + ib * d, 1, abs_tol=1e-9)
    assert math.isclose(ia * b + ib * e, 0, abs_tol=1e-9)
    assert math.isclose(id_ * a + ie * d, 0, abs_tol=1e-9)
    assert math.isclose(id_ * b + ie * e, 1, abs_tol=1e-9)
    assert math.isclose(ia * c + ib * f + ic, 0, abs_tol=1e-9)
    assert math.isclose(id_ * c + ie * f + if_, 0, abs_tol=1e-9)


def _rig(parts, offsets):
    return {"bicho": {"parts": parts, "offsets": offsets}}


def test_build_uses_rig_json():
    rigs = _rig([{"name": "cuerpo", "tex": "b.svg", "pos": [0, 0], "rot": 0, "mirror": False,
                  "parent": "", "kind": ""}], {"b.svg": [0, 0]})
    (w, h), layers = paint_cast.build("bicho", rigs, load=lambda _t: Image.new("RGBA", (10, 10), "red"))
    assert (w, h) == (10 + 2 * paint_cast.PAD, 10 + 2 * paint_cast.PAD)
    assert len(layers) == 1


def test_head_children_compose_parent():
    rigs = _rig([
        {"name": "cabeza", "tex": "", "pos": [0, -300], "rot": 0.5, "mirror": False, "parent": "", "kind": ""},
        {"name": "ojo", "tex": "o.svg", "pos": [10, 0], "rot": 0.1, "mirror": False, "parent": "cabeza", "kind": "face"},
    ], {"o.svg": [0, 0]})
    flat = paint_cast.flatten(rigs["bicho"])
    assert [p["name"] for p in flat] == ["ojo"]
    x, y = flat[0]["pos"]
    assert math.isclose(x, 10 * math.cos(0.5), abs_tol=1e-9)
    assert math.isclose(y, -300 + 10 * math.sin(0.5), abs_tol=1e-9)
    assert math.isclose(flat[0]["rot"], 0.6, abs_tol=1e-9)
    assert flat[0]["kind"] == "face"


def test_cut_fills_unpainted_with_vector_color(tmp_path, monkeypatch):
    """Si la IA dejó papel donde el dibujo tenía color, la pieza sale del color
    del dibujo (corregido por el tono de la pintura), no blanca."""
    import numpy as np
    monkeypatch.setattr(paint_cast, "OUT", tmp_path)
    red = Image.new("RGBA", (40, 40), (200, 40, 40, 255))
    rigs = _rig([
        {"name": "brazo", "tex": "r.svg", "pos": [0, 0], "rot": 0, "mirror": False, "parent": "", "kind": ""},
    ], {"r.svg": [0, 0]})
    size, layers = paint_cast.build("bicho", rigs, load=lambda _t: red)
    # Pintura: papel blanco salvo una franja pintada (rojo más oscuro) arriba.
    painted = Image.new("RGBA", size, (250, 248, 245, 255))
    pad = paint_cast.PAD
    painted.paste((170, 30, 30, 255), (pad, pad, pad + 40, pad + 10))
    pieces = paint_cast.cut(painted, layers, size, 41)
    arr = np.asarray(pieces["r"].convert("RGB")).astype(int)
    bottom = arr[25:38, 5:35].reshape(-1, 3).mean(axis=0)
    assert bottom[0] > 120 and bottom[1] < 90, f"quedó papel: {bottom}"
    # Y toma el tono de lo pintado (más oscuro que el dibujo).
    assert bottom[0] < 200
