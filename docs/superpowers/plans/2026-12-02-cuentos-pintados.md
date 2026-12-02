# Cuentos pintados e integrados — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Las 18 páginas (dino 16 + granja 2) se ven como un libro ilustrado en acuarela que se mueve: elenco, criaturas y objetos pintados, apoyados en el piso y con movimiento que se dobla.

**Architecture:**
- **Arte (offline):** se pinta con ComfyUI (SDXL + ControlNet). Las herramientas Python de `tools/art/` leen las definiciones de rig que vuelca Godot (`tools/art/rigs.json`), así no se duplican.
- **Runtime:**
  - un shader pintado con tinte de escena global;
  - piezas que se doblan (`BendPart`, una malla con shader de vértices) movidas por resortes;
  - aplastar y estirar en las acciones.
- **Criaturas:** pasan a ser rigs de `CharacterDefs`, con el mismo `CharacterRig` que el elenco.

**Tech Stack:** Godot 4.7.1 GDScript + GUT; Python 3.12 con uv (pillow, numpy, opencv-python-headless, rembg); ComfyUI portable en `D:\AI\ComfyUI_windows_portable`.

**Spec:** `docs/superpowers/specs/2026-12-02-cuentos-pintados-design.md`. La prueba de referencia está en `D:\Claude\cuentos-pipa-spike` (rama `spike/pintado-p6`, sin commits); de ahí se copian `tools/art/paint_cast.py`, `tools/art/paint_props.py`, los PNG y los cambios de shader, rig y PageView.

## Global Constraints

- **Dónde trabajar:**
  - Todo en el worktree `D:\Claude\cuentos-pipa-pintados`, rama `feat/cuentos-pintados` creada desde `feat/calidad-estudio`.
  - En el `D:\Claude\cuentos-pipa` original no se toca nada: tiene cambios `.import`/CRLF ajenos.
- **Commits:**
  - `git add` solo de los archivos propios de cada tarea.
  - Trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Comandos:**
  - Godot: `G="/c/Users/Luis/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.1-stable_win64_console.exe"`.
  - Tests GUT: `"$G" --headless -s addons/gut/gut_cmdln.gd -gexit [-gselect=<archivo>]`.
  - pytest: `uv run --no-project --with pytest --with pillow --with numpy --with opencv-python-headless --with jsonschema python -m pytest`.
- **Textos y voces intocables:**
  - No cambiar textos, voces ni anclas `on`/`at` de los cues.
  - Sí se pueden cambiar `x`/`y`/`scale`/`size`, `text_position` e ids de actores.
- **Fuente de las historias:**
  - La fuente es `tools/content/dino.py` y `granja.py`. Nunca editar `story.json` a mano: regenerar con `uv run --no-project python tools/content/dino.py`.
  - Los cambios que la prueba hizo a mano en `story.json` (p6) se rehacen en `dino.py`.
- **Receta de pintura del elenco:**
  - sin contorno (`--nostroke`), ruido 0.25, denoise 0.75 (oso 0.8), canny 0.75, seed 3, `--face 41`;
  - negativo con "thick black outlines, flat vector, flat colors, sticker, clipart, digital art, cel shading".
- **Receta de objetos:** txt2img, 32 pasos, cfg 6.5, dpmpp_2m karras, fondo sacado con rembg `isnet-general-use`.
- **Tinte de escena:** `tint_amount` 0.35, color medio del fondo. Mezcla: `col = mix(col, col*t, tint_amount); col = mix(col, scene_tint.rgb, tint_amount*0.12)`.
- **Sombra de contacto:** degradé radial de 128 px; colores (0.2, 0.13, 0.08) con alfa 0.42 → 0.22 → 0; escala `Vector2(size.x*1.25, size.y*1.6)/128`; posición (0, 14).
- **PNG nuevos:** lado máximo 1024 px.
- **RAM (PC de 16 GB):**
  - ComfyUI se lanza con `--disable-pinned-memory`.
  - Nunca a la vez que el TTS.
  - Si el sistema lo mata, no relanzarlo sin avisar a Luis.
- **Modo calma (`Motion.enabled()` falso):** sin resortes ni balanceo ni aplastar. Las piezas quedan quietas, con `bend` en 0.

## Review Focus

