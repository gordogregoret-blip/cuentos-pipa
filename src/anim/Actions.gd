class_name Actions
extends RefCounted
## Acciones base de los cues: caminar, saltar, mirar, cara, rodar, aparecer.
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
	return _nothing(owner)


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
	if actor is CharacterRig:
		var rig := actor as CharacterRig
		var t := rig.walk_to(dest.x, secs)
		if act.has("y"):
			t.parallel().tween_property(rig, "position:y", dest.y, Motion.duration(secs)).set_trans(Tween.TRANS_SINE)
		return t
	var moving := _move(owner, actor, dest, secs)
	# Un tocable con forma de personaje (Fido) da pasos mientras va, como un rig.
	var rig := _rig_of(actor)
	if rig != null:
		rig.set_state(&"caminar")
		moving.tween_callback(rig.set_state.bind(&"idle"))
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
	_center_pivot(actor)
	var y0 := _pos(actor).y
	var s0: Vector2 = (actor as CanvasItem).get("scale")
	var up := secs * 0.45
	var down := secs * 0.45
	var land := secs * 0.1
	# Se estira un poco al subir y se aplasta un poco al caer.
	t.tween_property(actor, "position:y", y0 - JUMP_PX, up).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(actor, "scale", s0 * Vector2(0.94, 1.08), up).set_trans(Tween.TRANS_SINE)
	t.tween_property(actor, "position:y", y0, down).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(actor, "scale", s0 * Vector2(1.0, 1.0), down).set_trans(Tween.TRANS_SINE)
	t.tween_property(actor, "scale", s0 * Vector2(1.06, 0.94), land * 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(actor, "scale", s0, land * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
	var r0: float = (actor as CanvasItem).get("rotation")
	var t := owner.create_tween()
	t.set_parallel(true)
	t.tween_property(actor, "position", dest, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(actor, "rotation", r0 + dir * turns * TAU, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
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
	var s0: Vector2 = item.get("scale")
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
