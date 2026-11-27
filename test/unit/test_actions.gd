extends GutTest
## Acciones base de los cues: caminar, saltar, mirar, cara, rodar, aparecer.

const PAGE := Vector2(1000, 500)

var host: Node2D


func before_each() -> void:
	Motion.reduced = false
	host = Node2D.new()
	add_child_autofree(host)


func after_each() -> void:
	Motion.reduced = false


func _rig(id := "pipa") -> CharacterRig:
	var r := CharacterRig.new()
	r.character_id = id
	r.auto_quirks = false
	host.add_child(r)
	r.position = Vector2(100, 400)
	return r


func _sprite() -> Sprite2D:
	var s := Sprite2D.new()
	host.add_child(s)
	s.position = Vector2(100, 100)
	return s


func test_walk_to_moves_rig_to_fraction() -> void:
	var rig := _rig()
	Actions.run(host, rig, {"action": "walk_to", "x": 0.8, "time": 0.2}, PAGE, {})
	await wait_seconds(0.4)
	assert_almost_eq(rig.position.x, 800.0, 0.5)


func test_walk_to_moves_sprite_in_x_and_y() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "walk_to", "x": 0.5, "y": 0.6, "time": 0.2}, PAGE, {})
	await wait_seconds(0.4)
	assert_almost_eq(s.position, Vector2(500, 300), Vector2(0.5, 0.5))


func test_walk_to_tappable_keeps_center_anchor() -> void:
	var t := Tappable.new()
	t.size = Vector2(100, 100)
	host.add_child(t)
	Actions.run(host, t, {"action": "walk_to", "x": 0.5, "y": 0.5, "time": 0.2}, PAGE, {})
	await wait_seconds(0.4)
	assert_almost_eq(t.position, Vector2(450, 200), Vector2(0.5, 0.5))



func test_walk_to_tappable_with_rig_walks_then_rests() -> void:
	var t := Tappable.new()
	t.size = Vector2(100, 100)
	var rig := _rig("fido")
	t.rig = rig
	host.add_child(t)
	Actions.run(host, t, {"action": "walk_to", "x": 0.5, "time": 0.3}, PAGE, {})
	assert_eq(rig.state, &"caminar", "da pasos mientras se mueve")
	await wait_seconds(0.5)
	assert_eq(rig.state, &"idle", "y al llegar se queda quieto")

func test_jump_returns_to_ground() -> void:
	var s := _sprite()
	var tw := Actions.run(host, s, {"action": "jump", "time": 0.2}, PAGE, {})
	await wait_seconds(0.1)
	assert_lt(s.position.y, 100.0, "sube")
	await wait_seconds(0.4)
	assert_false(tw.is_running())
	assert_almost_eq(s.position.y, 100.0, 0.001)
	assert_almost_eq(s.scale, Vector2.ONE, Vector2(0.001, 0.001))


func test_roll_to_rotates_and_arrives() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "roll_to", "x": 0.5, "y": 0.6, "time": 0.4}, PAGE, {})
	await wait_seconds(0.2)
	assert_ne(s.rotation, 0.0, "gira a mitad de camino")
	await wait_seconds(0.4)
	assert_almost_eq(s.position, Vector2(500, 300), Vector2(0.5, 0.5))


func test_face_sets_state() -> void:
	var rig := _rig()
	Actions.run(host, rig, {"action": "face", "state": "sorpresa"}, PAGE, {})
	assert_eq(rig.state, &"sorpresa")


func test_face_on_tappable_acts_on_its_rig() -> void:
	var t := Tappable.new()
	var rig := _rig()
	t.rig = rig
	host.add_child(t)
	Actions.run(host, t, {"action": "face", "state": "triste"}, PAGE, {})
	assert_eq(rig.state, &"triste")


func test_look_at_moves_eyes_toward_target() -> void:
	var rig := _rig()
	var eye: Node2D = rig.get_part("ojo_izq")
	var before := eye.position
	var other := _sprite()
	other.position = Vector2(900, 400)
	Actions.run(host, rig, {"action": "look_at", "target": "otro"}, PAGE, {"otro": other})
	assert_ne(eye.position, before)