- **Página con el elenco y dos criaturas:** el tinte llega a todo, incluidos los tocables `TextureRect` y los rigs dentro de tocables. → test en Task 1.
- **Modo calma:** ninguna pieza se dobla ni se aplasta. → tests en Tasks 3 y 4.
- **Cambiar de página a mitad de un salto:** el rig de la página nueva arranca sin aplastar (escala 1). → test en Task 4.
- **Una criatura que cambia de personaje a rig** (Tina, Brachi): sus cues siguen encontrando al actor. → test de contenido en Task 5.
- **Un objeto sin PNG pintado o con el dibujo provisorio:** no pasa los tests. → test en Task 7.

---

### Task 1: Pasar a la rama el look de la prueba (shader, tinte y sombra)

**Files:**
- Create: worktree `D:\Claude\cuentos-pipa-pintados` (`git worktree add ../cuentos-pipa-pintados -b feat/cuentos-pintados feat/calidad-estudio`).
- Create: `art/shaders/painted_inc.gdshaderinc`, con la función `painted(vec4 c, vec2 uv, vec2 px) -> vec4` (luz, borde, grano y tinte).
- Modify: `art/shaders/painted.gdshader`. Pasa a usar el include y `global uniform vec4 scene_tint; global uniform float tint_amount;`.
- Modify: `project.godot`. Declara los dos globales en `[shader_globals]`: `scene_tint` color blanco y `tint_amount` float 0.0.
- Modify: `src/cast/CharacterRig.gd`, en `_add_shadow()`. Usa un `Sprite2D` con `GradientTexture2D` radial y los valores de Global Constraints.
- Modify: `src/ui/PageView.gd`. Agrega `static func scene_tint_of(tex: Texture2D) -> Color` (imagen reducida a 1×1) y, después de poner el fondo, llama `RenderingServer.global_shader_parameter_set(&"scene_tint", ...)` y `(&"tint_amount", 0.35)`.
- Test: `test/unit/test_painted_look.gd`.

**Interfaces:**
- Produce `PageView.scene_tint_of(tex: Texture2D) -> Color` y el include `painted_inc.gdshaderinc`, que usan `bend.gdshader` (Task 3) y `ambient.gdshader` (Task 9).

- [ ] **Step 1: Escribir los tests que fallan**
  - `test_scene_tint_is_mean_color`:
    - una `ImageTexture` de 4×4, mitad (1,0,0) y mitad (0,0,1);
    - `PageView.scene_tint_of(...)` ≈ (0.5, 0, 0.5) con tolerancia de 0.05.
  - `test_page_sets_global_tint`:
    - construir un `PageView` con la página `p1` del fixture `MINI`;
    - `RenderingServer.global_shader_parameter_get(&"tint_amount") == 0.35`.
  - `test_shadow_is_soft_gradient`:
    - el nodo `Sombra` de un rig `pipa` es `Sprite2D`;
    - su `texture` es `GradientTexture2D` con `fill == GradientTexture2D.FILL_RADIAL`.
- [ ] **Step 2: Correr** `-gselect=test_painted_look` → FAIL. Esperado: `scene_tint_of` no existe y `Sombra` es `Polygon2D`.
- [ ] **Step 3: Implementar.** Shader, include, globales, sombra y tinte, según Files.
- [ ] **Step 4: Correr** toda la suite GUT → PASS (260 tests o más), sin `SCRIPT ERROR`.
- [ ] **Step 5: Commit** `feat(look): tinte de escena global y sombra suave`.

### Task 2: Definiciones de rig compartidas y pintura del elenco

**Files:**
- Create: `tools/art/dump_rigs.gd` (SceneTree script). Escribe `tools/art/rigs.json` así:
  - un objeto por id de `CharacterDefs.CAST_IDS`;
  - cada objeto lleva sus `parts` con `{name, tex (archivo), pos:[x,y], rot, mirror, parent, kind}`;
  - `kind` vale `"face"` para `ojo_*`, `boca` y `ceja_*`;
  - también lleva el `offset` de cada textura.
- Create: `tools/art/paint_cast.py`, copiado de la prueba con estos cambios:
  - lee `rigs.json` en lugar de `OFFSETS`/`RIGS` a mano;
  - resuelve los `parent`, componiendo la transformación de `cabeza` con la de su hijo;
  - los prompts quedan en `PROMPTS = {id: str}`, con los de la prueba para pipa, oso y perro y uno nuevo para gato.
