#!/usr/bin/env python3
"""Fuente de "El huevo que brillaba" (stories/dino/story.json).

El texto vive acá para poder leerlo y revisarlo cómodo; este script escribe el story.json.
Reglas de escritura: lenguaje literal, sin ironías ni metáforas; con ritmo, onomatopeyas y
diálogo. El color del colgante no va en el texto: lo nombra el código (Pendant.phrase).

Uso: python3 tools/content/dino.py
"""
import json
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "stories" / "dino" / "story.json"


def T(simple, cuento, aventura):
    return {"simple": simple, "cuento": cuento, "aventura": aventura}


def tap(id, art, x, y, size, anim, sfx, word, flag=None, hidden=False):
    d = {"id": id, "art": art, "x": x, "y": y, "size": size, "anim": anim, "sfx": f"sfx/{sfx}.ogg", "word": word}
    if flag:
        d["flag"] = flag
    if hidden:
        d["hidden"] = True
    return d


def do(actor, action, **params):
    """Una acción del guion de la página (ver `cues` en docs/story-schema.md)."""
    return {"actor": actor, "action": action, **params}


def cue(on, at, *acts):
    """Cue: cuando el relato dice `on` (o, si no la dice, al llegar a `at`) pasan `acts`.
    Con `on=None` el cue va solo por `at` (por ejemplo, la entrada al empezar la página)."""
    d = {"on": on} if on else {}
    return {**d, "at": at, "do": list(acts)}


def ch(id, x, y, scale=0.42, state=None, flip=False):
    d = {"id": id, "x": x, "y": y, "scale": scale}
    if state:
        d["state"] = state
    if flip:
        d["flip"] = True
    return d


def huella(flag, x, y):
    return tap("huella_dorada", "art/huella_dorada.svg", x, y, 120, "grow", "campanita", "¡Una huella dorada!", flag)


def fido_y(size, feet=0.66):
    """Centro (y) de un tocable con forma de personaje para que pise el suelo en `feet`
    (el rig se para en el borde de abajo del tocable; la página mide 1080 de alto)."""
    return round(feet - size / 2 / 1080, 3)


TINA = "art/tina.svg"  # Tina como personaje sin toque (a4 la trae y se va)

EQUIPO = [ch("pipa", 0.24, 0.66), ch("fido", 0.37, 0.66, 0.36), ch("bubu", 0.11, 0.66, 0.4)]

pages = {}

pages["p1"] = {
    "background": "art/bg_plaza.svg",
    "text": T(
        "¡Clic! La puerta verde se abre. Sale rodando un huevo grande. ¡Y brilla! Pipa se "
        "sorprende mucho.",
        "Pipa, Fido y Bubu juegan en la plaza. ¡Clic! La puerta verde se abre sola. Algo sale "
        "rodando, pum, pum, pum, y frena a los pies de Pipa. ¡Es un huevo enorme! Y de pronto… "
        "¡brilla!",
        "Es una mañana tranquila en la plaza. Pipa, Fido y Bubu juegan junto al Árbol de las "
        "Puertas. ¡Clic! La puerta verde se abre sola, muy despacio. Algo redondo sale rodando, "
        "pum, pum, pum, y frena a los pies de Pipa. ¿Una pelota? No… ¡es un huevo! Y de pronto… "
        "¡brilla!"),
    "pendant": [{"color": "violeta", "at": 0.92}],
    # Pipa arranca tranquila (la sorpresa llega con el "¡Clic!") y más al centro, para
    # que Bubu pueda acercarse sin taparla.
    "characters": [ch("pipa", 0.34, 0.66, 0.45), ch("bubu", 0.1, 0.66, 0.42)],
    "tappables": [
        # La puerta va antes que el huevo: el huevo sale por delante de ella.
        tap("puerta", "art/puerta_verde.svg", 0.72, 0.4, 260, "wiggle", "puerta", "La puerta verde"),
        tap("huevo", "art/huevo.svg", 0.72, 0.5, 200, "grow", "brillo", "¡Brilla! El huevo", hidden=True),
        tap("fido", "cast:fido", 0.86, 0.6, 260, "hop", "guau", "¡Guau! Fido"),
        huella("huella_1", 0.6, 0.22),
    ],
    # Puesta: cada acción cae sobre la palabra que la nombra. Las anclas que el
    # nivel simple no dice ("juegan", "pum", "pies") caen por `at` en su lugar del
    # relato simple (duración 7.85 s: "rodando" 3.38, "un" 3.82, "huevo" 4.0).
    "cues": [
        # Simple arranca con "¡Clic!": saltan a la vez que miran la puerta.
        cue("juegan", 0.0, do("bubu", "jump"), do("fido", "jump", delay=0.2)),
        cue("clic", 0.0,
            do("pipa", "look_at", target="puerta"), do("bubu", "look_at", target="puerta"),
            do("fido", "look_at", target="puerta"), do("pipa", "face", state="sorpresa")),
        cue("abre", 0.26, do("puerta", "open")),
        cue("rodando", 0.43, do("huevo", "appear")),
        # Cuento: llega justo con "frena" (1.8 s después del primer "pum").
        # Simple: sale tras "rodando" y frena con "¡Y brilla!".
        cue("pum", 0.44, do("huevo", "roll_to", x=0.46, y=0.62, time=1.8)),
        cue("pies", 0.49, do("pipa", "jump"), do("pipa", "look_at", target="huevo")),
        # "huevo" está en los tres niveles ("un huevo enorme", "un huevo grande",
        # "¡es un huevo!"). Pipa, contenta con el huevo; así la sorpresa de
        # "¡brilla!" se vuelve a notar.
        cue("huevo", 0.51,
            do("pipa", "face", state="contento"),
            do("bubu", "look_at", target="huevo"), do("fido", "look_at", target="huevo"),
            do("bubu", "walk_to", x=0.23), do("fido", "walk_to", x=0.58)),
        cue("brilla", 0.67,
            do("huevo", "glow"), do("huevo", "grow", scale=1.15),
            do("pipa", "face", state="sorpresa"), do("bubu", "jump")),
    ],
    "next": "p2",
}

