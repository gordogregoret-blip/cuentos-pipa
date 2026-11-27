extends GutTest
## El guion de la página: los cues se disparan con la palabra ancla o con el
## reloj del relato, se completan al terminar, se rebobinan al repetir y no
## dejan nada colgado al cambiar de página.

const MINI := "res://test/fixtures/stories/mini"
const PlayerScene := preload("res://src/ui/StoryPlayer.tscn")

var p: StoryPlayer


func before_each() -> void:
	Motion.reduced = false
	Store.save_path = "user://test_cue_runner.json"
	Store.data = SaveData.defaults()
	Store.data["settings"]["level"] = "cuento"  # "Pipa está en la plaza. Fido mira."
	p = PlayerScene.instantiate()
	p.turn_time = 0.03
	p.narration_delay = 0.01
	add_child_autofree(p)


func after_each() -> void:
	Motion.reduced = false


## Abre el cuento en p1 con estos cues y espera a que arranque el relato.
func _open_with(cues: Array, page := "p1") -> void:
	p.open(MINI, {"page": page, "history": [] if page == "p1" else ["p1"], "flags": []})
	p.data.page(page)["cues"] = cues
	p._show_page(&"none")
	await wait_until(func() -> bool: return not p.is_transitioning() and p.narrator.is_running(), 3.0)


func _advance_to_word(index: int) -> void:
	for i in 400:
		if p.narrator.current_word() >= index or not p.narrator.is_running():
			return
		p.narrator.advance(0.01)


func _read_rest() -> void:
	for i in 200:
		if not p.narrator.is_running():
			return
		p.narrator.advance(0.2)


func _pipa() -> CharacterRig:
	return p.page_view.characters["pipa"]


func _tap(id: String) -> Tappable:
	return p.page_view.actors()[id]


func test_actors_has_characters_and_tappables() -> void:
	await _open_with([])
	var a := p.page_view.actors()
	assert_eq(a["pipa"], _pipa())
	assert_true(a["sol"] is Tappable)
	assert_true(a["fido"] is Tappable)


func test_cue_fires_on_anchor_word() -> void:
	await _open_with([{"on": "en", "at": 0.99, "do": [{"actor": "pipa", "action": "jump"}]}])
	_advance_to_word(1)
	assert_eq(p.narrator.current_word(), 1)
	assert_eq(p.page_view.cues.fired_count(), 0, "todavía no se dijo 'en'")
	_advance_to_word(2)
	assert_eq(p.narrator.current_word(), 2)
	assert_eq(p.page_view.cues.fired_count(), 1)


func test_at_cue_fires_by_clock() -> void:
	await _open_with([{"at": 0.5, "do": [{"actor": "pipa", "action": "face", "state": "contento"}]}])
	var cues := p.page_view.cues
	for i in 400:
		if p.narrator.clock / p.narrator.duration >= 0.5:
			break
		assert_eq(cues.fired_count(), 0, "antes de la mitad no se dispara")
		p.narrator.advance(0.01)
	await wait_physics_frames(2)  # el reloj también se mira en cada cuadro, no solo por palabra
	assert_eq(cues.fired_count(), 1)
	assert_eq(_pipa().state, &"contento")


func test_at_cue_unit_threshold() -> void:
	await _open_with([])
	var cues := CueRunner.new()
	cues.setup(p.page_view, [{"at": 0.5, "do": [{"actor": "pipa", "action": "face", "state": "contento"}]}])
	p.page_view.add_child(cues)
	cues.start(PackedStringArray(["a", "b"]))
	cues.on_word(0, 0.49, 1.0)
	assert_eq(cues.fired_count(), 0)
	cues.on_word(0, 0.5, 1.0)
	assert_eq(cues.fired_count(), 1)
	cues.on_word(1, 0.9, 1.0)
	assert_eq(cues.fired_count(), 1, "cada cue se dispara una sola vez")


