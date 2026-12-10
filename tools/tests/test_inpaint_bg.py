"""inpaint_bg: la máscara suave y el pegado dejan intacto el fondo fuera de la zona."""
from PIL import Image

import inpaint_bg


def test_soft_mask_inside_full_outside_zero():
    m = inpaint_bg.soft_mask((400, 200), (0.5, 0.2, 0.8, 0.9))
    assert m.size == (400, 200)
    assert m.getpixel((260, 110)) == 255  # centro de la zona
    assert m.getpixel((10, 10)) == 0  # fuera
    assert 0 < m.getpixel((203, 110)) < 255  # borde suave


def test_blend_keeps_outside_pixels():
    bg = Image.new("RGB", (400, 200), (10, 20, 30))
    new = Image.new("RGB", (400, 200), (200, 100, 50))
    m = inpaint_bg.soft_mask((400, 200), (0.5, 0.2, 0.8, 0.9))
    out = inpaint_bg.blend(bg, new, m)
    assert out.getpixel((10, 10)) == (10, 20, 30)
    assert out.getpixel((260, 110)) == (200, 100, 50)
