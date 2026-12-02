class_name ActionsExtra
extends RefCounted
## Vocabulario completo de los cues (etapa 2): girar, señalar, abrazar, volar,
## asustarse, festejar, asentir, negar, saludar, mover, rebotar, crecer,
## achicarse, brillar, tambalear, romper el cascarón y abrir.
## La entrada única es `Actions.run`, que delega acá lo que no es de la etapa 1.
## Cada acción devuelve un Tween creado con `owner`; en modo calma (Motion.reduced)
## salta al estado final con un fundido corto, sin saltos, rebotes ni temblores.

const GLOW_NAME := "Glow"
const GLOW_COLOR := Color(1.0, 0.94, 0.78)
const GLOW_ALPHA := 0.55
const GLOW_ALPHA_LOW := 0.35
const GLOW_CALM_ALPHA := 0.45
const GLOW_BREATH_SECONDS := 1.6
const GLOW_TEX_SIZE := 256
## Distancia entre centros al abrazar, en fracción del ancho de la página.
const HUG_GAP := 0.06
## Temblor: px de pantalla y vaivenes por segundo (≤ 6 px, ≤ 6 Hz).
const SHAKE_PX := 4.0
const SHAKE_HZ := 5.0
const SCARED_SECONDS := 0.6
const WOBBLE_RAD := 0.08
## Aleteos por segundo al volar, y cuánto se abren las alas (rad).
const FLAP_HZ := 3.0
const FLAP_RAD := 0.8
const NOD_PX := 14.0
const SHAKE_HEAD_RAD := 0.08
const SHAKE_HEAD_PX := 6.0
const OPEN_SCALE_X := 0.25
## Altura del dibujo de un rig (unidades del rig): el aura se centra en el cuerpo.
const RIG_HEIGHT := 780.0

static var _glow_tex: Texture2D


static func run(owner: Node, actor: Node, act: Dictionary, page_size: Vector2, actors: Dictionary) -> Tween:
	match String(act.get("action", "")):
		"turn":
			return _turn(owner, actor)
		"point_at":
			return _point_at(owner, actor, act, actors)
		"hug":
			return _hug(owner, actor, act, page_size, actors)
		"fly_to":
			return _fly_to(owner, actor, act, page_size)
		"scared":
			return _scared(owner, actor)
		"celebrate":
			return _hold_state(owner, actor, &"bailar", Actions._secs(act, 1.2))
		"nod":
			return _nod(owner, actor)
		"shake_head":
			return _shake_head(owner, actor)
		"wave":
			return _hold_state(owner, actor, &"saludar", 1.0)
		"move_to":
			return Actions._move(owner, actor, Actions._dest(actor, act, page_size), Actions._secs(act, 1.0))
		"bounce":
			return _bounce(owner, actor, act)
		"grow":
			return _scale_to(owner, actor, act, 1.25)
		"shrink":
			return _scale_to(owner, actor, act, 0.8)
		"glow":
			return _glow(owner, actor, act)
		"wobble":
			return _wobble(owner, actor, Actions._secs(act, 1.2), 3, false)
		"hatch":
			return _wobble(owner, actor, Actions._secs(act, 1.0), 4, true)
		"open":
			return _open(owner, actor, act)
	return Actions._nothing(owner)


# --- Cuerpo -------------------------------------------------------------------

