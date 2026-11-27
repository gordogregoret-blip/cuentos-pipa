# Cuentos animados, etapa 1: motor de cues + p1 de muestra

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Que cada página pueda llevar un guion de acciones (`cues`) atado a palabras de la narración, y que la página p1 de "El huevo que brillaba" se vea como un corto animado para que Luis lo apruebe.

**Architecture:** `CueRunner` (nodo hijo de cada PageView) resuelve cada cue a un índice de palabra (por `on`) o a un tiempo (por `at`) y lo dispara cuando el `Narrator` llega ahí. Las acciones viven en `src/anim/Actions.gd` (funciones estáticas que devuelven un Tween sobre un actor). StoryPlayer arranca el runner al empezar el relato y lo completa al terminar.

**Tech Stack:** Godot 4.7.1 GDScript, GUT; Python 3.12 (`tools/validate.py`, jsonschema) vía uv.

**Spec:** `docs/superpowers/specs/2026-11-27-cuentos-animados-design.md`

## Global Constraints

- Godot 4.7, renderer `gl_compatibility`; nada de shaders ni nodos fuera de eso.
- Movimiento suave: curvas TRANS_SINE / TRANS_BACK con rebote chico, duraciones de 0.25 a 2 s.
- Todas las acciones respetan `Motion.reduced` (modo calma): saltan al estado final con fundido corto, sin saltos, rebotes ni temblores.
- `at` es **obligatoria** en cada cue (0 a 1). `on` es opcional.
- Ancla: se compara sin tildes, sin mayúsculas y sin signos, buscando desde la palabra del cue anterior.
- La fuente de los story.json es `tools/content/dino.py`; nunca editar `stories/dino/story.json` a mano.
- Comandos: Godot = `C:\Users\Luis\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.1-stable_win64_console.exe`; uv = `C:\Users\Luis\AppData\Local\Microsoft\WinGet\Packages\astral-sh.uv_Microsoft.Winget.Source_8wekyb3d8bbwe\uv.exe`; exportar `PYTHONUTF8=1`.
- Commits chicos en la rama `feat/calidad-estudio`, con el trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. `git add` solo de los archivos de la tarea.

## Review Focus

- Una palabra ancla que aparece varias veces ("pum, pum, pum"): cada cue debe tomar la siguiente aparición después del cue anterior, no la primera. → test en Task 2.
- El nivel "simple" no tiene la palabra ancla: el cue igual se dispara por `at`. → test en Task 2.
- Apretar "repetir" a mitad de página: los actores vuelven a su posición inicial y el guion corre de nuevo, sin acciones duplicadas. → test en Task 4.
- Pasar de página mientras corre una acción: no debe quedar un tween vivo sobre un nodo liberado (errores "previously freed"). → test en Task 4.
- Página sin `cues` (las otras 17): todo sigue igual que hoy. → test en Task 4.

---

### Task 1: Esquema y validación de `cues`

**Files:**
- Modify: `schema/story.schema.json` (propiedades de página)
- Modify: `tools/validate.py` (`_graph_errors` o una función nueva llamada desde `validate_story`)
- Test: `tools/tests/test_validate.py`

**Interfaces:**
- Produces: forma de un cue `{"on"?: str, "at": number 0..1, "do": [action]}`; acción `{"actor": str, "action": enum, "delay"?: number >= 0, ...params}`. Acciones válidas en esta etapa: `walk_to`, `jump`, `look_at`, `face`, `roll_to`, `appear`, `disappear`. Parámetros: `x`, `y` (number), `time` (number > 0), `target` (str), `state` (str, uno de `CharacterRig.STATES`).

