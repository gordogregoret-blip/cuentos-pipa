#!/usr/bin/env python3
"""Fuente de "El gallo que despertaba al sol" (stories/granja/story.json).
Cuento de prueba (preview): solo P1 y P2, para probar que la plaza carga 2 cuentos.
Uso: python3 tools/content/granja.py
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from stage import stage  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "stories" / "granja" / "story.json"


def T(simple, cuento, aventura):
    return {"simple": simple, "cuento": cuento, "aventura": aventura}


def tap(id, art, x, y, size, anim, sfx, word):
    return {"id": id, "art": art, "x": x, "y": y, "size": size, "anim": anim, "sfx": f"sfx/{sfx}.ogg", "word": word}


STORY = {
    "schema": 1,
    "id": "granja",
    "title": "El gallo que despertaba al sol",
    "cast": ["pipa", "coco", "tati"],
    "message": "Cada uno ayuda a su manera, y juntos se logra.",
    "start": "p1",
    "preview": True,
    "door_color": "#FFD86B",
    "pages": {
        "p1": {
            "background": "art/bg_granja_noche.svg",
            "text": T(
                "Pipa, Coco y Tati abren la puerta amarilla. ¡Una granja! Es de noche. Pipa se "
                "sorprende.",
                "¡Ñiiic! Se abre la puerta amarilla. Del otro lado hay una granja. Es de noche y "
                "todos duermen. Coco susurra: “Shhh… ¡no hay que despertar a nadie!”. ¿Qué pasará "
                "aquí?",
                "¡Ñiiic! Pipa, Coco y Tati abren la puerta amarilla. Del otro lado hay una granja "
                "con un granero rojo y un molino. Todavía es de noche. Las vacas, las ovejas y "
                "las gallinas roncan bajito. Coco, que siempre habla mucho, susurra: “Shhh… "
                "¡hablemos despacito!”."),
            "pendant": [{"color": "violeta", "at": 0.3}],
            "characters": [{"id": "pipa", "x": 0.24, "y": 0.66, "scale": 0.42},
                           {"id": "coco", "x": 0.38, "y": 0.66, "scale": 0.42}],
            "tappables": [
                tap("tati", "cast:tati", 0.1, 0.6, 240, "hop", "miau", "Miau. Tati"),
                tap("luna", "art/luna.svg", 0.85, 0.24, 150, "float", "campanita", "La luna"),
                tap("granero", "art/granero.svg", 0.72, 0.5, 300, "wiggle", "puerta", "El granero"),
            ],
            "next": "p2",
        },
        "p2": {
            "background": "art/bg_granja_noche.svg",
            "text": T(
                "El gallo Kiko abre el pico. Pero no le sale la voz. ¡Y el sol no sale! Pipa se "
                "pone triste.",
                "En el techo está el gallo Kiko. Abre el pico… y nada. ¡No le sale la voz! Si "
                "Kiko no canta, nadie se despierta. Tati pregunta: “¿Qué te pasa, Kiko?”. Kiko "
                "baja la cresta.",
                "Arriba del granero está el gallo Kiko. Todas las mañanas canta, y los animales "
                "se despiertan para saludar al sol. Pero hoy Kiko abre el pico, toma aire… y "
                "nada. ¡No le sale la voz! Tati inclina la cabeza: “¿Qué te pasa, Kiko?”. Kiko "
                "baja la cresta, triste."),
            "pendant": [{"color": "azul", "at": 0.45}],
            "characters": [{"id": "pipa", "x": 0.24, "y": 0.66, "scale": 0.42, "state": "triste"},
                           {"id": "coco", "x": 0.38, "y": 0.66, "scale": 0.42}],
            "tappables": [
                # Kiko va parado en el techo del granero (el granero se dibuja antes).
                tap("granero", "art/granero.svg", 0.68, 0.5, 300, "wiggle", "puerta", "El granero"),
                tap("kiko", "cast:kiko", 0.68, 0.263, 240, "wiggle", "pio", "El gallo Kiko"),
                tap("tati", "cast:tati", 0.1, 0.6, 240, "hop", "miau", "Tati pregunta"),
                tap("molino", "art/molino.svg", 0.86, 0.48, 260, "spin", "viento", "El molino"),
            ],
            "next": None,
        },
    },
}

# Piso pintado del fondo y armado de cada página (ver tools/content/stage.py).
STORY["ground"] = {"art/bg_granja_noche.svg": [0.72, 0.98]}
stage(STORY["pages"]["p1"], feet=0.91, sky=("luna",))
stage(STORY["pages"]["p2"], feet=0.91, floating=("kiko",))  # Kiko está en el techo del granero

if __name__ == "__main__":
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(STORY, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"escrito {OUT}")
