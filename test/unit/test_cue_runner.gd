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