- [ ] **Step 1: Tests que fallan** en `tools/tests/test_validate.py`, usando una copia del fixture mini en `tmp_path`:
  - `test_cue_with_unknown_actor_is_an_error`: un cue con `"actor": "nadie"` en p1 → `validate_story` devuelve un error que contiene `"nadie"`.
  - `test_cue_without_at_fails_schema`: un cue sin `at` → error de esquema.
  - `test_cue_with_unknown_action_fails_schema`: `"action": "volar_al_espacio"` → error de esquema.
  - `test_valid_cue_passes`: `{"on": "plaza", "at": 0.5, "do": [{"actor": "pipa", "action": "jump"}]}` → sin errores.
- [ ] **Step 2: Correr y ver que fallan:** `uv run --no-project --with-requirements tools/requirements.txt python -m pytest tools/tests/test_validate.py -q` → FAIL.
- [ ] **Step 3: Implementar.** En el esquema, `cues` es un array de `$defs/cue`; `action` es un enum con las 7 acciones. En `validate.py`, los actores válidos de una página son los ids de `characters` más los de `tappables`.
- [ ] **Step 4: Correr de nuevo** → PASS. Correr también `python tools/validate.py stories --check-trees` → `✓ dino`, `✓ granja`.
- [ ] **Step 5: Commit** `feat(cues): esquema y validación del guion de acciones por página`.

### Task 2: Resolución de anclas (`CueTiming`)

**Files:**
- Create: `src/anim/CueTiming.gd` (`class_name CueTiming`, RefCounted, solo lógica pura)
- Test: `test/unit/test_cue_timing.gd`

**Interfaces:**
- Produces: `static func normalize(w: String) -> String` (minúsculas, sin tildes, solo letras y números) y `static func resolve(cues: Array, words: PackedStringArray) -> Array[Dictionary]`. Devuelve un elemento por cue, en el mismo orden: `{"word": int}` si encontró la palabra ancla, o `{"at": float}` si no.

- [ ] **Step 1: Tests que fallan:**
  - `test_anchor_found`: palabras `["Pipa","juega.","¡Clic!","La","puerta"]`, cue `{"on":"clic","at":0.9}` → `[{"word": 2}]`.
  - `test_repeated_anchor_takes_next_occurrence`: palabras `["pum,","pum,","pum,","y","frena"]`, cues `on:"pum"` ×3 → words 0, 1, 2.
  - `test_missing_anchor_falls_back_to_at`: cue `{"on":"rodando","at":0.35}` sin esa palabra → `[{"at": 0.35}]`.
  - `test_no_on_uses_at`: cue `{"at":0.2}` → `[{"at":0.2}]`.
  - `test_normalize`: `normalize("¡Brilla!")` → `"brilla"`; `normalize("Árbol")` → `"arbol"`.
- [ ] **Step 2: Correr** `<godot> --headless -s addons/gut/gut_cmdln.gd -gselect=test_cue_timing` → FAIL.
- [ ] **Step 3: Implementar.** La búsqueda de cada cue arranca en (índice del cue anterior que se resolvió por palabra) + 1.
- [ ] **Step 4: Correr** → PASS.
- [ ] **Step 5: Commit** `feat(cues): resolución de palabras ancla`.

### Task 3: Acciones base (`Actions`)

**Files:**
- Create: `src/anim/Actions.gd` (`class_name Actions`, RefCounted)
- Modify: `src/cast/CharacterRig.gd` (solo si hace falta un método público para saltar; no cambiar comportamientos existentes)
- Test: `test/unit/test_actions.gd`

