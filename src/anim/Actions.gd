class_name Actions
extends RefCounted
## Acciones base de los cues: caminar, saltar, mirar, cara, rodar, aparecer.
## Es la entrada única (`run`): el resto del vocabulario vive en ActionsExtra.
## Cada una devuelve un Tween creado con `owner` (muere con la página).
## En modo calma saltan al estado final con un fundido corto, sin saltos ni giros.

const JUMP_PX := 70.0
## Vueltas por cada 0.3 del ancho de la página que recorre al rodar.
const ROLL_TURNS := 2.0
const FADE := 0.35


## `act` es una acción del cue (schema `cue_action`). x, y son fracciones de `page_size`.
## `actors` mapea id -> nodo, para `target`.
static func run(owner: Node, actor: Node, act: Dictionary, page_size: Vector2, actors: Dictionary) -> Tween:
	match String(act.get("action", "")):
		"walk_to":
			return _walk_to(owner, actor, act, page_size)
		"jump":
			return _jump(owner, actor, act)
		"look_at":
			return _look_at(owner, actor, act, actors)
		"face":
			return _face(owner, actor, act)
		"roll_to":
			return _roll_to(owner, actor, act, page_size)
		"appear":
			return _appear(owner, actor, act)
		"disappear":
			return _disappear(owner, actor, act)
	return ActionsExtra.run(owner, actor, act, page_size, actors)


## Fija el reposo del que parten las acciones: la escala (la de la foto, que
## puede no ser la actual si la entrada de la página sigue en curso) y la rotación.
static func set_rest(actor: Node, rest_scale: Vector2) -> void:
	actor.set_meta(REST_SCALE, rest_scale)
	actor.set_meta(BASE_SCALE, rest_scale)
	actor.set_meta(REST_ROTATION, actor.get("rotation"))


## Deshace lo que las acciones dejan fuera de la foto del CueRunner (aura, saltos
## a medio camino en el dibujo de adentro, la cabeza asintiendo) y vuelve a fijar
## el reposo. Lo llama CueRunner al repetir, después de restaurar al actor.
static func reset(actor: Node, rest_scale: Vector2) -> void:
	set_rest(actor, rest_scale)
	var glow := actor.get_node_or_null(ActionsExtra.GLOW_NAME)
	if glow:
		actor.remove_child(glow)
		glow.queue_free()  # su respiración muere con ella
	var lift: Array = _lift_of(actor)
	if lift[0] != actor:
		(lift[0] as CanvasItem).set("position", Vector2.ZERO)
		(lift[0] as CanvasItem).set("scale", Vector2.ONE)
	ActionsExtra.reset_head(_rig_of(actor))


# --- Reposo -----------------------------------------------------------------
# Una acción nunca toma como reposo el valor de ese momento (otra acción puede
# estar a mitad de camino): lo lee de la meta del actor, que fija CueRunner en
# la foto (o la primera acción que lo toca) y actualizan las acciones que
# cambian el reposo (turn, grow, shrink, open, roll_to).

const REST_SCALE := &"rest_scale"
const BASE_SCALE := &"base_scale"
const REST_ROTATION := &"rest_rotation"


static func _rest_scale(actor: Node) -> Vector2:
	if not actor.has_meta(REST_SCALE):
		actor.set_meta(REST_SCALE, actor.get("scale"))
	return actor.get_meta(REST_SCALE)


static func _set_rest_scale(actor: Node, s: Vector2) -> void:
	if not actor.has_meta(BASE_SCALE):
		actor.set_meta(BASE_SCALE, _rest_scale(actor))
	actor.set_meta(REST_SCALE, s)


## El tamaño original (antes de crecer o achicarse), para que `grow` y `shrink`
## sean relativos a él y no se acumulen.
static func _base_scale(actor: Node) -> Vector2:
	if not actor.has_meta(BASE_SCALE):
		actor.set_meta(BASE_SCALE, _rest_scale(actor))
	return actor.get_meta(BASE_SCALE)


static func _rest_rotation(actor: Node) -> float:
	if not actor.has_meta(REST_ROTATION):
		actor.set_meta(REST_ROTATION, actor.get("rotation"))
	return actor.get_meta(REST_ROTATION)


