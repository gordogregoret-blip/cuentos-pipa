class_name PageLife
extends Node
## Vida de una página: los personajes entran con un asentamiento chico, hacen
## sus gestos de a uno, miran a Pipa o a lo que se toca, reaccionan cuando los
## tocan, el fondo respira con una cámara muy lenta y flotan unas pocas motas.
## Todo suave (público 3-12 y chicos con autismo): nada de destellos ni
## sacudones. En modo calma (Motion.reduced) casi todo se apaga.
## Es hija de la página: sus tweens y timers se liberan con ella.

const POP_FROM := 0.92
const POP_SECONDS := 0.3
const POP_STAGGER := 0.1
const QUIRK_MIN_S := 4.0
const QUIRK_MAX_S := 9.0
const KB_SECONDS := 14.0
const KB_ZOOM := 0.04
const KB_PAN := 0.12  # cuánto se corre el centro del zoom (fracción del ancho)
const MAX_PARTICLES := 24
const LOOK_BACK_S := 2.5
## Caja aproximada de un personaje en sus coordenadas (origen en los pies).
const HIT_BOX := Rect2(-230, -820, 460, 840)

var page: PageView
var background: TextureRect
var particles: CPUParticles2D
var ken_burns: Tween
var react_seconds := 1.2

var _quirk_timer: Timer
var _look_timer: Timer
var _quirking: CharacterRig
var _quirk_until_ms := 0
var _kb_dir := 1.0
var _rng := RandomNumberGenerator.new()
var _pop_nodes: Array[Node2D] = []
var _pop_wait_frames := 0


## Se llama al final de PageView.build: arma el ambiente (antes de los
## personajes en el árbol) y deja todo listo para cuando entre en escena.
func setup(pv: PageView, ambient: String) -> void:
	page = pv
	name = "Vida"
	background = pv.get_node_or_null("Fondo") as TextureRect
	_rng.randomize()
	_kb_dir = -1.0 if _rng.randf() < 0.5 else 1.0
	if ambient != "ninguno" and background:
		particles = _make_particles(ambient)
		pv.add_child(particles)
		pv.move_child(particles, background.get_index() + 1)
	for r in rigs():
		r.auto_quirks = false
	pv.tapped.connect(_on_tapped)
	pv.gui_input.connect(_on_page_input)
	pv.resized.connect(_on_resized)


func _ready() -> void:
	_quirk_timer = Timer.new()
	_quirk_timer.one_shot = true
	_quirk_timer.timeout.connect(_on_quirk_timer)
	add_child(_quirk_timer)
	_look_timer = Timer.new()
	_look_timer.one_shot = true
	_look_timer.timeout.connect(look_at_pipa)
	add_child(_look_timer)
	_pop_in()
	_on_resized()
	if Motion.enabled():
		_start_ken_burns()
		_quirk_timer.start(next_quirk_wait())
	elif particles:
		particles.emitting = false
		particles.visible = false


## Todos los rigs vivos de la página: personajes y tocables con forma de personaje.
func rigs() -> Array[CharacterRig]:
	var out: Array[CharacterRig] = []
	if page == null:
		return out
	for n in page.characters.values():
		if n is CharacterRig:
			out.append(n)
	for t in page.tappables:
		if t.rig:
			out.append(t.rig)
	return out


func is_ken_burns_running() -> bool:
	return ken_burns != null and ken_burns.is_valid() and ken_burns.is_running()


# --- Entrada --------------------------------------------------------------

func _pop_in() -> void:
	if not Motion.enabled():
		return
	for n in page.characters.values():
		var node := n as Node2D
		node.set_meta("rest_scale", node.scale)
		node.scale = node.scale * POP_FROM
		_pop_nodes.append(node)
	# El frame en que se arma la página es largo (decodifica el arte pintado) y
	# el siguiente avanza los tweens con ese delta: si la entrada arrancara ahí,
	# el salto se la comería entera. Arranca recién en el segundo frame.
	_pop_wait_frames = 2