**Interfaces:**
- Consumes: `CharacterRig.walk_to(x: float, seconds: float) -> Tween`, `look_at_point(global_point: Vector2)`, `set_state(StringName)`; `Motion.reduced`, `Motion.duration(s)`.
- Produces: `static func run(owner: Node, actor: Node, act: Dictionary, page_size: Vector2, actors: Dictionary) -> Tween`. Devuelve un Tween creado con `owner.create_tween()`, para que muera con la página. `actor` es un CharacterRig, un Sprite2D o un Tappable (Control). `actors` mapea id → nodo (para `target`). Las coordenadas `x`, `y` son fracciones de `page_size`. Constantes: `JUMP_PX := 70.0`, `ROLL_TURNS := 2.0` (vueltas por cada 0.3 de ancho recorrido), `FADE := 0.35`.

  | Acción | Efecto |
  |---|---|
  | `walk_to` | rig: `walk_to`; otros: mover la posición con TRANS_SINE |
  | `jump` | sube `JUMP_PX` y baja, con estiramiento y aplastamiento chico |
  | `look_at` | rig: `look_at_point` al actor `target` |
  | `face` | rig: `set_state(state)` |
  | `roll_to` | mueve a (x, y) girando proporcional a la distancia, con TRANS_SINE ease-out |
  | `appear` / `disappear` | fundido de `modulate:a` de 0 a 1 o de 1 a 0, con escala 0.8 → 1 al aparecer |

- [ ] **Step 1: Tests que fallan** (crear actores reales en el test: un CharacterRig "pipa" y un Sprite2D):
  - `test_walk_to_moves_rig_to_fraction`: page_size (1000, 500), `walk_to x=0.8 time=0.2`, esperar 0.4 s → `position.x ≈ 800`.
  - `test_jump_returns_to_ground`: después de terminar, `position.y` igual a la inicial.
  - `test_roll_to_rotates_and_arrives`: Sprite2D llega a (500, 300) y `rotation != 0` a mitad de camino.
  - `test_face_sets_state`: `face state=sorpresa` → `rig.state == &"sorpresa"`.
  - `test_appear_fades_in`: empieza con `modulate.a == 0` y termina en 1.
  - `test_calm_mode_snaps`: con `Motion.reduced = true`, `walk_to` deja la posición final en ≤ `FADE` s y `jump` no cambia `position.y` en ningún frame.
- [ ] **Step 2: Correr** `-gselect=test_actions` → FAIL.
- [ ] **Step 3: Implementar** `Actions.run` con un `match` por acción y un helper por acción.
- [ ] **Step 4: Correr** → PASS; correr la suite completa → todo verde.
- [ ] **Step 5: Commit** `feat(anim): acciones base (caminar, saltar, mirar, cara, rodar, aparecer)`.

### Task 4: `CueRunner` conectado a la página y al narrador

**Files:**
- Create: `src/anim/CueRunner.gd` (`class_name CueRunner`, Node)
- Modify: `src/ui/PageView.gd` (`var cues: CueRunner`, creado en `build()` con `page.get("cues", [])`; `func actors() -> Dictionary` con personajes + tocables por id)
- Modify: `src/ui/StoryPlayer.gd` (`_start_narration`: `page_view.cues.start(words)`; `_on_narration_finished`: `page_view.cues.finish()`; en cada `word`: `page_view.cues.on_word(i, narrator.clock, narrator.duration)`)
- Modify: `src/ui/PageLife.gd` (no hacer quirks sobre un actor mientras `cues.is_busy(actor)`)
- Test: `test/unit/test_cue_runner.gd` (usa `res://test/fixtures/stories/mini` con un cue agregado en el test)

**Interfaces:**
- Consumes: `CueTiming.resolve`, `Actions.run`.
- Produces: `CueRunner.setup(page_view: PageView, cues: Array)`, `start(words: PackedStringArray) -> void` (guarda la posición, rotación, escala, modulate y estado inicial de cada actor la primera vez, y los restaura en cada start), `on_word(index: int, clock: float, duration: float) -> void`, `finish() -> void` (dispara los cues pendientes y completa los tweens, con `custom_step` grande o saltando al final), `is_busy(actor: Node) -> bool`, `fired_count() -> int`.

