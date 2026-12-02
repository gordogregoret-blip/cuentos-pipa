"""Armado de cada página sobre el piso pintado de su fondo.

Las páginas se escribieron con el piso en y = 0.66 (`base`) y personajes chicos.
`stage()` "acerca la cámara": baja el escenario hasta que el piso quede en `feet`
y agranda todo por `zoom`, sin cambiar las alturas relativas (montados en Tina,
escalones, lomo de Brachi, el nido). Se transforman los personajes (su `y` son
los pies), los tocables del escenario (su `y` es el centro: se pasa por los pies),
y las `y` de los cues de esos actores. Los tocables de `sky` (cielo, huellas)
quedan donde están. El texto va arriba, que es donde no hay nadie.
"""
PAGE_H = 1080
ZOOM = 1.19
FEET = 0.94


def _map(y: float, base: float, feet: float, zoom: float) -> float:
    return round(feet + (y - base) * zoom, 3)


def stage(page: dict, base: float = 0.66, feet: float = FEET, zoom: float = ZOOM,
          sky: tuple = (), floating: tuple = ()) -> dict:
    # Copias: hay listas compartidas entre páginas (EQUIPO, nido_taps).
    page["characters"] = [dict(c) for c in page.get("characters", [])]
    page["tappables"] = [dict(t) for t in page["tappables"]]
    page["cues"] = [{**cu, "do": [dict(a) for a in cu["do"]]} for cu in page.get("cues", [])]
    sizes: dict[str, tuple[float, float] | None] = {}
    for c in page.get("characters", []):
        c["y"] = _map(c["y"], base, feet, zoom)
        c["scale"] = round(c.get("scale", 0.42) * zoom, 3)
        sizes[c["id"]] = None
        if c["id"] in floating:
            c["floating"] = True
    for t in page["tappables"]:
        if t["id"] in sky:
            continue
        old, new = t["size"], round(t["size"] * zoom)
        t["y"] = round(_map(t["y"] + old / 2 / PAGE_H, base, feet, zoom) - new / 2 / PAGE_H, 3)
        t["size"] = new
        sizes[t["id"]] = (old, new)
        if t["id"] in floating:
            t["floating"] = True
    for cu in page.get("cues", []):
        for a in cu["do"]:
            if "y" not in a or a["actor"] not in sizes:
                continue
            sz = sizes[a["actor"]]
            if sz is None:
                a["y"] = _map(a["y"], base, feet, zoom)
            else:
                a["y"] = round(_map(a["y"] + sz[0] / 2 / PAGE_H, base, feet, zoom) - sz[1] / 2 / PAGE_H, 3)
    page["text_position"] = "top"
    return page