func test_finish_completes_everything() -> void:
	await _open_with([{"at": 0.99, "do": [
		{"actor": "pipa", "action": "walk_to", "x": 0.8, "time": 2.0},
		{"actor": "fido", "action": "walk_to", "x": 0.1, "y": 0.5, "time": 2.0, "delay": 1.0},
		{"actor": "sol", "action": "disappear", "delay": 0.5},
	]}])
	var size := p.page_view.size
	var cues := p.page_view.cues
	cues.on_word(0, 0.0, 1.0)
	assert_eq(cues.fired_count(), 0)
	cues.finish()
	assert_eq(cues.fired_count(), 1, "finish dispara los cues pendientes")
	assert_almost_eq(_pipa().position.x, 0.8 * size.x, 0.5, "Pipa llegó en el mismo cuadro")
	assert_eq(_pipa().state, &"idle", "terminó de caminar")
	var fido := _tap("fido")
	assert_almost_eq(fido.position + fido.size / 2.0, Vector2(0.1, 0.5) * size, Vector2(0.5, 0.5), "con delay también")
	assert_false(_tap("sol").visible, "desapareció")
	assert_false(cues.is_busy(_pipa()))
	assert_false(cues.is_busy(fido))


func test_is_busy_while_acting_and_quirks_skip_busy_actor() -> void:
	await _open_with([{"at": 0.0, "do": [
		{"actor": "pipa", "action": "walk_to", "x": 0.8, "time": 2.0},
		{"actor": "fido", "action": "jump", "time": 2.0, "delay": 0.5},
	]}])
	var cues := p.page_view.cues
	cues.on_word(0, 0.0, 1.0)
	assert_true(cues.is_busy(_pipa()))
	assert_true(cues.is_busy(_tap("fido")), "esperando su delay cuenta como ocupado")
	assert_true(cues.is_busy(_tap("fido").rig), "el rig del tocable también")
	assert_false(cues.is_busy(_tap("sol")))
	_pipa().state = &"idle"  # aunque esté quieto, mientras actúa no hace gestos
	_tap("fido").rig.state = &"idle"
	for i in 10:
		assert_false(p.page_view.life.quirk_now(), "nadie libre para gestos")


func test_repeat_restores_and_replays() -> void:
	await _open_with([{"on": "en", "at": 0.5, "do": [
		{"actor": "pipa", "action": "walk_to", "x": 0.8, "time": 0.5},
		{"actor": "pipa", "action": "face", "state": "triste"},
		{"actor": "sol", "action": "disappear"},
		{"actor": "flor", "action": "roll_to", "x": 0.9},
	]}])
	var pipa := _pipa()
	var start_pos := pipa.position
	var start_rot := _tap("flor").rotation
	var flor_pos := _tap("flor").position
	_read_rest()
	assert_eq(p.page_view.cues.fired_count(), 1)
	assert_ne(pipa.position, start_pos)
	assert_false(_tap("sol").visible)
	p.repeat()
	assert_eq(p.page_view.cues.fired_count(), 0, "se reinicia")
	assert_eq(pipa.position, start_pos, "vuelve a su lugar")
	assert_eq(pipa.state, &"idle", "y a su cara")
	assert_true(_tap("sol").visible, "reaparece")
	assert_almost_eq(_tap("sol").modulate.a, 1.0, 0.001)
	assert_eq(_tap("flor").position, flor_pos)
	assert_almost_eq(_tap("flor").rotation, start_rot, 0.001)
	assert_false(p.page_view.cues.is_busy(pipa))
	_read_rest()
	assert_eq(p.page_view.cues.fired_count(), 1, "y vuelve a actuar")
	assert_almost_eq(pipa.position.x, 0.8 * p.page_view.size.x, 0.5)


func test_page_change_mid_action_is_clean() -> void:
	await _open_with([{"at": 0.0, "do": [
		{"actor": "pipa", "action": "walk_to", "x": 0.8, "time": 2.0},
		{"actor": "fido", "action": "roll_to", "x": 0.1, "time": 2.0, "delay": 1.0},
	]}])
	p.page_view.cues.on_word(0, 0.0, 1.0)
	assert_true(p.page_view.cues.is_busy(_pipa()))
	await wait_physics_frames(2)
	p.next()  # en plena caminata y con un rodar esperando su delay
	await wait_until(func() -> bool: return not p.is_transitioning() and p.narrator.is_running(), 3.0)
	assert_eq(p.state.current, "p2")
	await wait_seconds(1.5)  # pasaría el delay y los tweens de la página vieja
	assert_no_new_orphans()