- Create: `tools/tests/test_paint_cast.py`.
- Create: `art/cast/{pipa,oso,perro}_*.png`, copiados de la prueba, y `art/cast/gato_*.png`, nuevos.
- Modify: `pytest.ini`. Nada si `tools/art` ya está en `pythonpath`, que es lo que pasa hoy.

**Interfaces:**
- Produce:
  - `rigs.json`;
  - `paint_cast.fwd(pos, rot, mirror, off) -> tuple[6]` y `paint_cast.inv(*coefs) -> tuple[6]`;
  - `paint_cast.build(name) -> ((W, H), layers)`.
- Los usan las Tasks 5 y 6. Para volver a pintar se corre `dump_rigs.gd` y después `paint_cast.py <id>`.

- [ ] **Step 1: Tests que fallan.**
  - `test_affine_roundtrip`: `inv(*fwd((10,-20), 0.3, True, (-50,-60)))` aplicado a `fwd` devuelve la identidad, con tolerancia de 1e-9.
  - `test_build_uses_rig_json`: con un `rigs.json` mínimo en `tmp_path` (una pieza de 10×10 en pos (0,0)), `build` devuelve un lienzo de `(10+2*PAD, 10+2*PAD)`.
  - `test_head_children_compose_parent`: un ojo con `parent: "cabeza"` y `pos` relativa termina en `pos_cabeza + pos_ojo`.
- [ ] **Step 2: Correr** pytest → FAIL (no existe el módulo).
- [ ] **Step 3: Implementar.**
  - Crear `dump_rigs.gd` y `paint_cast.py`.
  - Generar `rigs.json` con `"$G" --headless -s tools/art/dump_rigs.gd`.
- [ ] **Step 4: Correr** pytest → PASS.
- [ ] **Step 5: Pintar el gato.**
  - Comando: `paint_cast.py gato --nostroke --noise 0.25 --denoise 0.75 --strength 0.75 --tag _final --face 41 --write`.
  - Mirar `build/paint_cast/gato_painted_final.png`. Tiene que ser un gato redondo de peluche, parado, sin cejas ni ojos pintados en la cabeza. Si no, probar otra seed y anotarla en el comando final.
  - Copiar a `art/cast/` los 12 PNG del elenco de la prueba.
- [ ] **Step 5b: Ojos y bocas más suaves.**
  - En `art/cast/shared/{ojo_*,boca_*,ceja}.svg` y `art/cast/pipa_pico_*.svg`, el contorno pasa a `stroke="#5A3A2E"` con `stroke-width` de 4 como máximo.
  - Los viewBox no cambian, así que `test_offsets_match_svg_viewbox` sigue valiendo.
- [ ] **Step 6: Verificar.**
  - Captura de la granja p1 con `Capture.tscn`: Tati pintada, con ojos vectoriales sobre una cara limpia.
  - Suite GUT → PASS.
- [ ] **Step 7: Commit** `feat(art): elenco pintado en acuarela y rigs.json compartido`.

### Task 3: Piezas que se doblan y resortes

**Files:**
- Create: `src/cast/Spring.gd`.
- Create: `src/cast/BendPart.gd`.
- Create: `art/shaders/bend.gdshader` (include + vértice).
- Modify: `src/cast/CharacterDefs.gd`.
  - Una pieza puede llevar `"follow": float` (ganancia del resorte) y `"sway": float` (amplitud en radianes).
  - Las orejas del elenco llevan `follow 1.0, sway 0.03`.
  - Las alas de Pipa llevan `follow 0.6, sway 0.02`.
- Modify: `src/cast/CharacterRig.gd`.
  - `_build_part` crea un `BendPart` cuando la pieza tiene `follow` o `sway`.
  - Los ojos y la boca siguen siendo `Sprite2D`.
  - En `_process` hace lo siguiente:
    1. calcula la velocidad horizontal global del rig;
    2. para cada `BendPart` hace `spring.step(-vel_x * follow * 0.0006, delta)`;
    3. limita el resultado con `clamp` a ±0.35 rad;
    4. lo pone en `bend`.
- Test: `test/unit/test_bend.gd`.

**Interfaces:**
- **`class_name Spring extends RefCounted`:**
  - variables `stiffness := 60.0`, `damping := 9.0`, `value := 0.0`, `velocity := 0.0`;
  - `func step(target: float, dt: float) -> float`, semi-implícito: `velocity += (stiffness*(target-value) - damping*velocity)*dt; value += velocity*dt`.