func _process(_delta: float) -> void:
	if _pop_wait_frames <= 0:
		return
	_pop_wait_frames -= 1
	if _pop_wait_frames > 0:
		return
	var i := 0
	for node in _pop_nodes:
		if not is_instance_valid(node):
			continue
		var t := create_tween()
		t.tween_interval(POP_STAGGER * i)
		t.tween_property(node, "scale", node.get_meta("rest_scale"), POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1
	_pop_nodes.clear()


# --- Gestos de fondo -------------------------------------------------------

func next_quirk_wait() -> float:
	return _rng.randf_range(QUIRK_MIN_S, QUIRK_MAX_S)


## Uno (al azar) hace su gesto, si nadie más está haciendo el suyo.
func quirk_now() -> bool:
	if not Motion.enabled() or _scripting():
		return false
	if _quirking and is_instance_valid(_quirking) and Time.get_ticks_msec() < _quirk_until_ms:
		return false
	var pool := rigs().filter(func(r: CharacterRig) -> bool:
		return r.is_inside_tree() and r.state == &"idle" and not r.is_talking() and not _acting(r))
	pool.shuffle()
	for r: CharacterRig in pool:
		if r.play_quirk():
			_quirking = r
			_quirk_until_ms = Time.get_ticks_msec() + 2000  # el gesto más largo (bostezo) dura ~1.7 s
			look_at_pipa()
			return true
	return false


## Mientras el guion de la página está en escena, PageLife no mete gestos ni
## cambia miradas: pisaría la puesta (las miradas del guion son instantáneas).
func _scripting() -> bool:
	return page != null and page.cues != null and page.cues.is_scripting()


## Mientras el guion lo hace actuar, no se le superpone un gesto.
func _acting(r: CharacterRig) -> bool:
	return page.cues != null and page.cues.is_busy(r)


func _on_quirk_timer() -> void:
	quirk_now()
	if Motion.enabled():
		_quirk_timer.start(next_quirk_wait())


# --- Miradas --------------------------------------------------------------

## Los demás miran a Pipa (a la altura de la cara).
func look_at_pipa() -> void:
	if _scripting():
		return
	var pipa := page.pipa if page else null
	if pipa == null or not pipa.is_inside_tree():
		return
	var face := pipa.to_global(Vector2(0, -520))
	for r in rigs():
		if r != pipa:
			r.look_at_point(face)


func look_at(global_point: Vector2) -> void:
	if _scripting():
		return
	for r in rigs():
		if r.is_inside_tree():
			r.look_at_point(global_point)
	if _look_timer and _look_timer.is_inside_tree():
		_look_timer.start(LOOK_BACK_S)


func _on_tapped(def: Dictionary) -> void:
	for t in page.tappables:
		if t.def == def:
			look_at(t.get_global_rect().get_center())
			return


# --- Tocar un personaje ---------------------------------------------------

## El personaje de la página bajo un punto (coordenadas locales de la página).
func character_at(point: Vector2) -> CharacterRig:
	var best: CharacterRig = null
	for n in page.characters.values():
		if not n is CharacterRig:
			continue
		var r := n as CharacterRig
		var sc := Vector2(absf(r.scale.x), absf(r.scale.y))
		if sc.x == 0.0 or sc.y == 0.0:
			continue
		var local := (point - r.position) / sc
		# El que está más adelante (último hijo) gana.
		if HIT_BOX.has_point(local) and (best == null or r.get_index() > best.get_index()):
			best = r
	return best


## Un toque en la página: si cae sobre un personaje, salta contento y vuelve.
func press(point: Vector2) -> bool:
	var r := character_at(point)
	if r == null:
		return false
	react(r)
	look_at(r.to_global(Vector2(0, -400)))
	return true


func react(r: CharacterRig) -> void:
	if r.state == &"caminar" or r.state == &"bailar":
		return
	var back: StringName = r.get_meta("life_back_to", r.state)
	if r.state != &"contento":
		back = r.state
	r.set_meta("life_back_to", back)
	r.set_state(&"contento")
	var serial: int = r.get_meta("life_serial", 0) + 1
	r.set_meta("life_serial", serial)
	get_tree().create_timer(react_seconds).timeout.connect(_settle.bind(r, serial))


func _settle(r: CharacterRig, serial: int) -> void:
	if not is_instance_valid(r) or r.get_meta("life_serial", 0) != serial:
		return
	if r.state == &"contento":
		r.set_state(r.get_meta("life_back_to", &"idle"))
	r.remove_meta("life_back_to")


## Un toque cuenta al soltar el dedo cerca de donde se apoyó: así deslizar
## sobre un personaje para pasar de página no lo hace saltar.
const TAP_SLOP := 40.0
var _down_at := Vector2.INF


func _on_page_input(event: InputEvent) -> void:
	var touch: bool = event is InputEventScreenTouch \
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
	if not touch:
		return
	if event.pressed:
		_down_at = event.position
	elif _down_at != Vector2.INF:
		if _down_at.distance_to(event.position) <= TAP_SLOP:
			# No se acepta el evento: el deslizar para pasar de página sigue andando.
			press(event.position)
		_down_at = Vector2.INF


# --- Cámara lenta (Ken Burns) ---------------------------------------------

func _start_ken_burns() -> void:
	if background == null:
		return
	ken_burns = create_tween().set_loops()
	ken_burns.tween_method(_apply_ken_burns, 0.0, 1.0, KB_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ken_burns.tween_method(_apply_ken_burns, 1.0, 0.0, KB_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## t de 0 a 1: zoom 1.00→1.04 alrededor de un punto que se corre un poco.
## Con escala ≥ 1 y el punto dentro del fondo, el fondo siempre cubre la página.
func _apply_ken_burns(t: float) -> void:
	if background == null:
		return
	var s := background.size
	background.pivot_offset = Vector2(s.x * (0.5 + _kb_dir * KB_PAN * t), s.y * (0.5 - 0.06 * t))
	background.scale = Vector2.ONE * (1.0 + KB_ZOOM * t)


# --- Ambiente -------------------------------------------------------------

func _make_particles(kind: String) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = "Ambiente"
	var leaves := kind == "hojas"
	p.amount = 10 if leaves else 18
	p.lifetime = 12.0 if leaves else 10.0
	p.preprocess = p.lifetime
	p.randomness = 0.5
	p.local_coords = true  # acompaña a la hoja cuando da vuelta
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.texture = _soft_dot(leaves)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.add_point(0.8, Color(1, 1, 1, 1))
	p.color_ramp = fade
	if leaves:
		p.color = Color(0.66, 0.84, 0.6, 0.5)
		p.direction = Vector2(0.3, 1)
		p.spread = 25.0
		p.gravity = Vector2(0, 6)
		p.initial_velocity_min = 18.0
		p.initial_velocity_max = 34.0
		p.angular_velocity_min = -25.0
		p.angular_velocity_max = 25.0
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.1
	else:
		p.color = Color(1.0, 0.96, 0.82, 0.38)
		p.direction = Vector2(0.2, -1)
		p.spread = 50.0
		p.gravity = Vector2(0, -3)
		p.initial_velocity_min = 8.0
		p.initial_velocity_max = 20.0
		p.scale_amount_min = 0.25
		p.scale_amount_max = 0.6
	p.emitting = Motion.enabled()
	return p


## Un punto de luz redondo y difuso (o una hojita ovalada), sin bordes duros.
static func _soft_dot(leaf: bool) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	if not leaf:
		g.add_point(0.35, Color(1, 1, 1, 0.7))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 40
	tex.height = 20 if leaf else 40
	return tex


func _on_resized() -> void:
	if page == null:
		return
	if particles:
		particles.position = page.size / 2.0
		particles.emission_rect_extents = page.size / 2.0
	if background and not is_ken_burns_running():
		background.pivot_offset = background.size / 2.0