pages["p2"] = {
    "background": "art/bg_valle.svg",
    "text": T(
        "¡Snif, snif! Fido encuentra huellas de dinosaurio. Pipa quiere llevar el huevo con su "
        "mamá. Pipa está muy contenta.",
        "Del otro lado hay plantas gigantes. ¡Snif, snif! Fido ladra: “¡Huellas de dinosaurio!”. "
        "Pipa abraza el huevo: “Vamos a buscar a tu mamá”. Pero hay dos caminos. ¿Por dónde irán?",
        "Del otro lado de la puerta hay helechos más altos que una casa. ¡Snif, snif! Fido pega "
        "la nariz al suelo: “¡Huellas! ¡Y tienen tres dedos!”. Son de dinosaurio. Pipa abraza el "
        "huevo tibio: “Vamos a buscar a tu mamá”. Pero el camino se divide en dos. ¿Río o bosque?"),
    "pendant": [{"color": "amarillo", "at": 0.72}],
    # Recién cruzan la puerta: entran todos desde la izquierda y el huevo rueda
    # detrás. Fido es el tocable "nariz" (no va también como personaje).
    "characters": [ch("pipa", -0.08, 0.66, 0.42), ch("bubu", -0.2, 0.66, 0.4)],
    "tappables": [
        tap("huellas", "art/huellas.svg", 0.68, 0.64, 220, "grow", "paso", "Huellas de dinosaurio"),
        tap("helecho", "art/helecho.svg", 0.8, 0.38, 240, "wiggle", "hojas", "Un helecho gigante"),
        tap("huevo", "art/huevo.svg", -0.1, 0.6, 150, "grow", "brillo", "El huevo brilla"),
        tap("nariz", "cast:fido", -0.06, fido_y(280), 280, "hop", "olfato", "¡Snif, snif! Fido huele"),
    ],
    # Simple (8.7 s) arranca con "¡Snif, snif!": entran olfateando. Lo que solo
    # dice el cuento ("hay", "pero", "dos", "donde") cae por `at` donde no molesta.
    "cues": [
        cue("del", 0.0,
            do("nariz", "walk_to", x=0.57, time=1.7),
            do("pipa", "walk_to", x=0.27, time=1.8, delay=0.15),
            do("bubu", "walk_to", x=0.13, time=2.0, delay=0.3),
            do("huevo", "roll_to", x=0.4, time=1.9, delay=0.4)),
        # "Del otro lado hay plantas gigantes": el helecho se mece y todos lo miran.
        cue("hay", 0.1,
            do("helecho", "wobble"),
            do("pipa", "look_at", target="helecho"), do("bubu", "look_at", target="helecho"),
            do("pipa", "face", state="sorpresa", delay=0.5)),
        # "¡Snif, snif!": Fido baja la nariz dos veces mirando las huellas.
        cue("snif", 0.0,
            do("nariz", "look_at", target="huellas"),
            do("nariz", "nod", delay=0.3), do("nariz", "nod", delay=1.1)),
        # "Fido ladra": salta y habla.
        cue("fido", 0.24, do("nariz", "face", state="hablar"), do("nariz", "jump")),
        cue("huellas", 0.33,
            do("huellas", "grow", scale=1.25),
            do("pipa", "look_at", target="huellas"), do("bubu", "look_at", target="huellas"),
            do("pipa", "face", state="sorpresa")),
        cue("dinosaurio", 0.4, do("pipa", "jump"), do("bubu", "face", state="sorpresa")),
        # "Pipa abraza el huevo" (simple: "Pipa quiere llevar el huevo").
        cue("pipa", 0.49, do("pipa", "hug", target="huevo", time=0.9),
            do("nariz", "look_at", target="huevo"), do("bubu", "look_at", target="huevo")),
        cue("huevo", 0.67, do("huevo", "glow"), do("huevo", "bounce", delay=0.2)),
        # "Vamos a buscar a tu mamá": Bubu dice que sí y Fido salta.
        cue("mama", 0.75, do("bubu", "nod"), do("bubu", "face", state="contento"),
            do("nariz", "face", state="contento"), do("nariz", "jump", delay=0.2)),
        # Simple: "Pipa está muy contenta" (en el cuento cae justo después de "mamá").
        cue("contenta", 0.78, do("pipa", "jump"), do("bubu", "jump", delay=0.15)),
        # "Pero hay dos caminos. ¿Por dónde irán?": Pipa piensa, mira a un lado y al otro.
        cue("pero", 1.0, do("pipa", "face", state="pensar")),
        cue("dos", 1.0, do("pipa", "look_at", target="helecho"), do("pipa", "turn")),
        cue("donde", 1.0, do("pipa", "look_at", target="bubu"), do("pipa", "turn")),
    ],
    "decision": {"options": [
        {"text": "Por el río de las burbujas", "image": "art/op_rio.svg", "to": "a3"},
        {"text": "Por el bosque que canta", "image": "art/op_bosque.svg", "to": "b3"},
    ]},
}