- **`class_name BendPart extends MeshInstance2D`:**
  - `func setup(tex: Texture2D, offset: Vector2) -> void` arma una grilla de 4×8 cuadrados que cubre `Rect2(offset, tex.get_size())`, con UV de 0 a 1;
  - `var bend: float` (setter → `material.set_shader_parameter("bend", v)`);
  - `var sway: float`;
  - `var phase: float`;
  - material propio por instancia, con `reach` = la distancia máxima de los vértices al origen.
- **`bend.gdshader`, vértice:** `float t = clamp(length(VERTEX)/reach, 0.0, 1.0); float a = (bend + sway*sin(TIME*1.3 + phase)) * t*t; VERTEX = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX;`. El fragmento es igual al de `painted`.
- **`CharacterRig`:**
  - `func bend_parts() -> Array[BendPart]`;
  - `get_part()` sigue devolviendo `Node2D`.

- [ ] **Step 1: Tests que fallan.**
  - `test_spring_converges`: `step(1.0, 1/60)` 180 veces deja `value` en 1 ± 0.01.
  - `test_spring_overshoots_a_little`: el máximo durante esos pasos queda entre 1.02 y 1.3.
  - `test_bend_part_mesh_covers_texture`: con una textura de 100×200 y offset (-50,-200), el AABB de la malla es `Rect2(-50,-200,100,200)`.
  - `test_ears_are_bend_parts`: un rig `oso` tiene `oreja_izq is BendPart` y `ojo_izq is Sprite2D`.
  - `test_moving_rig_bends_ears_then_settles`:
    - mover el rig +400 px en 0.2 s;
    - a mitad del movimiento, `abs(oreja_izq.bend) > 0.02`;
    - 2 s después de parar, `abs(bend) < 0.005`.
  - `test_calm_mode_no_bend`: con `Motion.reduced = true`, el mismo movimiento deja `bend == 0` y el parámetro `sway` del material en 0.
- [ ] **Step 2: Correr** `-gselect=test_bend` → FAIL.
- [ ] **Step 3: Implementar** según Interfaces.
- [ ] **Step 4: Correr** toda la suite → PASS. `test_painted_look` tiene que aceptar `BendPart` cuyo shader sea `bend.gdshader`. Ajustar ese test: el material es `PAINTED` o `BEND`.
- [ ] **Step 5: Verificar** con un video corto de p6 (`--write-movie`). Las orejas de Bubu y Fido acompañan al caminar, sin cortes en el borde de la pieza.
- [ ] **Step 6: Commit** `feat(rig): orejas y alas que se doblan con resortes`.

### Task 4: Anticipación, rebote y respiración desfasada

**Files:**
- Modify: `src/cast/CharacterRig.gd`.
  - Agrega un nodo `_squash: Node2D` entre `self` y `_root`, con pivote en los pies (0,0).
  - `func squash(amount: float, secs: float) -> Tween`: escala a `(1+amount, 1-amount)` en `secs*0.35` y vuelve a `(1,1)` en `secs*0.65` con `TRANS_BACK`/`EASE_OUT`. Con `Motion` apagado devuelve `null`, sin tocar nada.
  - La respiración arranca con un retraso de `_rng.randf() * BREATH_SECONDS`.
  - `_exit_tree` y `_apply_state` dejan `_squash.scale = Vector2.ONE`.
- Modify: `src/anim/Actions.gd`.
  - En `_jump`, `squash(0.12, 0.18)` antes de subir y `squash(0.16, 0.3)` al tocar el piso.
  - Agrega `static func _squash(owner: Node, actor: Node, amount: float, secs: float) -> Tween`:
    - si es un rig, usa `rig.squash`;
    - si es un `Tappable`, escala su `_art` con `pivot_offset = Vector2(size.x/2, size.y)`;
    - si es otra cosa, devuelve `null`.
- Modify: `src/anim/ActionsExtra.gd`.
  - `_bounce` usa `_squash(0.1, 0.25)` en cada toque del piso.
  - `_scared` hace un estirón vertical (`_squash(-0.08, 0.3)`).
  - `_fly_to` hace `_squash(0.12, 0.3)` al llegar, salvo que `dest.y` esté por arriba de 0.6 de la página (sigue en el aire).
- Test: `test/unit/test_actions.gd`, `test/unit/test_cast.gd`.