func test_page_without_cues_is_unchanged() -> void:
	p.open(MINI, {"page": "p2", "history": ["p1"], "flags": []})
	await wait_until(func() -> bool: return not p.is_transitioning() and p.narrator.is_running(), 3.0)
	assert_not_null(p.page_view.cues)
	_read_rest()
	assert_eq(p.page_view.cues.fired_count(), 0)
	assert_true(p.decision_cards.visible, "el flujo sigue igual")


func test_hidden_tappable_starts_invisible_untappable_and_appears() -> void:
	p.open(MINI, {"page": "p1", "history": [], "flags": []})
	for t: Dictionary in p.data.page("p1")["tappables"]:
		if t["id"] == "sol":
			t["hidden"] = true
	p.data.page("p1")["cues"] = [{"on": "mira", "at": 0.9, "do": [{"actor": "sol", "action": "appear"}]}]
	p._show_page(&"none")
	await wait_until(func() -> bool: return not p.is_transitioning() and p.narrator.is_running(), 3.0)
	var sol := _tap("sol")
	assert_false(sol.visible, "arranca escondido")
	assert_false(sol.tap(), "escondido no se puede tocar")
	assert_eq(sol.times_tapped, 0)
	_read_rest()
	assert_true(sol.visible, "aparece con su cue")
	assert_true(sol.tap(), "y ya se puede tocar")
	p.repeat()
	assert_false(_tap("sol").visible, "al repetir vuelve a esconderse")


## p1 de Dino en nivel simple: "enorme" no está en el texto y cae a at 0.75,
## pero "brilla" (que viene después en el guion) se dice antes. El orden del
## guion manda: al disparar "brilla" se dispara antes "enorme", y Pipa termina
## sorprendida como dice el relato.
func test_cues_fire_in_script_order_with_dino_p1_simple() -> void:
	await _open_with([])
	var timings: Array = JSON.parse_string(FileAccess.get_file_as_string("res://stories/dino/vo/p1_simple.json"))
	var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://stories/dino/story.json"))
	var dino_cues: Array = story["pages"]["p1"]["cues"]
	var words := PackedStringArray()
	for w: Dictionary in timings:
		words.append(String(w["w"]))
	var duration: float = float(timings[-1]["t1"])
	var cues := CueRunner.new()
	cues.setup(p.page_view, dino_cues)
	p.page_view.add_child(cues)
	var order: Array[int] = []
	cues.cue_fired.connect(func(i: int) -> void: order.append(i))
	cues.start(words)
	var brilla := words.find("brilla!")
	assert_gt(brilla, 0)
	for i in words.size():
		cues.on_word(i, float(timings[i]["t0"]), duration)
		if i == brilla:
			assert_eq(_pipa().state, &"sorpresa", "con '¡brilla!' Pipa se sorprende")
	assert_eq(_pipa().state, &"sorpresa", "y sigue sorprendida mientras dice 'se sorprende mucho'")
	cues.finish()
	assert_eq(_pipa().state, &"sorpresa", "y así queda al terminar")
	var expected: Array[int] = []
	for i in dino_cues.size():
		expected.append(i)
	assert_eq(order, expected, "los cues salen en el orden del guion")


func test_firing_a_later_cue_fires_earlier_pending_ones_first() -> void:
	await _open_with([])
	var cues := CueRunner.new()
	cues.setup(p.page_view, [
		{"at": 0.9, "do": [{"actor": "pipa", "action": "face", "state": "triste"}]},
		{"on": "b", "at": 0.1, "do": [{"actor": "pipa", "action": "face", "state": "contento"}]},
	])
	p.page_view.add_child(cues)
	var order: Array[int] = []
	cues.cue_fired.connect(func(i: int) -> void: order.append(i))
	cues.start(PackedStringArray(["a", "b"]))
	cues.on_word(1, 0.2, 1.0)
	assert_eq(order, [0, 1] as Array[int])
	assert_eq(_pipa().state, &"contento")