pages["a3"] = {
    "background": "art/bg_rio.svg",
    "text": T(
        "El río es muy ancho. A Pipa le tiemblan las patas. ¡Splash! Tina los lleva en su lomo. "
        "Pipa se pone contenta.",
        "El río de las burbujas es ancho y hondo. ¡Plop, plop! A Pipa le tiemblan un poquito las "
        "patas. ¡Splash! Aparece Tina, una triceratops bebé: “¡Súbanse! Yo los llevo”. ¡Y cruzan "
        "felices!",
        "El río de las burbujas es ancho y hondo. ¡Plop, plop! Las burbujas suben y revientan. "
        "Pipa mira la otra orilla y le tiemblan un poquito las patas. ¡Splash! Aparece Tina, una "
        "triceratops bebé con tres cuernitos: “¡Súbanse a mi lomo! Yo sé nadar”. ¡Y cruzan "
        "riendo!"),
    "pendant": [{"color": "naranja", "at": 0.32}, {"color": "amarillo", "at": 0.88}],
    "characters": [ch("bubu", -0.22, 0.66, 0.38), ch("pipa", -0.1, 0.66, 0.4)],
    # Pipa y Bubu se suben al lomo de Tina y su cuerpo les tapa las patas (los
    # personajes van detrás de los tocables); Fido va después de Tina: se sienta
    # arriba de su cabeza, adelante de la gola.
    "tappables": [
        tap("tina", "art/tina.svg", 0.62, 0.52, 400, "hop", "paso", "¡Hola! Soy Tina", hidden=True),
        tap("fido", "cast:fido", -0.05, fido_y(280), 280, "hop", "guau", "¡Guau! Fido"),
        tap("burbuja", "art/burbuja.svg", 0.44, 0.3, 140, "float", "burbuja", "¡Plop! Una burbuja"),
        tap("pez", "art/pez.svg", 0.46, 0.66, 170, "wiggle", "agua", "Un pez naranja"),
        huella("huella_2", 0.7, 0.16),
    ],
    # Llegan a la orilla, Tina sale del agua con el "¡Splash!", se suben y cruzan
    # hacia la derecha. Simple (9.4 s) no dice "hondo", "plop", "súbanse", "y" ni
    # "felices": esos caen por `at` (las burbujas entre "ancho" y "A Pipa"; subirse
    # con "lleva", cruzar con "Pipa se pone contenta").
    "cues": [
        cue("el", 0.0,
            do("fido", "walk_to", x=0.35, time=1.5),
            do("pipa", "walk_to", x=0.24, time=1.7, delay=0.1),
            do("bubu", "walk_to", x=0.1, time=1.9, delay=0.25)),
        # "ancho y hondo": el pez salta en el agua y lo miran.
        cue("ancho", 0.15,
            do("pez", "bounce"),
            do("pipa", "look_at", target="pez"), do("bubu", "look_at", target="pez"),
            do("fido", "look_at", target="pez")),
        cue("hondo", 0.2, do("pipa", "face", state="esperar")),
        cue("plop", 0.22, do("burbuja", "grow", scale=1.2), do("burbuja", "bounce"),
            do("pipa", "look_at", target="burbuja")),
        cue("plop", 0.26, do("burbuja", "bounce"),
            do("fido", "look_at", target="burbuja"), do("fido", "jump")),
        cue("tiemblan", 0.34, do("pipa", "scared")),
        # Bubu la acompaña.
        cue("patas", 0.41, do("bubu", "hug", target="pipa", time=0.9)),
        cue("splash", 0.53,
            do("tina", "appear", time=0.5), do("tina", "bounce", delay=0.45),
            do("pez", "bounce"),
            do("pipa", "jump"), do("pipa", "face", state="sorpresa"),
            do("pipa", "look_at", target="tina"), do("bubu", "look_at", target="tina"),
            do("fido", "look_at", target="tina")),
        cue("tina", 0.63, do("tina", "wobble"), do("fido", "wave")),
        # "¡Súbanse!": saltan a su lomo (simple: "Tina los lleva").
        cue("subanse", 0.665,
            do("fido", "walk_to", x=0.69, y=fido_y(280, 0.47), time=1.0),
            do("fido", "jump", delay=0.3),
            do("pipa", "walk_to", x=0.61, y=0.58, time=1.2, delay=0.1),
            do("pipa", "jump", delay=0.5),
            do("bubu", "walk_to", x=0.55, y=0.58, time=1.3, delay=0.2),
            do("bubu", "jump", delay=0.7)),
        # "¡Y cruzan felices!": Tina nada hasta la otra orilla con los tres encima.
        cue("y", 0.84,
            do("tina", "move_to", x=0.84, time=1.4),
            do("fido", "move_to", x=0.91, time=1.4),
            do("pipa", "move_to", x=0.83, time=1.4),
            do("bubu", "move_to", x=0.77, time=1.4),
            do("pipa", "face", state="contento"), do("bubu", "face", state="contento"),
            do("fido", "face", state="contento")),
        cue("felices", 0.93, do("pipa", "jump"), do("fido", "jump", delay=0.15),
            do("bubu", "jump", delay=0.3)),
    ],
    "next": "a4",
}