**Interfaces:**
- Consume `CharacterRig.squash(amount, secs) -> Tween`.
- Produce `Actions._squash(owner, actor, amount, secs) -> Tween`.

- [ ] **Step 1: Tests que fallan.**
  - `test_jump_squashes_before_rising`: 0.05 s después de un `jump`, `rig._squash.scale.y < 1`.
  - `test_squash_returns_to_one`: 0.5 s después de `squash(0.2, 0.3)`, `scale == Vector2.ONE` con tolerancia de 0.01.
  - `test_calm_jump_no_squash`: con `Motion.reduced`, `_squash.scale == Vector2.ONE` durante todo el salto.
  - `test_state_change_resets_squash`: `squash(0.2, 1.0)` y enseguida `set_state(&"idle")` dejan la escala en uno.
  - `test_breath_phase_differs`: dos rigs con seeds distintas (`_rng.seed`) tienen distinto retraso inicial.
- [ ] **Step 2: Correr** → FAIL.
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Correr** toda la suite → PASS.
- [ ] **Step 5: Commit** `feat(anim): anticipación y rebote al saltar, botar y aterrizar`.

### Task 5: Las criaturas pasan a ser rigs

**Files:**
- Create: `tools/art/creatures.py`. Escribe los SVG guía de cada pieza en `art/cast/<id>_<pieza>.svg`, con colores planos y sin texto, en la misma escala que el elenco (unos 780 px de alto, con origen en los pies). Las piezas son:

  | Criatura | Piezas |
  |---|---|
  | `mama_ptera` | cuerpo, cabeza, ala (×2 espejada) |
  | `ptera_bebe` | cuerpo, cabeza, ala (×2) |
  | `rex` | cuerpo, cabeza, brazo (×2), cola, pata (×2) |
  | `brachi` | cuerpo, cuello_cabeza, cola, pata (×2) |
  | `tina` | según el dibujo de `placeholders.tina()`: cuerpo, cabeza y el apéndice que tenga, que va como `follow` |
  | `coco` (pato) | cuerpo, cabeza, ala (×2), pata (×2) |
  | `kiko` (gallo) | cuerpo, cabeza, ala (×2), pata (×2), cola |

  Los colores son los de `placeholders.py`.
- Modify: `src/cast/CharacterDefs.gd`.
  - `OFFSETS` y `CAST_IDS` suman `mama_ptera`, `ptera_bebe`, `rex`, `brachi`, `tina`, `coco` y `kiko`.
  - Cada id tiene su `static func _<id>() -> Dictionary`.
  - Las alas se llaman `brazo_izq`/`brazo_der`, así `_fly_to` y `wave` andan sin cambios.
  - Las colas, las orejas y `cuello_cabeza` llevan `follow`.
  - Los ojos y la boca usan las texturas compartidas.
  - `shadow` es 0 en los que vuelan (mama_ptera).
- Modify: `tools/content/dino.py` y `granja.py`.
  - `TINA = "tina"`.
  - Los personajes `"art/brachi.svg"` → `"brachi"` y `"art/coco.svg"` → `"coco"`.
  - En los tocables, `art` pasa de `"art/rex.svg"` a `"cast:rex"`, y lo mismo para `mama_ptera`, `ptera_bebe`, `brachi` y `kiko`.
  - Los ids de los tocables no cambian. Regenerar los `story.json`.
- Modify: `src/ui/Tappable.gd`. Para rigs en tocables, la escala sale de `def.get("rig_h", 780.0)`, no del 780 fijo.
- Modify: `schema/story.schema.json`. Agrega `rig_h` (número opcional) y `floating` (booleano opcional) en personajes y tocables.
- Test: `test/unit/test_cast.gd` (`test_offsets_match_svg_viewbox` ya cubre los SVG nuevos si recorre `CAST_IDS`; si no, hacer que lo haga) y `test/unit/test_dino_content.gd`.

- [ ] **Step 1: Tests que fallan.**
  - `test_creatures_build`: cada id nuevo arma un `CharacterRig` con `cuerpo`, `ojo_izq` y `boca`, y sin errores.
  - `test_winged_creatures_have_wings`: `mama_ptera`, `ptera_bebe`, `coco` y `kiko` tienen `brazo_izq` y `brazo_der`.
  - `test_every_cue_actor_exists`, en contenido: para cada página de dino y granja, cada `actor`/`target` de los cues está en `PageView.actors()`. Si este test ya existe, que cubra los ids nuevos.
