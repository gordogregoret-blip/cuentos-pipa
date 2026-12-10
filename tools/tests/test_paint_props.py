"""paint_props: tamaño final y registro de la elegida (sin ComfyUI)."""
import json

from PIL import Image

import paint_props


def test_fit_crops_to_painted_and_caps_side():
    img = Image.new("RGBA", (3000, 1000), (0, 0, 0, 0))
    img.paste((200, 100, 50, 255), (500, 100, 2500, 900))
    out = paint_props.fit(img)
    assert max(out.size) == paint_props.MAX_SIDE
    assert out.getpixel((0, 0))[3] == 255  # recortado a lo pintado


def test_record_pick_keys_by_story(tmp_path):
    p = tmp_path / "picks.json"
    p.write_text(json.dumps({"cast": {"rex": {"seed": 3}}}), encoding="utf-8")
    paint_props.record_pick("luna", 2, p)
    data = json.loads(p.read_text(encoding="utf-8"))
    assert data["props"]["granja/luna"] == {"seed": 2}
    assert data["cast"]["rex"] == {"seed": 3}


def test_every_prop_has_a_story():
    for name, (story, size, desc, cut, neg) in paint_props.PROPS.items():
        assert story in ("dino", "granja"), name
        assert size[0] % 64 == 0 and size[1] % 64 == 0, name


def test_soft_edges_fades_border_keeps_center():
    img = Image.new("RGB", (400, 600), (90, 140, 200))
    out = paint_props.soft_edges(img)
    assert out.mode == "RGBA"
    assert out.getpixel((200, 300))[3] == 255  # centro entero
    assert out.getpixel((0, 0))[3] == 0  # esquina transparente
    assert out.getpixel((200, 2))[3] < 40  # borde se desvanece, sin corte duro
    assert 0 < out.getpixel((200, 40))[3] < 255  # degradé


def test_cut_modes_are_known():
    for name, (_s, _z, _d, cut, _n) in paint_props.PROPS.items():
        assert cut in (True, False, "soft", "sky"), name
    assert paint_props.PROPS["cascada"][3] == "soft"
    assert paint_props.PROPS["nube"][3] == "sky"
    p, _n = paint_props.prompt_for("nube")
    assert "light blue background" in p and "white paper" not in p