pages["a4"] = {
    "background": "art/bg_cascada.svg",
    "text": T(
        "Llegan a una cascada muy alta. ¡El nido está arriba de todo! Pipa se sorprende. ¿Cómo "
        "van a subir?",
        "Tina los deja junto a una cascada. ¡Cuánta agua! Fido levanta la nariz: “El nido está "
        "allá arriba”. ¿Allá? ¡Arriba de todo! Hay piedras como escalones. Y cerca, Brachi come "
        "hojas.",
        "Tina los deja al pie de una cascada altísima. ¡Cuánta agua! Fido levanta la nariz y "
        "olfatea: “El nido está allá arriba”. Pipa mira hacia arriba, hacia arriba… ¡arriba de "
        "todo! Al costado hay piedras planas como escalones. Y cerca, Brachi mastica hojas, ñam, "
        "ñam."),
    "pendant": [{"color": "violeta", "at": 0.55}],
    # Llegan montados en Tina (un dibujo, no un tocable). Orden de dibujo: Bubu y
    # Pipa detrás de Tina (su cuerpo les tapa las patas), Fido adelante, arriba de
    # su cabeza, como en a3.
    # Tina sigue hacia la derecha y se va por detrás de la piedra y de Brachi (no
    # se da vuelta: su dibujo trae el cartel con el nombre y quedaría al revés).
    "characters": [ch("bubu", -0.27, 0.58, 0.38), ch("pipa", -0.21, 0.58, 0.4),
                   ch(TINA, -0.2, 0.69, 0.65), ch("fido", -0.13, 0.47, 0.34)],
    "tappables": [
        tap("cascada", "art/cascada.svg", 0.65, 0.3, 260, "float", "agua", "La cascada"),
        tap("piedra", "art/piedra.svg", 0.72, 0.63, 160, "bounce", "paso", "Una piedra plana"),
        tap("brachi", "art/brachi.svg", 0.86, 0.42, 340, "float", "hojas", "Brachi come hojas"),
        tap("arcoiris", "art/arcoiris.svg", 0.42, 0.17, 200, "grow", "campanita", "Un arcoíris"),
    ],
    # Simple (7.3 s) no dice "Tina", "deja", "cuánta", "Fido", "allá", "piedras",
    # "escalones", "Brachi" ni "hojas": la llegada en Tina va con "Llegan", y la
    # piedra y Brachi se mueven en "¿Cómo van a subir?" como pista de la elección.
    "cues": [
        # Llegan en el lomo de Tina, desde la izquierda.
        cue("tina", 0.0,
            do(TINA, "move_to", x=0.45, time=2.0),
            do("bubu", "move_to", x=0.38, time=2.0), do("pipa", "move_to", x=0.44, time=2.0),
            do("fido", "move_to", x=0.52, time=2.0),
            do("pipa", "face", state="contento"), do("fido", "face", state="contento")),
        # "Tina los deja": se bajan de un salto hacia la izquierda (cuando Tina ya llegó).
        cue("deja", 0.12,
            do("bubu", "walk_to", x=0.19, y=0.66, time=1.0, delay=1.3),
            do("bubu", "jump", delay=1.3),
            do("pipa", "walk_to", x=0.3, y=0.66, time=1.0, delay=1.45),
            do("pipa", "jump", delay=1.45),
            do("fido", "walk_to", x=0.41, y=0.66, time=1.0, delay=1.6),
            do("fido", "jump", delay=1.6)),
        # "¡Cuánta agua!": miran la cascada; Tina sigue su camino y Bubu la saluda.
        cue("cuanta", 0.33,
            do("cascada", "grow", scale=1.12),
            do("pipa", "look_at", target="cascada"), do("pipa", "face", state="sorpresa"),
            do("fido", "look_at", target="cascada"),
            do(TINA, "move_to", x=1.3, time=2.0, delay=0.7),
            do("bubu", "look_at", target=TINA), do("bubu", "wave", delay=0.8)),
        # "Fido levanta la nariz" y olfatea.
        cue("fido", 0.38, do("fido", "look_at", target="arcoiris"), do("fido", "nod")),
        cue("nido", 0.41,
            do("fido", "point_at", target="cascada"),
            do("pipa", "look_at", target="cascada"), do("bubu", "look_at", target="cascada")),
        cue("arriba", 0.48, do("cascada", "glow")),
        cue("alla", 0.5, do("pipa", "look_at", target="arcoiris"), do("pipa", "face", state="pensar")),
        cue("todo", 0.55,
            do("pipa", "jump"), do("pipa", "face", state="sorpresa"),
            do("bubu", "face", state="sorpresa"), do("fido", "face", state="sorpresa"),
            do("arcoiris", "glow")),
        cue("piedras", 0.9,
            do("piedra", "bounce"), do("pipa", "look_at", target="piedra"),
            do("bubu", "point_at", target="piedra")),
        cue("escalones", 0.92, do("pipa", "face", state="pensar")),
        cue("brachi", 0.95,
            do("brachi", "bounce"), do("pipa", "look_at", target="brachi"),
            do("fido", "look_at", target="brachi"), do("bubu", "look_at", target="brachi"),
            do("bubu", "face", state="contento")),
        cue("hojas", 0.98, do("brachi", "wobble")),
    ],
    "decision": {"options": [
        {"text": "Subir por las piedras, paso a paso", "image": "art/op_piedras.svg", "to": "p5_pasos"},
        {"text": "Pedirle ayuda a Brachi", "image": "art/op_brachi.svg", "to": "p5_brachi"},
    ]},
}