## Un toque durante (o justo antes de) un salto o una caminata del guion no
## deja al tocable flotando: termina en el piso, donde dice el guion.
func test_tap_mid_script_jump_lands_on_ground() -> void:
	await _open_with([{"at": 0.99, "do": [{"actor": "fido", "action": "jump", "time": 0.6}]}])
	var fido := _tap("fido")
	var ground := fido.position
	assert_true(fido.tap(), "el chico toca a Fido (salta con 'hop')")
	await wait_seconds(0.1)
	p.page_view.cues.on_word(0, 0.995, 1.0)  # el guion lo hace saltar en pleno toque
	await wait_seconds(1.0)
	assert_almost_eq(fido.position, ground, Vector2(0.5, 0.5), "vuelve al piso")


func test_tap_mid_script_walk_ends_at_destination() -> void:
	await _open_with([{"at": 0.99, "do": [{"actor": "fido", "action": "walk_to", "x": 0.2, "y": 0.6, "time": 0.6}]}])
	var fido := _tap("fido")
	fido.def["anim"] = "float"
	p.page_view.cues.on_word(0, 0.995, 1.0)
	await wait_seconds(0.3)
	assert_true(fido.tap(), "toque en plena caminata")
	await wait_seconds(1.3)
	assert_almost_eq(fido.position + fido.size / 2.0, Vector2(0.2, 0.6) * p.page_view.size, Vector2(0.5, 0.5),
		"llega a su destino del guion")


func test_tap_before_start_does_not_pollute_snapshot() -> void:
	await _open_with([{"at": 0.99, "do": [{"actor": "flor", "action": "roll_to", "x": 0.9, "time": 0.3}]}])
	var flor := _tap("flor")
	assert_true(flor.tap(), "wiggle")
	await wait_seconds(0.05)
	assert_eq(flor.rotation, 0.0, "el toque no gira al tocable")
	_read_rest()
	p.repeat()
	assert_eq(flor.rotation, 0.0, "al repetir queda derecho")


## Mientras el guion está en escena, PageLife no mete gestos ni vuelve las
## miradas a Pipa: eso pisaría la puesta. Al terminar, todo vuelve como siempre.
func test_page_life_stays_out_while_scripting() -> void:
	await _open_with([{"at": 0.99, "do": [{"actor": "fido", "action": "look_at", "target": "sol"}]}])
	var cues := p.page_view.cues
	var life := p.page_view.life
	assert_true(cues.is_scripting(), "arrancó el guion")
	var fido := _tap("fido").rig
	fido.state = &"idle"
	for i in 10:
		assert_false(life.quirk_now(), "sin gestos durante el guion")
	cues.on_word(0, 0.995, 1.0)
	var eye: Node2D = fido.get_part("ojo_izq")
	var gaze := eye.position
	life.look_at_pipa()
	life.look_at(Vector2(-5000, -5000))
	assert_eq(eye.position, gaze, "la mirada del guion no se pisa")
	_read_rest()
	assert_false(cues.is_scripting(), "terminó")
	assert_true(life.quirk_now(), "y vuelven los gestos")


func test_page_without_cues_is_never_scripting() -> void:
	p.open(MINI, {"page": "p2", "history": ["p1"], "flags": []})
	await wait_until(func() -> bool: return not p.is_transitioning() and p.narrator.is_running(), 3.0)
	assert_false(p.page_view.cues.is_scripting())
	_tap("fido").rig.state = &"idle"
	assert_true(p.page_view.life.quirk_now(), "sin guion, gestos como siempre")


func test_repeat_resets_gaze() -> void:
	await _open_with([{"at": 0.5, "do": [{"actor": "fido", "action": "look_at", "target": "sol"}]}])
	var fido := _tap("fido").rig
	_read_rest()
	var eye: Node2D = fido.get_part("ojo_izq")
	assert_ne(eye.position, fido._eye_home["ojo_izq"], "miró al sol")
	p.repeat()
	assert_eq(eye.position, fido._eye_home["ojo_izq"], "al repetir mira de frente")


