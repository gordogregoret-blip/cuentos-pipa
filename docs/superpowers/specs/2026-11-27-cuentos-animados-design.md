# Cuentos animados: cada página es un corto sincronizado con la narración

Estado: propuesta (2026-11-27). Reemplaza el enfoque de "página ilustrada con personajes
quietos" por cortos animados.

## Intención

Luis probó la app con arte pintado, voz nueva y animación ambiental, y no le gusta que los
personajes estén estáticos. Lo que pide, en sus palabras: *"que la historia en cada página se
vaya desarrollando como una animación, un corto por página, donde los personajes desarrollen
las acciones a medida que el relator va contando el cuento"*.

Éxito: un chico mira una página y ve **actuar** lo que escucha. Cuando la narradora dice "algo
sale rodando, pum, pum, pum", el huevo rueda en ese momento; cuando dice "Pipa salta", Pipa
salta. Tiene que sentirse como un episodio de una serie infantil profesional.

## Objetivos

- Cada página tiene un guion de acciones ("cues") atado a palabras de la narración.
- Los personajes caminan, entran y salen de escena, saltan, se dan vuelta, señalan, se abrazan,
  vuelan (los que tienen alas), se asustan, festejan y cambian de cara según lo que pasa.
- Los objetos ruedan, aparecen, desaparecen, crecen, brillan, se mueven y tiemblan.
- La sincronía usa los tiempos por palabra que ya existen (alineados con Whisper).
- Funciona igual con los tres niveles de texto.
- Se mantienen: tocables interactivos, modo calma, botón de repetir, karaoke y colgante.

## No objetivos

- Animación dibujada cuadro por cuadro.
- Video generado con IA como base de la página (opción A descartada; ver Enfoques).
- Nuevos cuentos. La granja sigue siendo un adelanto.

## Anti-objetivos (sería un fracaso aunque "funcione")

- Movimientos bruscos, rápidos o que sobresalten. Es para 3 a 12 años e incluye chicos con
  autismo: todo suave y elástico, sin destellos.
- Acciones que no coinciden con lo que se escucha (un salto que llega dos segundos tarde).
- Personajes que cambian de aspecto entre páginas.
- Que el texto o las tarjetas tapen la acción importante.

## Restricciones

- Godot 4.7, `gl_compatibility` (Android). La app sigue debajo de 150 MB.
- Licencias gratis y con uso comercial.
- PC de autor: 16 GB de RAM y RTX 3060 Ti de 8 GB.
- Rig por piezas existente (`CharacterRig`, piezas de Nido) y `PageLife` (entradas, gestos,
  cámara lenta, partículas).

## Enfoques considerados

| Enfoque | A favor | En contra |
|---|---|---|
| **A. Video IA por página (Wan 2.2, Apache 2.0)** | Movimiento fluido y pintado | Clips de ~5 s; personajes que cambian entre clips; sin sincronía por palabra; minutos de GPU por clip y cientos de clips; app de cientos de MB; se pierden tocables y modo calma |
| **B. Animación por piezas guionada en Godot, sincronizada con la voz** | Personajes idénticos siempre; sincronía exacta; liviana; interactiva; gratis; reaprovecha todo | Movimiento "de recortes" (estilo *Peppa Pig* / *Pocoyo*), no dibujado a mano; hay que ampliar el rig y escribir guiones |
| **C. B + loops de IA para el ambiente** | Suma vida (agua que corre, cascada, brillo) sin los problemas de A | Trabajo extra; se hace después de B |

**Elegido: B, y C como segunda etapa.** Decisión de Claude: Luis describió el resultado y no la
herramienta, y B es lo único que garantiza sincronía con la voz y personajes consistentes.

## Diseño

### 1. Guion por página (`cues` en story.json)

Cada página suma una lista opcional `cues`. Cada cue dice **cuándo** y **qué**:

```json
"cues": [
  {"on": "abre", "at": 0.15, "do": [{"actor": "puerta", "action": "open"}]},
  {"on": "rodando", "at": 0.35, "do": [
    {"actor": "huevo", "action": "roll_to", "x": 0.5, "y": 0.62, "time": 1.6},
    {"actor": "pipa", "action": "look_at", "target": "huevo"}
  ]},
  {"on": "brilla", "at": 0.9, "do": [
    {"actor": "huevo", "action": "glow"},
    {"actor": "pipa", "action": "jump"},
    {"actor": "pipa", "action": "face", "state": "sorpresa"}
  ]}
]
```