pages["b3"] = {
    "background": "art/bg_bosque.svg",
    "text": T(
        "¡Pum, pum! Aparece Rex. ¡Es enorme! Pipa tiene miedo. Bubu dice: “Tranquilo, yo también "
        "soy grandote”.",
        "Las hojas del bosque cantan. ¡Pum, pum! Aparece Rex, un tiranosaurio enorme. A Pipa se "
        "le erizan las plumas. Pero Rex mira el suelo, tímido. Bubu le dice: “Tranquilo, yo "
        "también soy grandote”.",
        "En este bosque, el viento hace cantar a las hojas. ¡Pum, pum! Detrás de un árbol aparece "
        "Rex, un tiranosaurio enorme. A Pipa se le erizan las plumas. Pero Rex no ruge: mira el "
        "suelo, muy tímido. Bubu se acerca despacio: “Tranquilo, yo también soy grandote”. Rex "
        "sonríe."),
    "pendant": [{"color": "naranja", "at": 0.4}, {"color": "verde", "at": 0.95}],
    # Entran desde la izquierda (Bubu adelante: como tocable se dibuja encima de
    # Pipa y no debe cruzarla); Rex aparece en el borde derecho y entra caminando.
    # Fido va antes que Pipa (se esconde detrás de ella); Bubu, después de Rex (el
    # abrazo queda adelante).
    "characters": [ch("fido", -0.22, 0.66, 0.34), ch("pipa", -0.14, 0.66, 0.4)],
    "tappables": [
        tap("rex", "art/rex.svg", 0.98, 0.45, 420, "wiggle", "rugido_suave", "Rex es tímido", hidden=True),
        tap("bubu", "cast:bubu", -0.08, fido_y(260), 260, "hop", "abrazo", "Bubu da abrazos"),
        tap("arbol", "art/arbol_canta.svg", 0.12, 0.35, 240, "wiggle", "campanitas", "El árbol suena"),
        huella("huella_2", 0.36, 0.2),
    ],
    # Simple (9.1 s) arranca con "¡Pum, pum!": entran mientras retumba. "plumas",
    # "suelo" y "tímido" no están en simple: caen por `at` junto a "Bubu dice".
    "cues": [
        cue(None, 0.0,
            do("pipa", "walk_to", x=0.22, time=1.6),
            do("fido", "walk_to", x=0.33, time=1.8, delay=0.1),
            do("bubu", "walk_to", x=0.45, time=1.8)),
        # "Las hojas del bosque cantan": el árbol se mece y suena.
        cue("hojas", 0.03, do("arbol", "wobble"), do("pipa", "look_at", target="arbol"),
            do("pipa", "face", state="contento")),
        cue("cantan", 0.1, do("arbol", "bounce"), do("fido", "look_at", target="arbol")),
        # "¡Pum, pum!": retumba el suelo y todos dan un saltito; miran hacia el ruido.
        cue("pum", 0.0,
            do("pipa", "bounce"), do("fido", "bounce", delay=0.05), do("bubu", "bounce", delay=0.1),
            do("pipa", "look_at", target="rex"), do("fido", "look_at", target="rex"),
            do("bubu", "look_at", target="rex")),
        cue("pum", 0.08,
            do("pipa", "bounce"), do("fido", "bounce", delay=0.05), do("bubu", "bounce", delay=0.1),
            do("pipa", "face", state="sorpresa")),
        cue("aparece", 0.14, do("rex", "appear", time=0.6), do("rex", "walk_to", x=0.74, time=1.2),
            do("bubu", "face", state="sorpresa")),
        # "enorme": Rex se agranda; Fido se esconde detrás de Pipa.
        cue("enorme", 0.33, do("rex", "grow", scale=1.12),
            do("fido", "walk_to", x=0.17, time=0.8), do("fido", "face", state="esperar")),
        cue("pipa", 0.44, do("pipa", "scared")),
        # "se le erizan las plumas": Pipa se infla.
        cue("plumas", 0.52, do("pipa", "grow", scale=1.1)),
        # "Rex mira el suelo, tímido": se achica y se balancea.
        cue("suelo", 0.6, do("rex", "grow", scale=0.95)),
        cue("timido", 0.65, do("rex", "wobble"), do("pipa", "look_at", target="rex")),
        # "Bubu le dice" (aventura: "se acerca despacio"): va despacio al lado de Rex.
        cue("bubu", 0.62, do("bubu", "hug", target="rex", time=1.5),
            do("fido", "look_at", target="bubu")),
        cue("tranquilo", 0.76, do("pipa", "grow", scale=1.0), do("pipa", "face", state="idle"),
            do("fido", "walk_to", x=0.33, time=1.0), do("fido", "face", state="idle")),
        # "yo también soy grandote": Bubu se agranda, orgulloso; a Rex le gusta.
        cue("grandote", 0.94, do("bubu", "grow", scale=1.15), do("rex", "bounce", delay=0.2)),
        cue("sonrie", 1.0, do("rex", "bounce")),
    ],
    "next": "b4",
}

pages["b4"] = {
    "background": "art/bg_bosque.svg",
    "text": T(
        "Rex dice bajito: “Yo sé dónde está el nido”. Rex quiere ayudar. ¿Van con Rex o van "
        "solos?",
        "Rex susurra: “Yo sé dónde está el nido de mamá Ptera”. Fido mueve la cola, zas, zas. "
        "Pero los otros dinosaurios se asustan con Rex. Pipa piensa. ¿Van con Rex, o solos y "
        "luego lo presentan?",
        "Rex habla bajito: “Yo sé dónde está el nido de mamá Ptera. Está en la montaña”. Fido "
        "mueve la cola, zas, zas. Pero hay un problema: los otros dinosaurios se asustan cuando "
        "ven a Rex. Pipa piensa con calma. ¿Van todos juntos, o van solos y luego presentan a "
        "Rex?"),
    # Sigue la escena de b3: Bubu quedó al lado de Rex. El huevo, en el suelo junto a Pipa.
    "characters": [ch("fido", 0.37, 0.66, 0.34), ch("pipa", 0.25, 0.66, 0.4), ch("bubu", 0.6, 0.66, 0.38)],
    "tappables": [
        tap("rex", "art/rex.svg", 0.75, 0.47, 400, "hop", "rugido_suave", "Rex saluda"),
        tap("montana", "art/montana.svg", 0.45, 0.22, 240, "float", "viento", "La montaña"),
        tap("mariposa", "art/mariposa.svg", 0.3, 0.3, 130, "float", "aleteo", "Una mariposa azul"),
        tap("huevo", "art/huevo.svg", 0.14, 0.6, 140, "grow", "brillo", "El huevo brilla"),
    ],
    # Simple (8.3 s) no dice "mamá", "Fido", "zas", "asustan" ni "piensa": el huevo
    # brilla tras "nido", Fido mueve la cola con "Rex quiere ayudar" y Rex se achica
    # y Pipa piensa justo antes de "¿Van con Rex…?".
    "cues": [
        # "Rex susurra": se balancea al hablar; todos lo miran. La mariposa pasea.
        cue("rex", 0.0,
            do("rex", "wobble", delay=0.3),
            do("pipa", "look_at", target="rex"), do("fido", "look_at", target="rex"),
            do("bubu", "look_at", target="rex"),
            do("mariposa", "fly_to", x=0.56, y=0.36, time=2.0, delay=0.5)),
        # "Yo sé…": Rex se agacha un poco para hablar bajito.
        cue("yo", 0.29, do("rex", "grow", scale=0.95)),
        cue("nido", 0.44,
            do("montana", "glow"), do("montana", "grow", scale=1.12),
            do("pipa", "look_at", target="montana"), do("fido", "look_at", target="montana"),
            do("bubu", "look_at", target="montana"), do("pipa", "face", state="sorpresa")),
        # "de mamá Ptera": el huevo de esa mamá brilla y salta.
        cue("mama", 0.47, do("huevo", "glow"), do("huevo", "bounce"),
            do("pipa", "look_at", target="huevo")),
        # "Fido mueve la cola, zas, zas" (simple: "Rex quiere ayudar"): Fido va
        # hacia Rex moviendo la cola, y a Rex le gusta.
        cue("fido", 0.56, do("fido", "face", state="contento"),
            do("fido", "walk_to", x=0.46, time=0.6), do("fido", "look_at", target="rex")),
        cue("zas", 0.58, do("fido", "wobble", time=1.4, delay=0.2), do("rex", "bounce", delay=0.4)),
        # "los otros dinosaurios se asustan con Rex": Rex se achica, triste;
        # Bubu se le arrima (sin `hug`: quedaría detrás del brazo de Rex).
        cue("asustan", 0.72, do("rex", "grow", scale=0.88),
            do("bubu", "walk_to", x=0.655, time=0.8), do("bubu", "face", state="contento", delay=0.85),
            do("pipa", "face", state="triste")),
        cue("piensa", 0.75, do("pipa", "face", state="pensar")),
        # "¿Van con Rex, o solos…?": Pipa señala a Rex y después a la montaña.
        cue("van", 0.77, do("pipa", "look_at", target="rex")),
        cue("rex", 0.83, do("pipa", "point_at", target="rex"), do("rex", "grow", scale=1.0)),
        cue("solos", 0.9, do("pipa", "point_at", target="montana"),
            do("pipa", "look_at", target="montana"),
            do("mariposa", "fly_to", x=0.38, y=0.38, time=1.2)),
        cue("presentan", 1.0, do("bubu", "nod")),
    ],
    "decision": {"options": [
        {"text": "Ir todos juntos con Rex", "image": "art/op_rex.svg", "to": "p5_rex"},
        {"text": "Ir solos y luego presentar a Rex", "image": "art/op_solos.svg", "to": "p5_amigo"},
    ]},
}