## Da vuelta al actor (escala x × -1) con un giro corto.
static func _turn(owner: Node, actor: Node) -> Tween:
	Actions._center_pivot(actor)
	var target := Actions._rest_scale(actor) * Vector2(-1.0, 1.0)
	Actions._set_rest_scale(actor, target)
	var t := owner.create_tween()
	if Motion.reduced:
		actor.set("scale", target)
		t.tween_interval(0.0)
		return t
	t.tween_property(actor, "scale:x", target.x, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return t


## Escala hacia `scale` (relativa al tamaño original), sin perder el lado al que mira.
static func _scale_to(owner: Node, actor: Node, act: Dictionary, fallback: float) -> Tween:
	var f := maxf(float(act.get("scale", fallback)), 0.01)
	var base := Actions._base_scale(actor)
	var side := signf(Actions._rest_scale(actor).x)
	var target := Vector2(absf(base.x) * (side if side != 0.0 else 1.0), base.y) * f
	Actions._set_rest_scale(actor, target)
	Actions._center_pivot(actor)
	var t := owner.create_tween()
	if Motion.reduced:
		t.tween_property(actor, "scale", target, Actions.FADE).set_trans(Tween.TRANS_SINE)
		return t
	t.tween_property(actor, "scale", target, Actions._secs(act, 0.5)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return t


## Puerta: se cierra en x hasta 0.25 con la bisagra en el borde izquierdo.
static func _open(owner: Node, actor: Node, act: Dictionary) -> Tween:
	var rest := Actions._rest_scale(actor)
	var target := Vector2(rest.x * OPEN_SCALE_X, rest.y)
	Actions._set_rest_scale(actor, target)
	if actor is Control:
		var c := actor as Control
		_move_pivot_keeping_place(c, Vector2(0.0, c.size.y / 2.0))
	var t := owner.create_tween()
	var secs: float = Actions.FADE if Motion.reduced else Actions._secs(act, 0.6)
	t.tween_property(actor, "scale:x", target.x, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return t


## Cambia el pivote de un Control sin que se corra en pantalla.
static func _move_pivot_keeping_place(c: Control, pivot: Vector2) -> void:
	var before := c.get_transform() * Vector2.ZERO
	c.pivot_offset = pivot
	c.position += before - c.get_transform() * Vector2.ZERO


## Balanceo de rotación alrededor del reposo, `swings` vaivenes completos.
## `hatch`: además se infla a 1.1 y se asienta en 1 con un rebote chico.
static func _wobble(owner: Node, actor: Node, secs: float, swings: int, hatch: bool) -> Tween:
	var t := owner.create_tween()
	if Motion.reduced:
		t.tween_interval(0.0)
		return t
	Actions._center_pivot(actor)
	var r0 := Actions._rest_rotation(actor)
	var s0 := Actions._rest_scale(actor)
	var step := func(k: float) -> void:
		actor.set("rotation", r0 + WOBBLE_RAD * sin(k * swings * TAU))
		if hatch:
			var grow: float
			if k < 0.6:
				grow = 0.1 * sin(PI * 0.5 * k / 0.6)
			else:
				grow = Tween.interpolate_value(0.1, -0.1, (k - 0.6) / 0.4, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT)
			actor.set("scale", s0 * (1.0 + grow))
	t.tween_method(step, 0.0, 1.0, secs)
	t.tween_callback(func() -> void:
		actor.set("rotation", r0)
		if hatch:
			actor.set("scale", s0))
	return t


static func _bounce(owner: Node, actor: Node, act: Dictionary) -> Tween:
	if Motion.reduced:
		return Actions._nothing(owner)
	var secs := Actions._secs(act, 0.7)
	# Cada rebote ocupa su parte del tiempo y se aplasta al tocar el piso.
	return Actions._hops(owner, actor, [24.0, 14.0], secs / 2.0 / 1.45, 0.1)


## Aura cálida detrás del actor: aparece y respira despacio (en calma, fija).
static func _glow(owner: Node, actor: Node, act: Dictionary) -> Tween:
	var glow := actor.get_node_or_null(GLOW_NAME) as Sprite2D
	if glow == null:
		glow = _make_glow(actor)
	if glow.has_meta(&"breath"):
		var old: Tween = glow.get_meta(&"breath")
		if old != null and old.is_valid():
			old.kill()
		glow.remove_meta(&"breath")
	var t := owner.create_tween()
	if Motion.reduced:
		t.tween_property(glow, "modulate:a", GLOW_CALM_ALPHA, Actions.FADE).set_trans(Tween.TRANS_SINE)
		return t
	t.tween_property(glow, "modulate:a", GLOW_ALPHA, Actions._secs(act, 1.0)).set_trans(Tween.TRANS_SINE)
	# La respiración es del aura (muere con ella), no del guion: así el guion
	# termina y el aura sigue viva mientras dure la página.
	t.tween_callback(func() -> void:
		if not is_instance_valid(glow) or not glow.is_inside_tree():
			return
		var breath := glow.create_tween().set_loops()
		breath.tween_property(glow, "modulate:a", GLOW_ALPHA_LOW, GLOW_BREATH_SECONDS).set_trans(Tween.TRANS_SINE)
		breath.tween_property(glow, "modulate:a", GLOW_ALPHA, GLOW_BREATH_SECONDS).set_trans(Tween.TRANS_SINE)
		glow.set_meta(&"breath", breath))
	return t


static func _make_glow(actor: Node) -> Sprite2D:
	var glow := Sprite2D.new()
	glow.name = GLOW_NAME
	glow.texture = _glow_texture()
	glow.show_behind_parent = true
	glow.modulate = Color(1, 1, 1, 0)
	var diameter := 200.0
	if actor is Control:
		var c := actor as Control
		glow.position = c.size / 2.0
		diameter = maxf(c.size.x, c.size.y) * 1.5
	elif actor is CharacterRig:
		glow.position = Vector2(0.0, -RIG_HEIGHT / 2.0)
		diameter = RIG_HEIGHT * 1.3
	elif actor is Sprite2D and (actor as Sprite2D).texture != null:
		var size := (actor as Sprite2D).texture.get_size()
		diameter = maxf(size.x, size.y) * 1.5
	glow.scale = Vector2.ONE * diameter / float(GLOW_TEX_SIZE)
	actor.add_child(glow)
	actor.move_child(glow, 0)  # detrás de los hermanos (el dibujo) también
	return glow


static func _glow_texture() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([
			GLOW_COLOR, Color(GLOW_COLOR, 0.45), Color(GLOW_COLOR, 0.0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = GLOW_TEX_SIZE
		tex.height = GLOW_TEX_SIZE
		_glow_tex = tex
	return _glow_tex


# --- Personajes -----------------------------------------------------------------

static func _point_at(owner: Node, actor: Node, act: Dictionary, actors: Dictionary) -> Tween:
	var rig := Actions._rig_of(actor)
	var target: Node = actors.get(String(act.get("target", "")))
	if rig != null and target != null and rig.is_inside_tree() and target.is_inside_tree():
		rig.point_at(Actions._center_global(target))
	return Actions._nothing(owner)


## Camina hasta quedar al lado del target (del lado de donde viene) y se pone contento.
static func _hug(owner: Node, actor: Node, act: Dictionary, page_size: Vector2, actors: Dictionary) -> Tween:
	var target: Node = actors.get(String(act.get("target", "")))
	if target == null or not (target is CanvasItem) or not (actor.get_parent() is CanvasItem):
		return Actions._nothing(owner)
	var to_parent := (actor.get_parent() as CanvasItem).get_global_transform().affine_inverse()
	var there: Vector2 = to_parent * Actions._center_global(target)
	var here: Vector2 = to_parent * Actions._center_global(actor)
	var side := -1.0 if here.x <= there.x else 1.0
	var walk := {"action": "walk_to", "x": (there.x + side * HUG_GAP * page_size.x) / page_size.x}
	if act.has("time"):
		walk["time"] = act["time"]
	var t := Actions._walk_to(owner, actor, walk, page_size)
	var rig := Actions._rig_of(actor)
	if rig != null:
		t.tween_callback(rig.set_state.bind(&"contento"))
	return t


## Vuela en un arco suave hasta (x, y); un rig aletea con los brazos (alas).
static func _fly_to(owner: Node, actor: Node, act: Dictionary, page_size: Vector2) -> Tween:
	var secs := Actions._secs(act, 1.2)
	var dest := Actions._dest(actor, act, page_size)
	if Motion.reduced:
		return Actions._move(owner, actor, dest, secs)
	var from := Actions._pos(actor)
	var arc := clampf(from.distance_to(dest) * 0.25, 40.0, page_size.y * 0.2)
	var rig := Actions._rig_of(actor)
	var wings: Array[Node2D] = []
	var wings_rest: Array[float] = []
	# El ala izquierda sube girando a +, la derecha a - (como saludar).
	var wings_dir: Array[float] = []
	if rig != null:
		rig.set_state(&"idle")  # sin pasos de caminar en el aire
		for arm_name in ["brazo_izq", "brazo_der"]:
			var arm := rig.get_part(arm_name)
			if arm:
				wings.append(arm)
				wings_rest.append(arm.rotation)
				wings_dir.append(1.0 if arm_name == "brazo_izq" else -1.0)
	# Aleteos enteros, para que llegue con las alas plegadas.
	var flaps := maxf(1.0, roundf(secs * FLAP_HZ))
	var step := func(k: float) -> void:
		var e := (1.0 - cos(PI * k)) / 2.0
		actor.set("position", from.lerp(dest, e) + Vector2(0.0, -arc * sin(PI * e)))
		var open := FLAP_RAD * (1.0 - cos(k * flaps * TAU)) / 2.0
		for i in wings.size():
			wings[i].rotation = wings_rest[i] + wings_dir[i] * open
	var t := owner.create_tween()
	t.tween_method(step, 0.0, 1.0, secs)
	var lands := dest.y > page_size.y * 0.6
	t.tween_callback(func() -> void:
		actor.set("position", dest)
		if lands and is_instance_valid(owner):
			Actions._squash(owner, actor, 0.12, 0.3)  # aterriza en el piso
		if rig != null and is_instance_valid(rig):
			rig.rest_arms()
			# Vuela en idle: si alguien le pidió otra cara en el aire, la deja.
			_back_from(rig, &"idle", &"idle"))
	return t


## `esperar` y un temblor chico; después vuelve a la cara que tenía.
static func _scared(owner: Node, actor: Node) -> Tween:
	var rig := Actions._rig_of(actor)
	var before: StringName = rig.state if rig != null else &"idle"
	if before == &"esperar":
		before = &"idle"
	if rig != null:
		rig.set_state(&"esperar")
	var t := owner.create_tween()
	if Motion.reduced:
		t.tween_interval(SCARED_SECONDS)
	else:
		Actions._squash(owner, actor, -0.08, 0.35)  # se estira del susto
		var lift: Array = Actions._lift_of(actor)
		var node: Node = lift[0]
		var x0: float = Actions._pos(actor).x if node == actor else 0.0
		var amp: float = SHAKE_PX * float(lift[1])
		var cycles := int(roundf(SCARED_SECONDS * SHAKE_HZ))
		var quarter := SCARED_SECONDS / float(cycles) / 4.0
		for i in cycles:
			t.tween_property(node, "position:x", x0 + amp, quarter).set_trans(Tween.TRANS_SINE)
			t.tween_property(node, "position:x", x0 - amp, quarter * 2.0).set_trans(Tween.TRANS_SINE)
			t.tween_property(node, "position:x", x0, quarter).set_trans(Tween.TRANS_SINE)
	if rig != null:
		t.tween_callback(_back_from.bind(rig, &"esperar", before))
	return t


## Pone una cara `secs` segundos y vuelve a `idle` (si nadie la cambió mientras).
static func _hold_state(owner: Node, actor: Node, state: StringName, secs: float) -> Tween:
	var rig := Actions._rig_of(actor)
	if rig == null:
		return Actions._nothing(owner)
	rig.set_state(state)
	var t := owner.create_tween()
	t.tween_interval(secs)
	t.tween_callback(_back_from.bind(rig, state, &"idle"))
	return t


static func _back_from(rig: CharacterRig, state: StringName, to: StringName) -> void:
	if is_instance_valid(rig) and rig.state == state:
		rig.set_state(to)


# --- Cabeza -----------------------------------------------------------------------

const HEAD_HOME := &"act_home"
const HEAD_TWEEN := &"act_tween"


## Cabeza lista para moverse: corta el gesto anterior y la deja en su lugar.
static func _head(actor: Node) -> Node2D:
	var rig := Actions._rig_of(actor)
	if rig == null:
		return null
	var head := rig.get_part("cabeza")
	if head == null:
		return null
	reset_head(rig)
	if not head.has_meta(HEAD_HOME):
		head.set_meta(HEAD_HOME, [head.position, head.rotation])
	return head


## Deja la cabeza como estaba antes de asentir o negar (y corta el gesto).
static func reset_head(rig: CharacterRig) -> void:
	if rig == null:
		return
	var head := rig.get_part("cabeza")
	if head == null:
		return
	if head.has_meta(HEAD_TWEEN):
		var old: Tween = head.get_meta(HEAD_TWEEN)
		if old != null and old.is_valid():
			old.kill()
		head.remove_meta(HEAD_TWEEN)
	if head.has_meta(HEAD_HOME):
		var home: Array = head.get_meta(HEAD_HOME)
		head.position = home[0]
		head.rotation = home[1]
		head.remove_meta(HEAD_HOME)


static func _nod(owner: Node, actor: Node) -> Tween:
	var head := _head(actor)
	if head == null or Motion.reduced:
		return Actions._nothing(owner)
	var y0 := head.position.y
	var t := owner.create_tween()
	for i in 2:
		t.tween_property(head, "position:y", y0 + NOD_PX, 0.18).set_trans(Tween.TRANS_SINE)
		t.tween_property(head, "position:y", y0, 0.18).set_trans(Tween.TRANS_SINE)
	t.tween_callback(_head_done.bind(head))
	head.set_meta(HEAD_TWEEN, t)
	return t


static func _shake_head(owner: Node, actor: Node) -> Tween:
	var head := _head(actor)
	if head == null or Motion.reduced:
		return Actions._nothing(owner)
	var x0 := head.position.x
	var r0 := head.rotation
	var t := owner.create_tween()
	for i in 2:
		for side in [1.0, -1.0]:
			t.tween_property(head, "rotation", r0 + side * SHAKE_HEAD_RAD, 0.15).set_trans(Tween.TRANS_SINE)
			t.parallel().tween_property(head, "position:x", x0 + side * SHAKE_HEAD_PX, 0.15).set_trans(Tween.TRANS_SINE)
	t.tween_property(head, "rotation", r0, 0.15).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(head, "position:x", x0, 0.15).set_trans(Tween.TRANS_SINE)
	t.tween_callback(_head_done.bind(head))
	head.set_meta(HEAD_TWEEN, t)
	return t


static func _head_done(head: Node2D) -> void:
	if is_instance_valid(head):
		head.remove_meta(HEAD_TWEEN)
		head.remove_meta(HEAD_HOME)