- `on`: palabra ancla. Se busca, sin tildes ni mayúsculas ni signos, en el texto del nivel que
  se está leyendo, a partir de la palabra del cue anterior (así "pum, pum" no se confunde).
- `at`: fracción de 0 a 1 del relato, **obligatoria**. Se usa si la palabra no está en ese nivel
  (por ejemplo, el nivel "simple" dice otra cosa).
- `do`: acciones que arrancan juntas. Cada una puede llevar `delay` (segundos) para escalonar.
- Los actores son ids de personajes (`pipa`, `fido`…) o de tocables y elementos de la página
  (`huevo`, `puerta`, `rex`…).
- Las páginas pueden poner personajes fuera de cuadro (x < 0 o x > 1) para que entren
  caminando con un cue.

El esquema (`schema/story.schema.json`) valida acciones y parámetros, y `tools/validate.py`
verifica que cada actor exista en la página.

### 2. Motor de cues (`src/ui/CueRunner.gd`)

- Al empezar el relato de una página, calcula para cada cue el índice de palabra (por `on`) o el
  tiempo (por `at`).
- Escucha `Narrator.word(index)` y el reloj del narrador, y dispara las acciones cuando llega su
  momento. Con "repetir", la página vuelve a su estado inicial y el guion corre de nuevo.
- Al terminar el relato, todas las acciones pendientes se completan, para que la página siempre
  quede en su estado final antes de las tarjetas de decisión.
- En modo calma, cada acción salta a su estado final con un fundido corto, sin saltos, rebotes,
  temblores ni movimiento de cámara.
- Mientras corre un cue, `PageLife` no dispara gestos al azar sobre ese actor.

### 3. Vocabulario de acciones

**Personajes (CharacterRig):**
`walk_to(x, time)` con pasos, `enter(from)` y `exit(to)`, `jump`, `hop`, `turn` (darse vuelta),
`look_at(target)`, `point_at(target)`, `face(state)`, `talk(time)`, `wave`, `hug(target)`
(acercarse y abrazar), `fly_to(x, y, time)` (con aleteo, para los que tienen alas),
`scared` (encogerse y temblar suave), `celebrate`, `crouch` / `stand`, `nod`, `shake_head`.

**Objetos y criaturas de un solo sprite (Tappable / Sprite2D):**
`move_to`, `roll_to` (con giro), `bounce`, `appear` / `disappear`, `grow` / `shrink`, `glow`,
`wobble`, `hatch` (temblar y "romperse", para el huevo), `fly_to`, `open` (puertas: escala en x
desde la bisagra).

**Cámara:** `focus(target, zoom)` y `reset`, como paneo y zoom suaves de PageView.

Todas usan curvas suaves (TRANS_SINE / TRANS_BACK con rebote chico), duraciones de 0.25 a 2 s y
respetan `Motion.reduced`.

### 4. Escenas

- Revisar la puesta de cada página: quién empieza en cuadro, quién entra, dónde termina cada uno.
- Los guiones de las 18 páginas (dino 16 + granja 2) se escriben en `tools/content/dino.py` y
  `granja.py`, que son la fuente de los story.json. Una pasada de revisión cuida que cada acción
  coincida con una palabra que se escucha en el nivel "cuento", y que los niveles "simple" y
  "aventura" funcionen con sus anclas o su `at`.

### 5. Verificación

- Tests GUT: el motor dispara en la palabra ancla y cae a `at` si falta; repetir reinicia; el
  modo calma no anima; al terminar, todo queda en su estado final; cada acción del vocabulario
  existe.
- `tools/validate.py`: actores y acciones válidos en todas las páginas.
- Revisión visual: capturas en momentos clave de cada página (Capture con `--at`) y un video
  corto de una página (Movie Maker de Godot) para que Luis lo vea antes de seguir.

## Etapas

1. Motor de cues + esquema + validación + 6 acciones base (walk, jump, look_at, face, roll_to,
   appear), con la página p1 guionada completa como **muestra para que Luis apruebe**.
2. Resto del vocabulario y las 18 páginas guionadas.
3. (C) Loops de ambiente con IA: agua, cascada, brillo. Solo si Luis lo quiere después de ver
   la etapa 2.

## Lo que queda a criterio de quien construye

Duraciones exactas, curvas, nombres internos y en qué orden se implementan las acciones,
siempre dentro de los anti-objetivos.