- [ ] **Step 1: Tests que fallan:**
  - `test_cue_fires_on_anchor_word`: cue `on` = 3.ª palabra del texto "cuento" de p1 del fixture; avanzar el narrador hasta la palabra 2 → `fired_count() == 0`; hasta la 3 → `1`.
  - `test_at_cue_fires_by_clock`: cue `{"at": 0.5}` se dispara cuando `clock/duration >= 0.5`.
  - `test_finish_completes_everything`: un `walk_to` de 2 s; llamar `finish()` → el actor está en la posición final en ese mismo frame.
  - `test_repeat_restores_and_replays`: correr la página completa, `p.repeat()` → el actor vuelve a la posición inicial y `fired_count()` se reinicia y vuelve a subir.
  - `test_page_change_mid_action_is_clean`: arrancar un `walk_to` largo, `p.next()` → sin errores de GUT (`assert_no_new_orphans` y ningún SCRIPT ERROR).
  - `test_page_without_cues_is_unchanged`: la p2 del fixture sin `cues` → `page_view.cues.fired_count() == 0` y la suite de flujo sigue verde.
- [ ] **Step 2: Correr** `-gselect=test_cue_runner` → FAIL.
- [ ] **Step 3: Implementar** el runner y las tres conexiones de StoryPlayer. Las acciones con `delay` usan `tween_interval(delay)` antes de la acción.
- [ ] **Step 4: Correr** la suite completa → todo verde (hoy 183 tests).
- [ ] **Step 5: Commit** `feat(cues): motor de guion sincronizado con la narración`.

### Task 5: Guion de la página p1 y video de muestra

**Files:**
- Modify: `tools/content/dino.py` (página `p1`: posiciones iniciales y `cues`)
- Regenerate: `stories/dino/story.json` (`uv run --no-project python tools/content/dino.py`)
- Modify: `tools/store_assets/Capture.gd` (opción `--movie` que graba con Movie Maker, o capturas en `--at` segundos)

**Interfaces:**
- Consumes: el formato de cues de Task 1 y las acciones de Task 3.

Puesta de p1 (nivel "cuento"): *"Pipa, Fido y Bubu juegan en la plaza. ¡Clic! La puerta verde se abre sola. Algo sale rodando, pum, pum, pum, y frena a los pies de Pipa. ¡Es un huevo enorme! Y de pronto… ¡brilla!"*

| Ancla (`on`) | `at` | Acciones |
|---|---|---|
| `juegan` | 0.05 | bubu `jump`; fido `jump` con `delay` 0.2 |
| `clic` | 0.25 | pipa, bubu y fido `look_at` puerta; pipa `face` sorpresa |
| `rodando` | 0.4 | huevo `appear` (empieza invisible junto a la puerta, x 0.72, y 0.5) |
| `pum` | 0.45 | huevo `roll_to` x 0.42 y 0.62 time 1.8 |
| `pies` | 0.62 | pipa `jump` |
| `enorme` | 0.75 | bubu y fido `walk_to` hacia el huevo (bubu x 0.3, fido x 0.55) |
| `brilla` | 0.92 | pipa `face` sorpresa; bubu `jump` |

- [ ] **Step 1:** escribir la puesta en `dino.py` (huevo arranca en x 0.72, y 0.5, invisible; `appear` lo muestra) y regenerar el JSON.
- [ ] **Step 2:** `python tools/validate.py stories --check-trees` → `✓ dino`, `✓ granja`; suite GUT completa → verde.
- [ ] **Step 3:** grabar la página con audio, de ser posible con Movie Maker de Godot (`--write-movie D:/AI/shots/p1.avi --fixed-fps 30`), y si no, capturas a 1, 3, 5, 7 y 9 s en `D:\AI\shots\p1_*.png`. Mirarlas y verificar que cada acción cae sobre su palabra.
- [ ] **Step 4: Commit** `feat(dino): p1 animada como muestra del nuevo enfoque`.
- [ ] **Step 5:** mostrarle a Luis el video o las capturas y abrir el juego en p1. Esperar su visto bueno antes de la etapa 2 (resto del vocabulario y de las páginas).
