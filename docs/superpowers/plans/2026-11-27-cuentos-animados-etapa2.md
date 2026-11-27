# Cuentos animados, etapa 2: vocabulario completo y todas las páginas

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Completar el vocabulario de acciones del spec y guionar las 17 páginas que faltan (dino 15 + granja 2), además de pulir p1 (puerta que se abre, huevo que brilla, anclas del nivel simple).

**Architecture:** Mismo motor de la etapa 1 (`CueTiming` → `CueRunner` → `Actions.run`). Las acciones nuevas son ramas nuevas de `Actions.run` y valores nuevos del enum del esquema. Los guiones se escriben en `tools/content/dino.py` y `granja.py`.

**Tech Stack:** Godot 4.7.1 GDScript, GUT; Python 3.12 con uv (jsonschema).

**Spec:** `docs/superpowers/specs/2026-11-27-cuentos-animados-design.md` (secciones 3 y 4, y anti-objetivos).

## Global Constraints

- Las mismas de la etapa 1 (`docs/superpowers/plans/2026-11-27-cuentos-animados-etapa1.md`, Global Constraints): curvas suaves TRANS_SINE / TRANS_BACK con rebote chico, 0.25 a 2 s, modo calma sin saltos ni temblores, `at` obligatoria, la fuente es `tools/content/*.py`, git add solo de archivos propios, trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **No cambiar el texto de ninguna página.** La narración ya está grabada y alineada palabra por palabra.
- Temblores (`scared`, `wobble`, `hatch`): amplitud ≤ 6 px o ≤ 0.08 rad, a ≤ 6 Hz. Nada que asuste ni destelle.
- Una acción nunca pisa a otra sobre el mismo actor: si un cue reutiliza un actor que está en movimiento, la acción nueva arranca desde el estado de reposo que fijó la anterior (ver minor de la etapa 1: "acciones que toman el estado actual como reposo").
- Cada página se verifica con capturas `--at` en el nivel "cuento" y una pasada en "simple".

## Review Focus

- Dos cues seguidos sobre el mismo actor (un salto mientras camina): termina en el piso y en el destino. → test en Task 1.
- `glow` en modo calma: brillo fijo y suave, sin pulso. → test en Task 1.
- `open` de la puerta y luego "repetir": la puerta vuelve a estar cerrada. → test en Task 1.
- Una página con `fly_to` de un personaje con alas (Pipa, mamá Ptera): no sale de cuadro ni tapa el texto (y ≥ 0.15 y ≤ 0.7). → verificación visual en Tasks 3 a 5.
- Las páginas de decisión: las tarjetas aparecen recién cuando el guion terminó (`finish()` antes de mostrar tarjetas). → test en Task 2.

---

### Task 1: Vocabulario completo de acciones

**Files:**
- Modify: `src/anim/Actions.gd`, `schema/story.schema.json` (enum de `action` y parámetros), `tools/validate.py` (parámetros obligatorios por acción: `walk_to`/`roll_to`/`move_to`/`fly_to` necesitan x o y; `face` necesita `state`; `look_at`/`point_at`/`hug` necesitan `target`)
- Test: `test/unit/test_actions.gd`, `tools/tests/test_validate.py`

**Interfaces:**
- Consumes: `Actions.run(owner, actor, act, page_size, actors) -> Tween` y sus helpers (`_dest`, `_move`, `_center_pivot`, `_secs`, `_rig_of`).
- Produces: acciones nuevas `turn`, `point_at`, `hug`, `fly_to`, `scared`, `celebrate`, `nod`, `shake_head`, `wave`, `move_to`, `bounce`, `grow`, `shrink`, `glow`, `wobble`, `hatch`, `open`. Parámetro nuevo `scale` (number > 0) para `grow`/`shrink`.

| Acción | Efecto |
|---|---|
| `turn` | da vuelta al actor (escala x × -1) con un giro de 0.25 s |
| `point_at` | rig: `point_at` hacia el centro del `target` |
| `hug` | camina hasta quedar a 0.06 de ancho del `target` y pone `contento` |
| `fly_to` | rig con alas: aletea (estado `saludar` o el gesto de alas) mientras se mueve en arco suave a (x, y) |
| `scared` | `esperar` + temblor chico 0.6 s y vuelve |
| `celebrate` | `bailar` durante `time` (default 1.2 s) y vuelve a `idle` |
| `nod` / `shake_head` | la cabeza asiente o niega dos veces |
| `wave` | `saludar` 1 s |
| `move_to` | como `walk_to`, sin estado de caminar (objetos) |
| `bounce` | dos rebotes chicos en el lugar |
| `grow` / `shrink` | escala hacia `scale` (default 1.25 / 0.8) con TRANS_BACK |
| `glow` | aura cálida: un sprite hijo `Glow` detrás del actor (gradiente radial crema, alpha 0 → 0.55) que respira despacio; en calma, fijo en 0.45 |
| `wobble` | balanceo de rotación ±0.08 rad, 3 veces |
| `hatch` | `wobble` más fuerte y escala 1.1 → 1; queda listo para que un cue `disappear` o `appear` del bebé haga el resto |
| `open` | puerta: escala x de 1 a 0.25 con pivote en el borde de la bisagra (izquierda), como si girara |