func test_open_then_repeat_closes_again() -> void:
	await _open_with([{"at": 0.5, "do": [{"actor": "flor", "action": "open", "time": 0.3}]}])
	var flor := _tap("flor")
	var scale0 := flor.scale
	var pivot0 := flor.pivot_offset
	_read_rest()
	assert_almost_eq(flor.scale.x, 0.25 * scale0.x, 0.001, "se abrió")
	p.repeat()
	assert_eq(flor.scale, scale0, "al repetir se cierra")
	assert_eq(flor.pivot_offset, pivot0)
	_read_rest()
	assert_almost_eq(flor.scale.x, 0.25 * scale0.x, 0.001, "y se vuelve a abrir")


func test_repeat_removes_glow_and_resets_rest() -> void:
	await _open_with([{"at": 0.5, "do": [
		{"actor": "sol", "action": "glow"},
		{"actor": "sol", "action": "grow", "time": 0.3},
	]}])
	var sol := _tap("sol")
	var scale0 := sol.scale
	_read_rest()
	assert_not_null(sol.get_node_or_null("Glow"))
	p.repeat()
	assert_null(sol.get_node_or_null("Glow"), "al repetir se apaga el aura")
	await wait_process_frames(1)  # queue_free: el aura vieja se libera al final del cuadro
	assert_eq(sol.scale, scale0)
	_read_rest()
	assert_almost_eq(sol.scale, scale0 * 1.25, Vector2(0.001, 0.001), "crece desde el tamaño original, no del agrandado")


## Un toque del chico en pleno rebote del guion: el toque anima el dibujo, el
## guion su propia capa; el rebote termina y el tocable queda en reposo.
func test_tap_during_script_bounce_completes_and_rests() -> void:
	await _open_with([{"at": 0.99, "do": [{"actor": "sol", "action": "bounce", "time": 0.8}]}])
	var sol := _tap("sol")
	sol.def["anim"] = "hop"
	var ground := sol.position
	p.page_view.cues.on_word(0, 0.995, 1.0)
	var lift := sol.script_lift() as Control
	assert_not_null(lift)
	await wait_seconds(0.08)
	assert_true(sol.tap(), "toque en pleno rebote")
	var ups := 0
	var was_up := false
	for i in 40:
		await wait_seconds(0.02)
		var up := lift.position.y < -5.0
		if up and not was_up:
			ups += 1
		was_up = up
	assert_gte(ups, 2, "el rebote del guion sigue: dos saltitos")
	await wait_seconds(0.8)
	assert_eq(sol.position, ground, "en su lugar")
	assert_almost_eq(lift.position, Vector2.ZERO, Vector2(0.001, 0.001), "capa del guion en reposo")
	assert_almost_eq(sol._art.position, Vector2.ZERO, Vector2(0.001, 0.001), "dibujo en reposo")
	assert_false(p.page_view.cues.is_busy(sol))


## Fido (tocable con forma de personaje) salta con el cuerpo: su sombra queda abajo.
func test_cast_tappable_shadow_stays_on_ground_during_jump() -> void:
	await _open_with([{"at": 0.99, "do": [{"actor": "fido", "action": "jump", "time": 0.6}]}])
	var fido := _tap("fido")
	var shadow := fido.rig.get_node("Sombra") as Node2D
	var ground := shadow.global_position
	var body := fido.script_lift() as Node2D
	assert_eq(body, fido.rig.script_lift(), "levanta el cuerpo de su rig")
	p.page_view.cues.on_word(0, 0.995, 1.0)
	var top := 0.0
	for i in 12:
		await wait_seconds(0.03)
		top = minf(top, (body.get_global_transform() * Vector2.ZERO).y - (fido.rig.get_global_transform() * Vector2.ZERO).y)
		assert_almost_eq(shadow.global_position, ground, Vector2(0.01, 0.01), "la sombra queda en el piso")
	assert_lt(top, -40.0, "el cuerpo sube unos 70 px de pantalla")
	await wait_seconds(0.6)
	assert_almost_eq(body.position, Vector2.ZERO, Vector2(0.001, 0.001), "y aterriza")