- [ ] **Step 2: Correr** → FAIL.
- [ ] **Step 3: Implementar.**
  - Correr `creatures.py`.
  - Escribir las defs.
  - Volver a correr `dump_rigs.gd`.
  - Regenerar las historias.
- [ ] **Step 4: Correr** GUT y pytest (`test_validate`) → PASS.
- [ ] **Step 5: Verificar** con capturas de a4, p6 y granja p1. Las criaturas son vectores provisorios pero ya están armadas por piezas; mamá Ptera aletea en `fly_to`.
- [ ] **Step 6: Commit** `feat(cast): criaturas armadas por piezas (rex, brachi, tina, pteras, coco, kiko)`.

### Task 6: Pintar las criaturas

**Files:**
- Modify: `tools/art/paint_cast.py`. Suma en `PROMPTS` las 7 criaturas, en estilo "cute round chubby … like a soft plush toy for toddlers". Mamá Ptera lleva el prompt de la prueba, adaptado a "front view, wings spread".
- Create: `art/cast/<criatura>_*.png`.
- Create: `tools/art/picks.json`, con `{"cast": {id: {"seed": n, "denoise": d}}}`.

- [ ] **Step 1: Pintar cada criatura** con la receta del elenco y seeds 3, 7 y 11. Armar una hoja de contacto en `build/paint_cast/sheet_criaturas.jpg`.
- [ ] **Step 2: Elegir** cada una con este criterio:
  - la forma coincide con la guía;
  - no tiene ojos pintados en la cabeza;
  - parece un peluche y no un dinosaurio realista.

  Anotar la elección en `picks.json` y escribir con `--write`.
- [ ] **Step 3: Verificar.**
  - Capturas de a4, p6, s6 y granja p1: las criaturas se ven pintadas y sin costuras visibles entre piezas en reposo.
  - Video de p6: el aleteo de mamá Ptera.
- [ ] **Step 4: Commit** `feat(art): criaturas pintadas en acuarela`.

### Task 7: Pintar los objetos y el guardián de "nada provisorio"

**Files:**
- Modify: `tools/art/paint_props.py`, copiado de la prueba con estos cambios:
  - `PROPS` cubre todos los `art` de tocables que no son `cast:`: puerta_verde, huella_dorada, huellas, helecho, burbuja, pez, cascada, piedra, arcoiris, arbol_canta, arbol_plaza, montana, mariposa, nube, semilla, luna, granero, molino, y huevo y nido, que ya están;
  - también las tarjetas de decisión `op_*` (rio, bosque, piedras, brachi, rex, solos), a 1216×832 y con fondo pintado, sin rembg;
  - `--pick` escribe en `picks.json["props"]`;
  - rembg pasa a hacerse adentro, con `rembg.remove(session=new_session("isnet-general-use"))`, en lugar del script suelto de `$TEMP`;
  - se borra `cut_out()`.
- Create: `stories/*/art/<prop>.png`, que reemplazan a los provisorios.
- Create: `tools/tests/test_art_complete.py`.

- [ ] **Step 1: Test que falla.**
  - `test_every_story_art_is_painted`: para cada `art` de tocables, personajes y tarjetas de `stories/*/story.json` que no sea `cast:` ni `bg_*`, la clave existe en `picks.json["props"]` y el `.png` existe.
  - `test_pngs_within_size`: todo PNG nuevo tiene lado ≤ 1024.
- [ ] **Step 2: Correr** pytest → FAIL. Esperado: faltan unos 22.
- [ ] **Step 3: Pintar** con 3 seeds cada uno y una hoja de contacto por tanda.
  - Criterio: acuarela, sin texto, sin cortar, sin paisaje, que se lea a primera vista.
  - Los arcoíris, nubes y cascadas tienen que quedar con bordes suaves, no recortados.
- [ ] **Step 4: Correr** pytest → PASS. GUT → PASS.
- [ ] **Step 5: Verificar** con la hoja de capturas de las 16 páginas de dino a t = 0.5 y 0.9: no queda ningún cartel con nombre ni ningún dibujo vectorial provisorio.
- [ ] **Step 6: Commit** `feat(art): objetos y tarjetas pintados en acuarela`.

### Task 8: Piso por fondo y armado de cada página