func test_look_at_unknown_target_is_harmless() -> void:
	var rig := _rig()
	var tw := Actions.run(host, rig, {"action": "look_at", "target": "nadie"}, PAGE, {})
	assert_not_null(tw)


func test_appear_fades_in() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "appear", "time": 0.2}, PAGE, {})
	assert_eq(s.modulate.a, 0.0)
	await wait_seconds(0.5)
	assert_almost_eq(s.modulate.a, 1.0, 0.001)
	assert_almost_eq(s.scale, Vector2.ONE, Vector2(0.001, 0.001))


func test_disappear_fades_out() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "disappear", "time": 0.2}, PAGE, {})
	await wait_seconds(0.5)
	assert_almost_eq(s.modulate.a, 0.0, 0.001)


func test_calm_mode_snaps() -> void:
	Motion.reduced = true
	var rig := _rig()
	Actions.run(host, rig, {"action": "walk_to", "x": 0.8, "time": 1.0}, PAGE, {})
	await wait_seconds(Actions.FADE + 0.1)
	assert_almost_eq(rig.position.x, 800.0, 0.5)
	var s := _sprite()
	Actions.run(host, s, {"action": "jump", "time": 0.5}, PAGE, {})
	for i in 10:
		await wait_process_frames(1)
		assert_eq(s.position.y, 100.0, "en calma no salta")
	var r := _sprite()
	Actions.run(host, r, {"action": "roll_to", "x": 0.5, "y": 0.6, "time": 1.0}, PAGE, {})
	await wait_seconds(Actions.FADE + 0.1)
	assert_almost_eq(r.position, Vector2(500, 300), Vector2(0.5, 0.5))
	assert_eq(r.rotation, 0.0, "en calma no gira")


func test_roll_to_ends_upright_in_whole_turns() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "roll_to", "x": 0.37, "y": 0.5, "time": 0.25}, PAGE, {})
	await wait_seconds(0.5)
	var turns := s.rotation / TAU
	assert_almost_eq(turns, roundf(turns), 0.001)
	assert_ne(s.rotation, 0.0)


func test_disappear_hides_node_after_fade() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "disappear", "time": 0.25}, PAGE, {})
	assert_true(s.visible)
	await wait_seconds(0.5)
	assert_false(s.visible)


func test_roll_tappable_keeps_center_and_pivot() -> void:
	var t := Tappable.new()
	t.size = Vector2(100, 100)
	host.add_child(t)
	Actions.run(host, t, {"action": "roll_to", "x": 0.5, "y": 0.5, "time": 0.25}, PAGE, {})
	await wait_seconds(0.5)
	assert_eq(t.pivot_offset, Vector2(50, 50))
	assert_almost_eq(t.position + t.size / 2.0, Vector2(500, 250), Vector2(0.5, 0.5))


func test_time_is_clamped() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "walk_to", "x": 0.5, "time": 0.01}, PAGE, {})
	await wait_seconds(0.1)
	assert_ne(s.position.x, 500.0, "no llega instantáneo: mínimo 0.25 s")


## Un rig que camina en x e y va en diagonal (no en "L") y da pasos todo el camino.
func test_walk_to_rig_moves_x_and_y_together() -> void:
	var rig := _rig()  # en (100, 400)
	var t := Actions.run(host, rig, {"action": "walk_to", "x": 0.8, "y": 0.2, "time": 1.0}, PAGE, {})
	t.pause()
	t.custom_step(0.5)
	assert_between(rig.position.x, 150.0, 750.0, "a mitad de camino en x")
	assert_between(rig.position.y, 125.0, 375.0, "y también a mitad en y")
	assert_eq(rig.state, &"caminar", "da pasos mientras va")
	t.custom_step(0.6)
	assert_almost_eq(rig.position, Vector2(800, 100), Vector2(0.5, 0.5), "llega")
	assert_eq(rig.state, &"idle", "y se queda quieto")
