class_name CueRunner
extends Node
## Guion de la página: dispara los cues (`cues` del story.json) cuando el relato
## dice su palabra ancla o cuando el reloj pasa su `at`, y corre sus acciones.
## Es hija de la página: sus tweens mueren con ella al cambiar de página.
## Al terminar el relato completa todo en el acto; al repetir, rebobina a los
## actores a como estaban y vuelve a empezar.

## Paso grande para completar un tween de una sola vez (las acciones duran ≤ 2 s
## más un delay; ninguna es un bucle infinito).
const FINISH_STEP := 3600.0
## Rondas de completado: un delay deja un tween que, al completarse, crea otro.
const FINISH_ROUNDS := 4

var page: PageView
var cues: Array = []

var _anchors: Array[Dictionary] = []
var _fired: Array[bool] = []
var _fired_count: int = 0
var _tweens: Array[Tween] = []
## instance_id de actor (y de su rig, si es un tocable de elenco) -> Array[Tween]
var _busy: Dictionary = {}
## Estado de cada actor antes de la primera actuación: id -> Dictionary
var _initial: Dictionary = {}
var _initial_page_size := Vector2.ZERO
var _scripting := false

## Sale cada vez que se dispara un cue (índice en `cues`).
signal cue_fired(index: int)


func setup(page_view: PageView, page_cues: Array) -> void:
	page = page_view
	cues = page_cues
	name = "Guion"


## Arranca (o vuelve a arrancar) el guion con las palabras del texto narrado.
## La primera vez guarda cómo está cada actor; después lo restaura.
func start(words: PackedStringArray) -> void:
	_stop_all()
	if _initial.is_empty():
		_snapshot()
	else:
		_restore()
	_anchors = CueTiming.resolve(cues, words)
	_fired.clear()
	_fired.resize(cues.size())
	_fired.fill(false)
	_fired_count = 0
	_scripting = not cues.is_empty()


## true entre start() y finish() en una página con guion: mientras tanto
## PageLife no mete gestos ni cambia miradas (pisarían la puesta).
func is_scripting() -> bool:
	return _scripting


## Llamada en cada palabra (y en cada cuadro) del relato.
## El orden del guion manda: si toca un cue, antes salen los anteriores que
## falten (un cue que cayó a `at` puede llegar tarde respecto del siguiente).
func on_word(index: int, clock: float, duration: float) -> void:
	var fraction: float = clock / duration if duration > 0.0 else 0.0
	var upto := -1
	for i in _anchors.size():
		if _fired[i]:
			continue
		var a: Dictionary = _anchors[i]
		var due: bool = index >= int(a["word"]) if a.has("word") else fraction >= float(a["at"])
		if due:
			upto = i
	for i in upto + 1:
		if not _fired[i]:
			_fire(i)


## El relato terminó: dispara lo que falte y deja a todos en su estado final ya.
func finish() -> void:
	_scripting = false
	for i in _fired.size():
		if not _fired[i]:
			_fire(i)
	for _r in FINISH_ROUNDS:
		var pending := _tweens.filter(_alive)
		if pending.is_empty():
			break
		for t: Tween in pending:
			if _alive(t):
				t.custom_step(FINISH_STEP)
	_prune()


func is_busy(actor: Node) -> bool:
	if actor == null:
		return false
	var list: Array = _busy.get(actor.get_instance_id(), [])
	return list.any(_alive)


func fired_count() -> int:
	return _fired_count


func _fire(i: int) -> void:
	_fired[i] = true
	_fired_count += 1
	cue_fired.emit(i)
	var actors := page.actors()
	for act: Dictionary in cues[i].get("do", []):
		var actor: Node = actors.get(String(act.get("actor", "")))
		if actor == null:
			continue
		var delay: float = maxf(0.0, float(act.get("delay", 0.0)))
		if delay > 0.0:
			var wait := create_tween()
			wait.tween_interval(delay)
			wait.tween_callback(_run.bind(actor, act))
			_track(actor, wait)
		else:
			_run(actor, act)


func _run(actor: Node, act: Dictionary) -> void:
	if not is_instance_valid(actor) or page == null:
		return
	var t := Actions.run(self, actor, act, page.size, page.actors())
	if t != null:
		_track(actor, t)


func _track(actor: Node, t: Tween) -> void:
	_prune()
	_tweens.append(t)
	for n in _faces_of(actor):
		var key := n.get_instance_id()
		var list: Array = _busy.get(key, [])
		list.append(t)
		_busy[key] = list


## El actor y, si es un tocable con forma de personaje, su rig.
func _faces_of(actor: Node) -> Array[Node]:
	var out: Array[Node] = [actor]
	if actor is Tappable and (actor as Tappable).rig:
		out.append((actor as Tappable).rig)
	return out


func _alive(t: Tween) -> bool:
	return t != null and t.is_valid() and t.is_running()


func _prune() -> void:
	_tweens = _tweens.filter(_alive)
	for key in _busy.keys():
		var list: Array = _busy[key].filter(_alive)
		if list.is_empty():
			_busy.erase(key)
		else:
			_busy[key] = list


func _stop_all() -> void:
	for t in _tweens:
		if t != null and t.is_valid():
			t.kill()
	_tweens.clear()
	_busy.clear()


# --- Estado inicial -------------------------------------------------------

func _snapshot() -> void:
	_initial_page_size = page.size
	var actors := page.actors()
	for id: String in actors:
		var n: CanvasItem = actors[id]
		var s := {
			"position": n.get("position"),
			"rotation": n.get("rotation"),
			# La entrada de la página agranda a los personajes desde un poco más
			# chicos: si sigue en curso, vale la escala a la que llega.
			"scale": n.get_meta("rest_scale", n.get("scale")),
			"modulate": n.modulate,
			"visible": n.visible,
		}
		if n is Control:
			s["pivot_offset"] = (n as Control).pivot_offset
		var rig := _rig_of(n)
		if rig:
			s["state"] = rig.state
		_initial[id] = s
		# El reposo del que parten las acciones (ver Actions: rest_scale, base_scale…).
		Actions.set_rest(n, s["scale"])


func _restore() -> void:
	var actors := page.actors()
	for id: String in _initial:
		var n: CanvasItem = actors.get(id)
		if n == null or not is_instance_valid(n):
			continue
		var s: Dictionary = _initial[id]
		n.set("position", s["position"])
		n.set("rotation", s["rotation"])
		n.set("scale", s["scale"])
		n.modulate = s["modulate"]
		n.visible = s["visible"]
		if s.has("pivot_offset"):
			(n as Control).pivot_offset = s["pivot_offset"]
		# Sin aura, sin saltos a medio camino y con el reposo de la foto.
		Actions.reset(n, s["scale"])
		var rig := _rig_of(n)
		if rig and s.has("state"):
			# Siempre: además de la cara, deja brazos, cuerpo y cabeza en reposo.
			rig.set_state(s["state"])
		if rig:
			rig.look_ahead()  # que no se quede mirando donde estaba el huevo
	# Si la página cambió de tamaño desde la foto, las posiciones se recalculan.
	if page.size != _initial_page_size:
		page._layout()


func _rig_of(n: Node) -> CharacterRig:
	if n is CharacterRig:
		return n as CharacterRig
	if n is Tappable:
		return (n as Tappable).rig
	return null