## Lo que se mueve en un salto, rebote o temblor: la capa `script_lift()` del
## actor, que solo anima el guion (ni el rig con sus pasos y saltitos, ni el
## toque). Así el actor puede seguir caminando debajo sin que una acción pise a
## la otra, y la sombra queda en el piso. Devuelve [nodo, unidades locales por
## píxel de pantalla]; sin esa capa (un Sprite2D suelto), el actor mismo.
static func _lift_of(actor: Node) -> Array:
	var inner: CanvasItem = null
	var unit := 1.0
	if actor is CharacterRig:
		inner = (actor as CharacterRig).script_lift()
	elif actor is Tappable:
		inner = (actor as Tappable).script_lift()
		unit = (actor as Tappable).script_lift_unit()
	if inner == null:
		return [actor, 1.0]
	var s := _rest_scale(actor)
	return [inner, unit / maxf(absf(s.y), 0.01)]


## Saltitos verticales en el lugar (alturas en px de pantalla), cada uno de
## `hop_secs`. Mueve el dibujo de adentro y termina exacto donde empezó.
static func _hops(owner: Node, actor: Node, heights: Array, hop_secs: float, land_squash := 0.0) -> Tween:
	var layer := _squash_layer(actor) if land_squash != 0.0 else []
	var lift: Array = _lift_of(actor)
	var node: Node = lift[0]
	var unit: float = lift[1]
	var y0: float = _pos(actor).y if node == actor else 0.0
	var t := owner.create_tween()
	for h: float in heights:
		t.tween_property(node, "position:y", y0 - h * unit, hop_secs * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_property(node, "position:y", y0, hop_secs * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		if land_squash != 0.0:
			_squash_steps(t, layer[0], layer[1], land_squash, hop_secs * 0.45)
	return t


static func _nothing(owner: Node) -> Tween:
	var t := owner.create_tween()
	t.tween_interval(0.0)
	return t


## Posición de nodo que deja el punto (x, y) de la página donde dice el story.json:
## un Tappable se coloca por su centro (ver Tappable.place_in), el resto por su origen.
static func _dest(actor: Node, act: Dictionary, page_size: Vector2) -> Vector2:
	var here := _pos(actor)
	var p := Vector2(
		float(act["x"]) * page_size.x if act.has("x") else here.x,
		float(act["y"]) * page_size.y if act.has("y") else here.y)
	if actor is Control:
		var c := actor as Control
		if act.has("x"):
			p.x -= c.size.x / 2.0
		if act.has("y"):
			p.y -= c.size.y / 2.0
	return p


static func _pos(actor: Node) -> Vector2:
	if actor is Control:
		return (actor as Control).position
	return (actor as Node2D).position


static func _center_global(actor: Node) -> Vector2:
	if actor is Control:
		var c := actor as Control
		return c.get_global_rect().get_center()
	return (actor as Node2D).global_position


static func _rig_of(actor: Node) -> CharacterRig:
	if actor is CharacterRig:
		return actor as CharacterRig
	if actor is Tappable:
		return (actor as Tappable).rig
	return null


static func _walk_to(owner: Node, actor: Node, act: Dictionary, page_size: Vector2) -> Tween:
	var secs: float = _secs(act, 1.0)
	var dest := _dest(actor, act, page_size)
	# x e y a la vez (en diagonal, no en "L"); un rig, o un tocable con forma de
	# personaje (Fido), da pasos todo el camino y al llegar se queda quieto.
	var moving := _move(owner, actor, dest, secs)
	var rig := _rig_of(actor)
	if rig != null:
		rig.set_state(&"caminar")
		moving.tween_callback(ActionsExtra._back_from.bind(rig, &"caminar", &"idle"))
	return moving


static func _move(owner: Node, actor: Node, dest: Vector2, secs: float) -> Tween:
	var t := owner.create_tween()
	t.tween_property(actor, "position", dest, Motion.duration(secs)).set_trans(Tween.TRANS_SINE)
	return t


static func _jump(owner: Node, actor: Node, act: Dictionary) -> Tween:
	var t := owner.create_tween()
	if Motion.reduced:
		t.tween_interval(0.0)
		return t
	var secs: float = _secs(act, 0.6)
	# Sube (y se estira) la capa del guion: si el actor está caminando, sigue
	# caminando debajo, y la sombra queda en el piso.
	var lift: Array = _lift_of(actor)
	var node: Node = lift[0]
	var y0: float = _pos(actor).y if node == actor else 0.0
	# La capa vale 1 en reposo; sin capa, se estira el actor desde su reposo.
	var s0 := _rest_scale(actor) if node == actor else Vector2.ONE
	var squash: Node = node
	if node == actor:
		_center_pivot(actor)
	elif node is Control:
		var c := node as Control
		c.pivot_offset = Vector2(c.size.x / 2.0, c.size.y)  # se aplasta contra el piso
	var antic := secs * 0.15
	var up := secs * 0.35
	var down := secs * 0.35
	var land := secs * 0.15
	# Se agacha antes (anticipación), se estira al subir y se aplasta al caer.
	t.tween_property(squash, "scale", s0 * Vector2(1.1, 0.9), antic).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "position:y", y0 - JUMP_PX * float(lift[1]), up).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(squash, "scale", s0 * Vector2(0.94, 1.08), up).set_trans(Tween.TRANS_SINE)
	t.tween_property(node, "position:y", y0, down).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(squash, "scale", s0 * Vector2(1.0, 1.0), down).set_trans(Tween.TRANS_SINE)
	_squash_steps(t, squash, s0, 0.16, land)
	return t


## Aplasta (amount > 0) o estira (amount < 0) y vuelve al reposo con un rebote.
static func _squash_steps(t: Tween, node: Node, s0: Vector2, amount: float, secs: float) -> void:
	t.tween_property(node, "scale", s0 * Vector2(1.0 + amount, 1.0 - amount), secs * 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "scale", s0, secs * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## La capa que se aplasta contra el piso y su escala de reposo: la capa del
## guion (pivote en los pies) o, sin capa, el actor desde su reposo.
static func _squash_layer(actor: Node) -> Array:
	var node: Node = _lift_of(actor)[0]
	if node == actor:
		_center_pivot(actor)
		return [actor, _rest_scale(actor)]
	if node is Control:
		var c := node as Control
		c.pivot_offset = Vector2(c.size.x / 2.0, c.size.y)
	return [node, Vector2.ONE]


## Aplastón suelto (aterrizajes, sustos): un tween aparte, así no corre el
## tiempo de la acción que lo llama.
static func _squash(owner: Node, actor: Node, amount: float, secs: float) -> Tween:
	if Motion.reduced:
		return null
	var layer := _squash_layer(actor)
	var t := owner.create_tween()
	_squash_steps(t, layer[0], layer[1], amount, secs)
	return t


static func _look_at(owner: Node, actor: Node, act: Dictionary, actors: Dictionary) -> Tween:
	var rig := _rig_of(actor)
	var target: Node = actors.get(String(act.get("target", "")))
	if rig != null and target != null and rig.is_inside_tree() and target.is_inside_tree():
		rig.look_at_point(_center_global(target))
	return _nothing(owner)


static func _face(owner: Node, actor: Node, act: Dictionary) -> Tween:
	var rig := _rig_of(actor)
	if rig != null and act.has("state"):
		rig.set_state(StringName(String(act["state"])))
	return _nothing(owner)


static func _roll_to(owner: Node, actor: Node, act: Dictionary, page_size: Vector2) -> Tween:
	var secs: float = _secs(act, 1.0)
	var dest := _dest(actor, act, page_size)
	if Motion.reduced:
		return _move(owner, actor, dest, secs)
	var from := _pos(actor)
	_center_pivot(actor)
	# Vueltas enteras, para que quede derecho al llegar.
	var turns := maxf(1.0, roundf(ROLL_TURNS * from.distance_to(dest) / (0.3 * page_size.x)))
	var dir := 1.0 if dest.x >= from.x else -1.0
	var r0 := _rest_rotation(actor)
	var r1 := r0 + dir * turns * TAU
	actor.set_meta(REST_ROTATION, r1)
	var t := owner.create_tween()
	t.set_parallel(true)
	t.tween_property(actor, "position", dest, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(actor, "rotation", r1, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return t


static func _appear(owner: Node, actor: Node, act: Dictionary) -> Tween:
	var item := actor as CanvasItem
	var secs: float = _secs(act, 0.5)
	item.visible = true
	item.modulate.a = 0.0
	var t := owner.create_tween()
	if Motion.reduced:
		t.tween_property(item, "modulate:a", 1.0, FADE)
		return t
	_center_pivot(actor)
	var s0 := _rest_scale(actor)
	item.set("scale", s0 * 0.8)
	t.set_parallel(true)
	t.tween_property(item, "modulate:a", 1.0, secs).set_trans(Tween.TRANS_SINE)
	t.tween_property(item, "scale", s0, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return t


static func _disappear(owner: Node, actor: Node, act: Dictionary) -> Tween:
	var secs: float = FADE if Motion.reduced else _secs(act, 0.5)
	var t := owner.create_tween()
	t.tween_property(actor, "modulate:a", 0.0, secs).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void: (actor as CanvasItem).visible = false)
	return t


static func _secs(act: Dictionary, fallback: float) -> float:
	return clampf(float(act.get("time", fallback)), 0.25, 2.0)


## Un Control gira y se escala desde su centro, no desde la esquina.
static func _center_pivot(actor: Node) -> void:
	if actor is Control:
		var c := actor as Control
		c.pivot_offset = c.size / 2.0