## En una página de decisión las tarjetas salen recién cuando el guion terminó:
## nadie sigue caminando ni hay cues pendientes debajo de las tarjetas.
func test_decision_cards_wait_for_script() -> void:
	await _open_with([
		{"at": 0.0, "do": [{"actor": "pipa", "action": "walk_to", "x": 0.8, "time": 2.0, "delay": 1.0}]},
		{"at": 0.99, "do": [{"actor": "sol", "action": "disappear"}]},
	], "p2")
	assert_eq(p.state.kind(), &"decision")
	var cues := p.page_view.cues
	var seen := {}
	p.decision_cards.visibility_changed.connect(func() -> void:
		if p.decision_cards.visible and seen.is_empty():
			seen["scripting"] = cues.is_scripting()
			seen["fired"] = cues.fired_count()
			seen["busy"] = cues.is_busy(_pipa())
			seen["x"] = _pipa().position.x
			seen["sol"] = _tap("sol").visible)
	assert_false(p.decision_cards.visible, "sin tarjetas mientras se narra")
	_read_rest()
	assert_true(p.decision_cards.visible, "al terminar el relato salen las tarjetas")
	assert_false(seen.is_empty(), "se vieron aparecer")
	assert_false(seen["scripting"], "el guion ya terminó")
	assert_eq(seen["fired"], 2, "todos los cues salieron antes")
	assert_false(seen["busy"], "nadie sigue actuando")
	assert_almost_eq(float(seen["x"]), 0.8 * p.page_view.size.x, 0.5, "Pipa ya llegó")
	assert_false(seen["sol"], "y el último cue ya se completó")


## Una cara pedida por el guion en medio de una caminata no la pisa el fin de
## la caminata; una caminata sola sí termina en idle.
func test_face_mid_walk_survives_walk_end() -> void:
	await _open_with([
		{"at": 0.0, "do": [{"actor": "pipa", "action": "walk_to", "x": 0.8, "time": 2.0}]},
		{"at": 0.5, "do": [{"actor": "pipa", "action": "face", "state": "contento"}]},
		{"at": 0.6, "do": [{"actor": "fido", "action": "walk_to", "x": 0.3, "time": 2.0}]},
	])
	var cues := p.page_view.cues
	cues.on_word(0, 0.0, 1.0)
	assert_eq(_pipa().state, &"caminar")
	cues.on_word(0, 0.55, 1.0)
	assert_eq(_pipa().state, &"contento")
	cues.finish()
	assert_eq(_pipa().state, &"contento", "la caminata no pisa la cara pedida")
	assert_eq(_tap("fido").rig.state, &"idle", "caminar solo termina en idle")


## Una cara pedida en pleno vuelo no la pisa el aterrizaje; un vuelo solo
## termina en idle.
func test_face_mid_flight_survives_landing() -> void:
	await _open_with([
		{"at": 0.0, "do": [{"actor": "pipa", "action": "fly_to", "x": 0.7, "y": 0.4, "time": 2.0}]},
		{"at": 0.5, "do": [{"actor": "pipa", "action": "face", "state": "sorpresa"}]},
	])
	var cues := p.page_view.cues
	cues.on_word(0, 0.0, 1.0)
	cues.on_word(0, 0.55, 1.0)
	assert_eq(_pipa().state, &"sorpresa")
	cues.finish()
	assert_eq(_pipa().state, &"sorpresa", "el aterrizaje no pisa la cara pedida")


func test_plain_fly_ends_idle() -> void:
	await _open_with([{"at": 0.0, "do": [{"actor": "pipa", "action": "fly_to", "x": 0.7, "time": 2.0}]}])
	var cues := p.page_view.cues
	cues.on_word(0, 0.0, 1.0)
	cues.finish()
	assert_eq(_pipa().state, &"idle", "un vuelo solo termina en idle")