**Files:**
- Modify: `tools/content/dino.py` y `granja.py`.
  - Agrega `GROUND = {"art/bg_plaza.svg": (0.86, 0.98), ...}`, uno por fondo. El rango del piso se mide mirando el fondo; para `bg_cascada` arranca en 0.72.
  - Se escribe en `story.json["ground"]`.
  - Cada página cambia `x`/`y`/`scale`/`text_position` para que los pies de quienes están en el piso queden en el rango. El patrón es el de p6 en la prueba: pipa (0.27, 0.95, 0.5), fido (0.41, 0.95, 0.43), bubu (0.12, 0.95, 0.47) y `text_position: "top"`.
- Modify: `schema/story.schema.json`. Agrega `ground`: un objeto de fondo → `[min, max]`.
- Modify: `test/unit/test_dino_content.gd`.

- [ ] **Step 1: Test que falla.**
  - `test_characters_stand_on_ground`: para cada página y cada personaje (y cada tocable `cast:`), la `y` de los pies está en `ground[background]`, salvo los que tienen `floating: true`.
  - Los pies de un tocable se calculan como `y + size/2/page_h`, con `page_h = 1080`.
- [ ] **Step 2: Correr** → FAIL, con la lista de páginas que flotan.
- [ ] **Step 3: Acomodar** página por página en `dino.py`/`granja.py`. Después de cada tanda de 4 páginas, regenerar y sacar capturas a 6 tiempos.
- [ ] **Step 4: Correr** GUT y pytest → PASS.
- [ ] **Step 5: Verificar** que en las capturas de las 18 páginas nadie flota y el texto no tapa caras.
- [ ] **Step 6: Commit** `feat(dino): personajes apoyados en el piso de cada fondo`. Si hace falta, separarlo en 2 o 3 commits por tandas.

### Task 9: Ambiente leve en los fondos

**Files:**
- Create: `art/shaders/ambient.gdshader`. Funciona sobre el `TextureRect` del fondo con `uniform sampler2D mask`:
  - el canal R es agua: desplazamiento de UV de 2 px como máximo, a 0.4 Hz, más un brillo de +6 %;
  - el canal G es pasto: desplazamiento horizontal de 1.5 px como máximo, que crece hacia arriba de la máscara.
- Create: `tools/art/ambient_masks.py`. Escribe `stories/dino/art/<bg>_amb.png` con polígonos por fondo, definidos en el script, para `bg_rio`, `bg_cascada`, `bg_valle` y `bg_bosque`.
- Modify: `src/ui/PageView.gd`. Si existe `<bg>_amb.png`, pone el material del ambiente en el fondo.
- Test: `test/unit/test_painted_look.gd`.

- [ ] **Step 1: Tests que fallan.**
  - `test_ambient_only_with_mask`: un fondo con máscara tiene `ShaderMaterial` con `ambient.gdshader`; uno sin máscara no tiene material.
  - `test_ambient_off_in_calm`: con `Motion.reduced`, el parámetro `strength` vale 0.
- [ ] **Step 2: Correr** → FAIL.
- [ ] **Step 3: Implementar** y generar las máscaras.
- [ ] **Step 4: Correr** la suite → PASS.
- [ ] **Step 5: Verificar** con un video de 5 s de a3 (río) y la página de la cascada: el agua brilla y se mueve apenas, y los bordes no tiemblan.
- [ ] **Step 6: Commit** `feat(look): agua y pasto con movimiento suave`.

### Task 10: Pasada final y videos para Luis

- [ ] **Step 1:** Suite GUT completa y pytest completo → PASS. Guardar la salida para mostrarla.
- [ ] **Step 2:** Grabar el recorrido completo de dino y la granja con Movie Maker. Armar `D:\AI\shots\dino_cuento_pintado.mp4` y `D:\AI\shots\granja_pintado.mp4` con la voz.
- [ ] **Step 3:** Revisar los videos cuadro por cuadro a 1 fps. Buscar cosas flotando, piezas con costuras, carteles, un tinte raro o texto que tape. Corregir lo que aparezca y volver a grabar.
- [ ] **Step 4:** Exportar un APK de debug y medir su peso contra el de `feat/calidad-estudio`. Avisar si crece más de 30 MB.
- [ ] **Step 5:** Abrir los videos para Luis. El merge a `feat/calidad-estudio` se hace solo con su visto bueno (skill finishing-a-development-branch).