def p5(bg, text, characters, extra_taps):
    return {
        "background": bg, "text": text, "pendant": [{"color": "amarillo", "at": 0.85}],
        "characters": characters,
        "tappables": extra_taps + [huella("huella_3", 0.88, 0.2)],
    }


pages["p5_pasos"] = p5("art/bg_cascada.svg", T(
    "¡Hop! Una piedra. ¡Hop! Otra piedra. Bubu cuida el huevo. ¡Llegan arriba! Pipa está feliz.",
    "“Vamos paso a paso”, dice Pipa. ¡Hop! Una piedra. ¡Hop! Otra. ¡Hop! Y otra más. Bubu abraza "
    "el huevo para que no se caiga. Uf, cuántas piedras… ¡pero llegan arriba de todo!",
    "Pipa mira la escalera de piedras y dice: “Vamos paso a paso”. ¡Hop! Una piedra. ¡Hop! Otra. "
    "¡Hop! Y otra más. Cuando se cansan, se sientan un ratito y respiran hondo. Bubu abraza el "
    "huevo para que no se caiga. Uf, cuántas piedras… ¡pero llegan arriba de todo!"),
    [ch("pipa", 0.3, 0.6, 0.38), ch("bubu", 0.16, 0.74, 0.38)],
    [tap("piedra", "art/piedra.svg", 0.45, 0.7, 160, "bounce", "paso", "¡Hop! Un paso"),
     tap("huevo", "art/huevo.svg", 0.58, 0.45, 150, "grow", "brillo", "El huevo brilla"),
     tap("fido", "cast:fido", 0.72, 0.62, 280, "hop", "guau", "¡Guau! Fido")])
pages["p5_pasos"]["next"] = "p6_pasos"
pages["p5_pasos"]["secret_next"] = "s6"
pages["p5_pasos"]["text_position"] = "top"  # abajo están Bubu, la piedra y Fido

pages["p5_brachi"] = p5("art/bg_cascada.svg", T(
    "Pipa le pide ayuda a Brachi. Brachi baja su cuello largo. ¡Todos suben! Pipa está feliz.",
    "Pipa respira hondo: “Brachi, ¿nos ayudas a subir, por favor?”. “¡Claro que sí!”. Brachi baja "
    "el cuello hasta el pasto. Todos se suben y… ¡wiii! ¡Arriba, arriba, hasta la cascada!",
    "Pipa respira hondo y se acerca: “Hola, Brachi. Queremos llevar este huevo al nido. ¿Nos "
    "ayudas a subir, por favor?”. Brachi sonríe: “¡Claro que sí!”. Baja su cuello larguísimo "
    "hasta el pasto. Pipa, Fido y Bubu se suben con cuidado y… ¡wiii! ¡Arriba, arriba, hasta la "
    "cascada!"),
    [ch("pipa", 0.22, 0.66, 0.4), ch("fido", 0.33, 0.66, 0.34)],
    [tap("brachi", "art/brachi.svg", 0.62, 0.42, 380, "float", "hojas", "Gracias, Brachi"),
     tap("huevo", "art/huevo.svg", 0.42, 0.5, 150, "grow", "brillo", "El huevo brilla"),
     tap("bubu", "cast:bubu", 0.1, 0.62, 200, "hop", "abrazo", "¡Arriba, Bubu!")])
pages["p5_brachi"]["next"] = "p6_brachi"
pages["p5_brachi"]["secret_next"] = "s6"