- [ ] **Step 1: Tests que fallan** (uno por acción, con actores reales como en la etapa 1), con estos nombres y asserts mínimos:
  - `test_turn_flips_scale_x`
  - `test_open_scales_from_hinge`: borde izquierdo quieto, `scale.x ≈ 0.25`
  - `test_glow_adds_child_and_breathes`: existe el hijo `Glow` y su alpha llega a > 0.3
  - `test_glow_calm_is_steady`
  - `test_hug_ends_next_to_target_and_happy`
  - `test_fly_to_arcs_and_arrives`: a mitad de camino `y` está por encima de la recta
  - `test_scared_returns_to_rest`
  - `test_two_cues_same_actor_end_at_rest`: un `jump` lanzado durante un `walk_to` → termina en el piso y en el destino
  - `test_open_then_repeat_closes_again`, en `test_cue_runner.gd`
  - En pytest, `test_cue_missing_required_param_is_error` para cada acción con parámetro obligatorio.
- [ ] **Step 2: Correr y ver que fallan.**
- [ ] **Step 3: Implementar.** Los helpers devuelven un Tween. Las acciones que dependen del reposo leen la meta `rest_*` del actor (la fija el CueRunner al hacer la foto) y no el valor actual.
- [ ] **Step 4: Suite completa en verde** (hoy 227) y pytest en verde.
- [ ] **Step 5: Commit** `feat(anim): vocabulario completo de acciones`.

### Task 2: Pulido de p1 y regla de las tarjetas

**Files:** `tools/content/dino.py` (p1), `src/ui/StoryPlayer.gd` (si hace falta), `test/unit/test_cue_runner.gd`

- [ ] **Step 1:** test `test_decision_cards_wait_for_script`: las tarjetas de una página de decisión aparecen recién después de `cues.finish()`.
- [ ] **Step 2:** p1, nivel cuento: en "abre", puerta `open`; en "brilla", huevo `glow` y `grow` 1.15. Anclas para el nivel "simple" (su texto: "¡Clic! La puerta verde se abre. Sale rodando un huevo grande. ¡Y brilla! Pipa se sorprende mucho."): cada cue de p1 tiene que caer bien en simple. Si una palabra ancla no está en simple, se ajusta el `at` para que quede en el lugar correcto del relato simple y, de ser posible, se elige un ancla que esté en los dos niveles.
- [ ] **Step 3:** validar, suite completa y capturas `--at` en cuento y en simple. Mirarlas.
- [ ] **Step 4: Commit** `feat(dino): p1 con puerta que se abre, huevo que brilla y simple afinado`.

### Task 3: Guiones dino, primera mitad (p2, a3, a4, b3, b4)

**Files:** `tools/content/dino.py`

Para cada página: leer el texto "cuento" y escribir los cues que actúan cada momento. Cada oración tiene que tener al menos una acción visible, y las onomatopeyas se actúan ("¡Snif, snif!" → Fido acerca la nariz y hace `nod`; "¡Plop, plop!" → `bounce` de la burbuja; "¡Pum, pum!" → Rex `appear` y entra caminando; Bubu "Tranquilo" → `hug` o se pone al lado). Se reacomodan las posiciones iniciales donde haga falta para que haya entradas y salidas (personajes que entran desde x < 0 o x > 1).

- [ ] **Step 1:** escribir los guiones y regenerar el JSON.
- [ ] **Step 2:** validar y suite completa.
- [ ] **Step 3:** capturas `--at` en 4 a 6 momentos por página (nivel cuento) más una en simple. Mirarlas: nada se superpone, nada tapa el texto y cada acción cae sobre su palabra.
- [ ] **Step 4: Commit** `feat(dino): p2, a3, a4, b3 y b4 animadas`.

### Task 4: Guiones dino, segunda mitad (p5_*, p6_*, s6, p7)

**Files:** `tools/content/dino.py`

Igual que la Task 3, para las 10 páginas restantes. Momentos clave: los tres "¡Hop!" de p5_pasos, cada uno con un `jump` sobre una piedra; Brachi baja el cuello (`grow` o `move_to`) y los sube; el `hatch` del huevo y la ptera bebé que aparece ("¡crac, crac, crac!"); mamá Ptera `fly_to` y abre las alas; Pipa planta la semilla en p7 (`move_to` de la semilla al árbol, `glow` del árbol) y todos `celebrate` al final.

- [ ] **Steps 1 a 4** como en la Task 3. Commit: `feat(dino): p5, p6, s6 y p7 animadas`.

### Task 5: Granja (p1, p2) y video final

**Files:** `tools/content/granja.py`; `tools/store_assets/run.sh` (esperas de las capturas de la ficha, si cambian)

- [ ] **Step 1:** guionar las dos páginas de la granja (de noche: movimientos más lentos y suaves).
- [ ] **Step 2:** validar y suite completa.
- [ ] **Step 3:** grabar con Movie Maker un video de todo "El huevo que brillaba" siguiendo un camino completo (por ejemplo p1 → p2 → a3 → a4 → p5_pasos → p6_pasos → p7) en el nivel cuento: `D:\AI\shots\dino_cuento.mp4`. Mirar cuadros salteados.
- [ ] **Step 4:** regenerar las 24 capturas de la ficha de Play y el gráfico destacado (`--size`, como en el commit 86e6733), eligiendo momentos con acción.
- [ ] **Step 5: Commit** `feat: granja animada, video del cuento completo y capturas de Play`.
