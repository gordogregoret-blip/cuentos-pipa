extends GutTest

const MINI := "res://test/fixtures/stories/mini"

var data: StoryData


func before_each() -> void:
	data = StoryData.load_from(MINI)


func after_each() -> void:
	Audio.stop_all()


func _tap(index: int, page := "p1") -> Tappable:
	var t := Tappable.new()
	t.setup(data.page(page)["tappables"][index], data, page)
	add_child_autofree(t)
	return t


func test_tap_emits_and_plays() -> void:
	var t := _tap(1)
	watch_signals(t)
	assert_true(t.tap())
	assert_signal_emitted(t, "tapped")
	assert_eq(get_signal_parameters(t, "tapped")[0]["flag"], "huella_1")
	assert_almost_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Voz")), -8.0, 0.01)


func test_locked_does_nothing() -> void:
	var t := _tap(0)
	watch_signals(t)
	t.locked = true
	assert_false(t.tap())
	assert_signal_not_emitted(t, "tapped")


func test_min_touch_size() -> void:
	var t := _tap(0)
	assert_true(t.custom_minimum_size.x >= 96 and t.custom_minimum_size.y >= 96)


func test_place_in_page() -> void:
	var t := _tap(1)
	t.place_in(Vector2(1920, 1080))
	assert_eq(t.position + t.size / 2.0, Vector2(0.5 * 1920, 0.7 * 1080))


func test_cast_art_uses_rig() -> void:
	var t := _tap(2)
	assert_not_null(t.rig, "cast:fido arma a Fido")


func test_hint_glow() -> void:
	var t := _tap(0)
	t.show_hint(true)
	assert_true(t.hint_visible())
	t.show_hint(false)
	assert_false(t.hint_visible())


func test_word_vo_path() -> void:
	var t := _tap(0)
	assert_eq(t.word_vo, MINI + "/vo/p1_tap_sol.ogg")


## La animación del toque mueve el dibujo de adentro, nunca al tocable: así
## no se pelea con el guion (que mueve, gira y escala al tocable).
func test_tap_anim_never_touches_the_tappable_itself() -> void:
	for kind in ["bounce", "wiggle", "hop", "spin", "grow", "float"]:
		var t := _tap(2)
		t.position = Vector2(300, 200)
		t.def = t.def.duplicate()
		t.def["anim"] = kind
		assert_true(t.tap())
		var moved := false
		for i in 30:
			await wait_process_frames(1)
			assert_eq(t.position, Vector2(300, 200), kind + ": no mueve al tocable")
			assert_eq(t.rotation, 0.0, kind + ": no lo gira")
			assert_eq(t.scale, Vector2.ONE, kind + ": no lo escala")
			var art: Control = t._art
			if art.position != Vector2.ZERO or art.rotation != 0.0 or art.scale != Vector2.ONE:
				moved = true
		assert_true(moved, kind + ": se anima el dibujo")
		assert_eq(t._art.pivot_offset, t._art.size / 2.0, kind + ": desde su centro")


func test_hotspot_is_invisible_but_tappable() -> void:
	# "hotspot": zona que se toca sobre algo pintado en el fondo (sin dibujo propio).
	var d: Dictionary = data.page("p1")["tappables"][0].duplicate()
	d["art"] = "hotspot"
	var t := Tappable.new()
	t.setup(d, data, "p1")
	add_child_autofree(t)
	assert_null(t.rig)
	assert_eq(t.find_children("*", "TextureRect", true, false).filter(
		func(n: Node) -> bool: return n != t._hint).size(), 0, "sin dibujo")
	assert_eq(t.mouse_filter, Control.MOUSE_FILTER_STOP)
	watch_signals(t)
	assert_true(t.tap())
	assert_signal_emitted(t, "tapped")