pages["p5_rex"] = p5("art/bg_montana.svg", T(
    "Van con Rex. ¡Ay! Los dinosaurios se esconden. Pipa dice: “Rex es nuestro amigo”. Pipa está "
    "feliz.",
    "Rex camina con pasitos cortos, tap, tap, tap. ¡Ay! Los otros dinosaurios se esconden. Rex se "
    "agacha y saluda bajito. Pipa dice: “¡Es Rex, nuestro amigo!”. Y uno a uno, salen a saludar.",
    "Rex camina con pasitos cortos, tap, tap, tap. ¡Ay! Los otros dinosaurios corren a esconderse "
    "detrás de las piedras. Rex se agacha, baja la cabeza y saluda bajito: “Hola…”. Pipa explica: "
    "“Es Rex, nuestro amigo. Nos mostró el camino”. Y uno a uno, salen a saludar."),
    [ch("pipa", 0.22, 0.66, 0.4), ch("bubu", 0.09, 0.66, 0.38)],
    [tap("rex", "art/rex.svg", 0.62, 0.45, 400, "wiggle", "rugido_suave", "Rex saluda"),
     tap("piedra", "art/piedra.svg", 0.82, 0.6, 150, "bounce", "paso", "Una piedra"),
     tap("fido", "cast:fido", 0.36, 0.62, 280, "hop", "guau", "¡Guau! Fido")])
pages["p5_rex"]["next"] = "p6_rex"
pages["p5_rex"]["secret_next"] = "s6"

pages["p5_amigo"] = p5("art/bg_montana.svg", T(
    "Rex los espera abajo. ¡Snif, snif! Fido encuentra el nido. ¡Lo encontraron! Pipa está feliz.",
    "Rex se queda abajo: “Los espero aquí”. Pipa, Fido y Bubu suben la montaña. ¡Snif, snif! Fido "
    "sigue un olor… ¿Será por aquí? ¡Sí! Entre las rocas está el nido.",
    "Rex se queda abajo, junto a un árbol: “Los espero aquí”. Pipa, Fido y Bubu suben solos la "
    "montaña. ¡Snif, snif! Fido sigue un olor por aquí, por allá… ¿Será detrás de esa roca? ¡Sí! "
    "Ahí está el nido de mamá Ptera. Pipa ya sabe qué hará después: presentarle a Rex."),
    [ch("pipa", 0.24, 0.66, 0.4), ch("bubu", 0.11, 0.66, 0.38)],
    [tap("nido", "art/nido.svg", 0.62, 0.5, 260, "grow", "hojas", "El nido"),
     tap("fido", "cast:fido", 0.4, 0.6, 280, "hop", "olfato", "¡Snif, snif! Fido huele"),
     tap("rex_lejos", "art/rex.svg", 0.84, 0.6, 180, "wiggle", "rugido_suave", "Rex espera")])
pages["p5_amigo"]["next"] = "p6_amigo"
pages["p5_amigo"]["secret_next"] = "s6"


def p6(ending_id, title, bg, text, characters, taps):
    return {"background": bg, "text": text, "characters": characters, "tappables": taps,
            "ending": {"id": ending_id, "title": title}, "next": "p7"}


TAPS_NIDO = [
    tap("mama", "art/mama_ptera.svg", 0.62, 0.38, 360, "float", "aleteo", "Mamá Ptera"),
    tap("bebe", "art/ptera_bebe.svg", 0.5, 0.6, 170, "hop", "pio", "¡Pío! La ptera bebé"),
    tap("nido", "art/nido.svg", 0.78, 0.6, 200, "grow", "hojas", "El nido"),
]

pages["p6_pasos"] = p6("paso_a_paso", "Paso a paso se llega lejos", "art/bg_nido.svg", T(
    "Mamá Ptera recibe su huevo. ¡Crac, crac! Sale una ptera bebé. ¡Pío! Paso a paso se llega "
    "lejos.",
    "Mamá Ptera abre las alas: “¡Mi huevo!”. Entonces… ¡crac, crac, crac! Sale una ptera bebé: "
    "“¡Pío!”. Pipa mira la escalera larguísima y sonríe. Paso a paso se llega lejos.",
    "Mamá Ptera busca y busca su huevo. Pipa se lo da. “¡Mi huevo!”. Entonces… ¡crac, crac, crac! "
    "Sale una ptera bebé que estira las alas: “¡Pío!”. Mamá Ptera dice: “Gracias por subir, "
    "piedra por piedra”. Pipa mira la escalera larguísima. Paso a paso se llega lejos."),
    EQUIPO, TAPS_NIDO)

pages["p6_brachi"] = p6("pedir_ayuda", "Pedir ayuda es de valientes", "art/bg_nido.svg", T(
    "Brachi los deja junto al nido. ¡Crac, crac! Sale una ptera bebé. Pedir ayuda es de "
    "valientes.",
    "Brachi los deja justo al lado del nido. ¡Crac, crac! Sale una ptera bebé: “¡Pío!”. Pipa "
    "abraza el cuello de Brachi: “Gracias. Solos no podíamos”. Pedir ayuda es de valientes.",
    "Brachi baja la cabeza y los deja justo al lado del nido. Mamá Ptera recibe el huevo entre "
    "sus alas. ¡Crac, crac! Sale una ptera bebé: “¡Pío!”. Pipa abraza el cuello de Brachi: "
    "“Gracias. Solos no podíamos subir”. Brachi mueve la cola, contento. Pedir ayuda es de "
    "valientes."),
    EQUIPO, TAPS_NIDO[:2] + [tap("brachi", "art/brachi.svg", 0.85, 0.42, 300, "float", "hojas", "Brachi")])

