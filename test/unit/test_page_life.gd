extends GutTest
## Páginas vivas: entrada con asentamiento, gestos de fondo, reacción al tocar
## un personaje, cámara lenta (Ken Burns) y ambiente. Todo se apaga en calma.

const MINI := "res://test/fixtures/stories/mini"

var data: StoryData


func before_each() -> void:
	Motion.reduced = false
	data = StoryData.load_from(MINI)


func after_each() -> void:
	Motion.reduced = false
	Audio.stop_all()


func _page(pid := "p1") -> PageView:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	add_child_autofree(holder)
	var pv := PageView.new()
	pv.build(data, pid)
	holder.add_child(pv)
	pv._layout()
	return pv


func _particles(pv: PageView) -> Array:
	return pv.find_children("*", "CPUParticles2D", true, false)


func test_page_has_life() -> void:
	var pv := _page()
	assert_not_null(pv.life, "cada página trae su PageLife")
	assert_eq(pv.life.get_parent(), pv, "vive dentro de la página y se libera con ella")


func test_ken_burns_runs_in_normal_mode() -> void:
	var pv := _page()
	await wait_process_frames(2)
	assert_true(pv.life.is_ken_burns_running(), "el fondo se mueve despacio")


func test_ken_burns_keeps_background_covering() -> void:
	var pv := _page()
	await wait_process_frames(2)
	for t in [0.0, 0.3, 0.7, 1.0]:
		pv.life._apply_ken_burns(t)
		var bg := pv.life.background
		var r := Rect2(bg.position - bg.pivot_offset * (bg.scale - Vector2.ONE), bg.size * bg.scale)
		assert_true(r.position.x <= 0.01 and r.position.y <= 0.01, "no deja ver el borde arriba/izquierda")
		assert_true(r.end.x >= pv.size.x - 0.01 and r.end.y >= pv.size.y - 0.01, "ni abajo/derecha")
		assert_between(bg.scale.x, 1.0, 1.041)


func test_calm_mode_has_no_ken_burns_nor_particles() -> void:
	Motion.reduced = true
	var pv := _page()
	await wait_process_frames(2)
	assert_false(pv.life.is_ken_burns_running(), "en calma el fondo queda quieto")
	for p in _particles(pv):
		assert_false(p.emitting, "en calma no hay motas")


func test_ambient_particles_are_few_and_behind_characters() -> void:
	var pv := _page()
	var ps := _particles(pv)
	assert_eq(ps.size(), 1)
	var p: CPUParticles2D = ps[0]
	assert_true(p.emitting)
	assert_lte(p.amount, 24, "pocas motas")
	assert_lt(p.get_index(), pv.pipa.get_index(), "detrás de los personajes")
	assert_gt(p.get_index(), pv.get_node("Fondo").get_index(), "delante del fondo")


func test_ambient_none_has_no_particles() -> void:
	data.page("p1")["ambient"] = "ninguno"
	var pv := _page()
	assert_eq(_particles(pv).size(), 0)


func test_ambient_leaves_option() -> void:
	data.page("p1")["ambient"] = "hojas"
	var pv := _page()
	var ps := _particles(pv)
	assert_eq(ps.size(), 1)
	assert_lte((ps[0] as CPUParticles2D).amount, 24)


func test_characters_pop_in() -> void:
	var pv := _page()
	# Mínimo de los primeros frames: con la PC cargada un frame puede saltar el arranque.
	var smallest := INF
	for i in 6:
		await wait_process_frames(1)
		smallest = minf(smallest, absf(pv.pipa.scale.y))
	assert_lt(smallest, 0.5, "arranca un poco más chico")
	await wait_seconds(0.7)
	assert_almost_eq(pv.pipa.scale.y, 0.5, 0.005, "y se asienta en su tamaño")


func test_calm_characters_appear_still() -> void:
	Motion.reduced = true
	var pv := _page()
	await wait_process_frames(1)
	assert_almost_eq(pv.pipa.scale.y, 0.5, 0.0001)


func test_tapping_character_makes_it_happy_then_back() -> void:
	var pv := _page()
	await wait_process_frames(2)
	var at := pv.pipa.position + Vector2(0, -150)
	assert_eq(pv.life.character_at(at), pv.pipa, "el toque cae sobre Pipa")
	assert_true(pv.life.press(at))
	assert_eq(pv.pipa.state, &"contento")
	pv.life.react_seconds = 0.05
	pv.life.press(at)
	await wait_seconds(0.2)
	assert_eq(pv.pipa.state, &"idle", "vuelve a su estado")


func test_tap_outside_characters_does_nothing() -> void:
	var pv := _page()
	assert_null(pv.life.character_at(Vector2(1800, 100)))
	assert_false(pv.life.press(Vector2(1800, 100)))


func test_tap_reaction_through_gui_input() -> void:
	var pv := _page()
	await wait_process_frames(2)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pv.pipa.position + Vector2(0, -150)
	pv.gui_input.emit(ev)
	assert_ne(pv.pipa.state, &"contento", "al apoyar el dedo todavía no salta")
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	pv.gui_input.emit(up)
	assert_eq(pv.pipa.state, &"contento")


func test_swipe_over_character_does_not_make_it_jump() -> void:
	var pv := _page()
	await wait_process_frames(2)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pv.pipa.position + Vector2(0, -150)
	pv.gui_input.emit(down)
	var up := down.duplicate() as InputEventMouseButton
	up.pressed = false
	up.position = down.position + Vector2(300, 0)
	pv.gui_input.emit(up)
	assert_ne(pv.pipa.state, &"contento")


func test_background_quirks_one_at_a_time() -> void:
	var pv := _page()
	await wait_process_frames(2)
	var rigs := pv.life.rigs()
	assert_gt(rigs.size(), 1, "Pipa y Fido (tocable)")
	for r in rigs:
		assert_false(r.auto_quirks, "el que reparte los gestos es PageLife")
	assert_true(pv.life.quirk_now(), "alguno hace su gesto")
	assert_false(pv.life.quirk_now(), "nunca dos a la vez")
	var wait := pv.life.next_quirk_wait()
	assert_between(wait, 4.0, 9.0)


func test_no_quirks_in_calm_mode() -> void:
	Motion.reduced = true
	var pv := _page()
	await wait_process_frames(2)
	assert_false(pv.life.quirk_now())


func test_characters_look_at_tapped_thing() -> void:
	var pv := _page()
	await wait_process_frames(2)
	var fido: CharacterRig = pv.tappables[2].rig
	var eye: Node2D = fido.get_part("ojo_izq")
	var before := eye.position
	pv.tappables[0].tap()  # el sol, arriba a la izquierda
	assert_ne(eye.position, before, "Fido mira hacia lo que se tocó")