pages["p6_rex"] = p6("rex_gigante_bueno", "Rex, el gigante bueno", "art/bg_nido.svg", T(
    "Rex lleva el huevo con cuidado. ¡Crac, crac! Sale una ptera bebé. Rex es un gigante bueno.",
    "Rex lleva el huevo despacito hasta el nido. Mamá Ptera abre grandes los ojos. ¡Un "
    "tiranosaurio! Rex dice: “Esto es tuyo”. ¡Crac, crac! Sale una ptera bebé. ¡Rex es un gigante "
    "bueno!",
    "Rex lleva el huevo entre sus patitas cortas, despacito, hasta el nido. Mamá Ptera abre "
    "grandes los ojos. ¡Un tiranosaurio! Pero Rex baja la cabeza y dice: “Esto es tuyo”. ¡Crac, "
    "crac! Sale una ptera bebé: “¡Pío!”. Todos los dinosaurios aplauden. ¡Rex es un gigante "
    "bueno!"),
    [ch("pipa", 0.22, 0.66, 0.4), ch("fido", 0.34, 0.66, 0.34)],
    TAPS_NIDO[:2] + [tap("rex", "art/rex.svg", 0.85, 0.48, 360, "hop", "rugido_suave", "Rex, el gigante bueno")])

pages["p6_amigo"] = p6("amigo_nuevo", "Hacer un amigo nuevo", "art/bg_nido.svg", T(
    "¡Crac, crac! Sale una ptera bebé. Pipa le presenta a Rex a mamá Ptera. ¡Hola, Rex! Ahora son "
    "amigos.",
    "Pipa le da el huevo a mamá Ptera. ¡Crac, crac! Sale una ptera bebé. Luego Pipa dice: “Quiero "
    "presentarte a alguien”. Rex se asoma, tímido. “¡Hola, Rex!”. ¡Un amigo nuevo!",
    "Pipa le da el huevo a mamá Ptera. ¡Crac, crac! Sale una ptera bebé: “¡Pío!”. Luego Pipa "
    "dice: “Quiero presentarte a alguien. Es grande, pero es tímido, y nos mostró el camino”. Rex "
    "se asoma despacito. Mamá Ptera sonríe: “¡Hola, Rex!”. ¡Ahora todos tienen un amigo nuevo!"),
    EQUIPO, TAPS_NIDO[:2] + [tap("rex", "art/rex.svg", 0.85, 0.5, 340, "wiggle", "rugido_suave", "Rex saluda")])

pages["s6"] = {
    "background": "art/bg_cielo.svg",
    "text": T(
        "Las huellas doradas brillan. ¡Crac! Sale la ptera bebé. Pipa le enseña a volar. ¡Fiuuu! "
        "Pipa está feliz.",
        "¡Las tres huellas doradas brillan juntas! ¡Crac! Sale la ptera bebé. Pipa abre las alas: "
        "“Mira, así: arriba y abajo”. Un aleteo, dos aleteos… ¡fiuuu! ¡La ptera bebé vuela!",
        "Las tres huellas doradas del camino brillan juntas. ¡Crac! Sale la ptera bebé. Pipa "
        "también es un pájaro, así que abre sus alas: “Mira, así: arriba y abajo, despacio”. La "
        "ptera bebé lo intenta. Un aleteo, dos aleteos, tres aleteos… ¡fiuuu! ¡Vuela! Y mamá "
        "Ptera vuela a su lado."),
    "pendant": [{"color": "amarillo", "at": 0.92}],
    "characters": [ch("pipa", 0.25, 0.6, 0.42, "contento"), ch("bubu", 0.1, 0.66, 0.38)],
    "tappables": [
        tap("bebe", "art/ptera_bebe.svg", 0.55, 0.35, 220, "float", "aleteo", "¡Vuela, ptera bebé!"),
        tap("mama", "art/mama_ptera.svg", 0.78, 0.28, 300, "float", "aleteo", "Mamá Ptera"),
        tap("nube", "art/nube.svg", 0.4, 0.15, 220, "float", "viento", "Una nube"),
        tap("fido", "cast:fido", 0.6, 0.6, 280, "hop", "guau", "¡Guau! Fido"),
    ],
    "ending": {"id": "secreto_volar", "title": "La ptera bebé aprende a volar", "secret": True},
    "next": "p7",
}

pages["p7"] = {
    "background": "art/bg_plaza.svg",
    "text": T(
        "Vuelven a la plaza. Pipa planta una semilla de luz. ¡Brilla en el árbol! Pipa está "
        "tranquila.",
        "Pipa, Fido y Bubu vuelven a la plaza. Pipa planta una semilla de luz en el Árbol de las "
        "Puertas, y respira tranquila. “Cuando conoces lo distinto, el miedo se va y llega un "
        "amigo”.",
        "Pipa, Fido y Bubu vuelven a la plaza. ¡Clic! La puerta verde se cierra despacio. Pipa "
        "saca una semilla de luz y la planta en el Árbol de las Puertas. La semilla brilla entre "
        "las hojas, y Pipa respira tranquila. “Cuando conoces lo distinto, el miedo se va y llega "
        "un amigo”."),
    "pendant": [{"color": "verde", "at": 0.65}],
    "characters": EQUIPO,
    "tappables": [
        tap("semilla", "art/semilla.svg", 0.6, 0.3, 160, "grow", "campanita", "Una semilla de luz"),
        tap("puerta", "art/puerta_verde.svg", 0.78, 0.42, 240, "wiggle", "puerta", "La puerta verde"),
        tap("arbol", "art/arbol_plaza.svg", 0.5, 0.42, 260, "wiggle", "hojas", "El Árbol de las Puertas"),
    ],
    "closing": True,
}

STORY = {
    "schema": 1,
    "id": "dino",
    "title": "El huevo que brillaba",
    "cast": ["pipa", "fido", "bubu"],
    "message": "Cuando conoces lo distinto, el miedo se va y llega un amigo.",
    "start": "p1",
    "door_color": "#7FC28E",
    "secret": {"requires": ["huella_1", "huella_2", "huella_3"], "page": "s6"},
    "pages": pages,
}

if __name__ == "__main__":
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(STORY, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"escrito {OUT}")
