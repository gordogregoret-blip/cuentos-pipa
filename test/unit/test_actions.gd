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


# --- Vocabulario completo (etapa 2) ------------------------------------------

func _tappable(pos := Vector2(200, 100)) -> Tappable:
	var t := Tappable.new()
	t.size = Vector2(100, 100)
	t.pivot_offset = t.size / 2.0
	# El dibujo de adentro (lo que arma Tappable.setup): saltos y rebotes lo mueven a él.
	t._art = Control.new()
	t._art.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.add_child(t._art)
	host.add_child(t)
	t.position = pos
	return t


func _lift(rig: CharacterRig) -> Node2D:
	return rig.script_lift()


func test_turn_flips_scale_x() -> void:
	var s := _sprite()
	var tw := Actions.run(host, s, {"action": "turn"}, PAGE, {})
	await wait_seconds(0.1)
	assert_between(s.scale.x, -1.0, 1.0, "gira, no salta")
	await wait_seconds(0.3)
	assert_false(tw.is_running())
	assert_almost_eq(s.scale, Vector2(-1, 1), Vector2(0.001, 0.001))
	Actions.run(host, s, {"action": "turn"}, PAGE, {})
	await wait_seconds(0.4)
	assert_almost_eq(s.scale, Vector2(1, 1), Vector2(0.001, 0.001), "y vuelve a mirar al otro lado")


func test_open_scales_from_hinge() -> void:
	var t := _tappable()
	var hinge := t.get_global_transform() * Vector2(0, 50)
	Actions.run(host, t, {"action": "open", "time": 0.4}, PAGE, {})
	await wait_seconds(0.2)
	assert_almost_eq(t.get_global_transform() * Vector2(0, 50), hinge, Vector2(0.5, 0.5), "la bisagra no se mueve")
	await wait_seconds(0.4)
	assert_almost_eq(t.scale.x, 0.25, 0.001)
	assert_almost_eq(t.scale.y, 1.0, 0.001)
	assert_almost_eq(t.get_global_transform() * Vector2(0, 50), hinge, Vector2(0.5, 0.5), "borde izquierdo quieto")


func test_glow_adds_child_and_breathes() -> void:
	var t := _tappable()
	Actions.run(host, t, {"action": "glow"}, PAGE, {})
	var glow := t.get_node_or_null("Glow") as CanvasItem
	assert_not_null(glow, "aura hija")
	if glow == null:
		return
	assert_true(glow.show_behind_parent, "detrás del actor")
	assert_almost_eq(glow.modulate.a, 0.0, 0.01, "arranca invisible")
	await wait_seconds(1.0)
	var a1 := glow.modulate.a
	assert_gt(a1, 0.3)
	assert_lte(a1, 0.551)
	await wait_seconds(0.7)
	assert_ne(glow.modulate.a, a1, "respira")
	Actions.run(host, t, {"action": "glow"}, PAGE, {})
	assert_eq(t.get_children().filter(func(n: Node) -> bool: return n.name == "Glow").size(), 1, "una sola aura")


func test_glow_calm_is_steady() -> void:
	Motion.reduced = true
	var s := _sprite()
	Actions.run(host, s, {"action": "glow"}, PAGE, {})
	var glow := s.get_node_or_null("Glow") as CanvasItem
	assert_not_null(glow)
	if glow == null:
		return
	await wait_seconds(Actions.FADE + 0.1)
	assert_almost_eq(glow.modulate.a, 0.45, 0.001)
	await wait_seconds(0.8)
	assert_almost_eq(glow.modulate.a, 0.45, 0.001, "en calma no respira")


func test_hug_ends_next_to_target_and_happy() -> void:
	var rig := _rig()  # en (100, 400)
	var other := _sprite()
	other.position = Vector2(700, 400)
	Actions.run(host, rig, {"action": "hug", "target": "otro", "time": 0.3}, PAGE, {"otro": other})
	assert_eq(rig.state, &"caminar", "va caminando")
	await wait_seconds(0.6)
	assert_almost_eq(rig.position.x, 700.0 - 0.06 * PAGE.x, 0.5, "queda al lado, del lado de donde venía")
	assert_almost_eq(rig.position.y, 400.0, 0.5)
	assert_eq(rig.state, &"contento")


func test_fly_to_arcs_and_arrives() -> void:
	var rig := _rig()  # en (100, 400)
	var wing: Node2D = rig.get_part("brazo_der")
	var wing_rest := wing.rotation
	var t := Actions.run(host, rig, {"action": "fly_to", "x": 0.8, "y": 0.4, "time": 1.0}, PAGE, {})
	t.pause()
	t.custom_step(0.5)
	var k := (rig.position.x - 100.0) / 700.0
	var line_y := lerpf(400.0, 200.0, k)
	assert_between(rig.position.x, 150.0, 750.0, "a mitad de camino")
	assert_lt(rig.position.y, line_y - 20.0, "va en arco, por encima de la recta")
	t.custom_step(0.6)
	assert_almost_eq(rig.position, Vector2(800, 200), Vector2(0.5, 0.5), "llega")
	assert_almost_eq(wing.rotation, wing_rest, 0.001, "pliega las alas")
	assert_eq(rig.state, &"idle")


func test_fly_to_flaps_wings() -> void:
	var rig := _rig()
	var wing: Node2D = rig.get_part("brazo_der")
	var wing_rest := wing.rotation
	var t := Actions.run(host, rig, {"action": "fly_to", "x": 0.8, "time": 1.0}, PAGE, {})
	t.pause()
	var moved := false
	for i in 8:
		t.custom_step(0.1)
		moved = moved or absf(wing.rotation - wing_rest) > 0.1
	assert_true(moved, "aletea")


func test_scared_returns_to_rest() -> void:
	var rig := _rig()
	Actions.run(host, rig, {"action": "scared"}, PAGE, {})
	assert_eq(rig.state, &"esperar")
	var root := _lift(rig)
	var max_dx := 0.0
	for i in 20:
		await wait_seconds(0.03)
		max_dx = maxf(max_dx, absf(root.position.x))
	assert_gt(max_dx, 0.5, "tiembla")
	assert_lte(max_dx * rig.scale.x, 6.01, "temblor chico, 6 px como mucho")
	await wait_seconds(0.5)
	assert_eq(rig.state, &"idle", "vuelve")
	assert_almost_eq(root.position.x, 0.0, 0.001)
	assert_eq(rig.position, Vector2(100, 400), "sin moverse de lugar")


func test_scared_calm_does_not_shake() -> void:
	Motion.reduced = true
	var rig := _rig()
	Actions.run(host, rig, {"action": "scared"}, PAGE, {})
	assert_eq(rig.state, &"esperar")
	for i in 10:
		await wait_process_frames(1)
		assert_eq(_lift(rig).position.x, 0.0, "en calma no tiembla")


func test_two_cues_same_actor_end_at_rest() -> void:
	var rig := _rig()  # en (100, 400)
	Actions.run(host, rig, {"action": "walk_to", "x": 0.8, "time": 1.0}, PAGE, {})
	await wait_seconds(0.3)
	Actions.run(host, rig, {"action": "jump", "time": 0.4}, PAGE, {})
	var top := 0.0
	for i in 10:
		await wait_seconds(0.03)
		top = minf(top, _lift(rig).position.y)
	assert_lt(top * rig.scale.y, -40.0, "salta aunque esté caminando")
	await wait_seconds(1.0)
	assert_almost_eq(rig.position, Vector2(800, 400), Vector2(0.5, 0.5), "llega a destino")
	assert_almost_eq(_lift(rig).position.y, 0.0, 0.001, "y en el piso")
	assert_almost_eq(rig.scale, Vector2.ONE, Vector2(0.001, 0.001))


func test_two_cues_same_tappable_end_at_rest() -> void:
	var t := _tappable()
	Actions.run(host, t, {"action": "walk_to", "x": 0.5, "y": 0.5, "time": 0.6}, PAGE, {})
	await wait_seconds(0.4)
	Actions.run(host, t, {"action": "jump", "time": 0.6}, PAGE, {})
	await wait_seconds(1.0)
	assert_almost_eq(t.position, Vector2(450, 200), Vector2(0.5, 0.5), "llega a destino")
	assert_almost_eq((t.script_lift() as Control).position, Vector2.ZERO, Vector2(0.001, 0.001), "y en el piso")


func test_celebrate_dances_then_idles() -> void:
	var rig := _rig()
	Actions.run(host, rig, {"action": "celebrate", "time": 0.5}, PAGE, {})
	assert_eq(rig.state, &"bailar")
	await wait_seconds(0.8)
	assert_eq(rig.state, &"idle")


func test_wave_says_hi_for_a_second() -> void:
	var rig := _rig()
	Actions.run(host, rig, {"action": "wave"}, PAGE, {})
	assert_eq(rig.state, &"saludar")
	await wait_seconds(1.3)
	assert_eq(rig.state, &"idle")


func test_point_at_raises_arm_toward_target() -> void:
	var rig := _rig()
	var arm: Node2D = rig.get_part("brazo_der")
	var before := arm.rotation
	var other := _sprite()
	other.position = Vector2(900, 100)
	Actions.run(host, rig, {"action": "point_at", "target": "otro"}, PAGE, {"otro": other})
	await wait_seconds(0.4)
	assert_ne(arm.rotation, before)


func test_nod_and_shake_head_return_head_to_rest() -> void:
	for action in ["nod", "shake_head"]:
		var rig := _rig()
		var head: Node2D = rig.get_part("cabeza")
		var pos0 := head.position
		var rot0 := head.rotation
		Actions.run(host, rig, {"action": action}, PAGE, {})
		var moved := false
		for i in 15:
			await wait_seconds(0.04)
			moved = moved or head.position != pos0 or head.rotation != rot0
			assert_lte(absf(head.rotation - rot0), 0.0801, "giro chico")
		assert_true(moved, action + " mueve la cabeza")
		await wait_seconds(1.2)
		assert_almost_eq(head.position, pos0, Vector2(0.001, 0.001), action + " vuelve")
		assert_almost_eq(head.rotation, rot0, 0.001)


func test_move_to_moves_without_walking() -> void:
	var t := Tappable.new()
	t.size = Vector2(100, 100)
	var rig := _rig("fido")
	t.rig = rig
	host.add_child(t)
	Actions.run(host, t, {"action": "move_to", "x": 0.5, "y": 0.5, "time": 0.3}, PAGE, {})
	assert_eq(rig.state, &"idle", "no da pasos")
	await wait_seconds(0.5)
	assert_almost_eq(t.position, Vector2(450, 200), Vector2(0.5, 0.5))


func test_bounce_twice_in_place() -> void:
	var t := _tappable()
	var art := t.script_lift() as Control
	Actions.run(host, t, {"action": "bounce"}, PAGE, {})
	var ups := 0
	var was_up := false
	for i in 40:
		await wait_seconds(0.025)
		var up := art.position.y < -5.0
		if up and not was_up:
			ups += 1
		was_up = up
	await wait_seconds(0.5)
	assert_eq(ups, 2, "dos rebotes")
	assert_eq(t.position, Vector2(200, 100), "en el lugar")
	assert_almost_eq(art.position.y, 0.0, 0.001)


func test_grow_and_shrink_scale_from_rest() -> void:
	var s := _sprite()
	s.scale = Vector2(0.5, 0.5)
	s.set_meta("rest_scale", Vector2(0.5, 0.5))
	Actions.run(host, s, {"action": "grow", "time": 0.3}, PAGE, {})
	await wait_seconds(0.5)
	assert_almost_eq(s.scale, Vector2(0.625, 0.625), Vector2(0.001, 0.001), "1.25 por defecto")
	Actions.run(host, s, {"action": "shrink", "time": 0.3}, PAGE, {})
	await wait_seconds(0.5)
	assert_almost_eq(s.scale, Vector2(0.4, 0.4), Vector2(0.001, 0.001), "0.8 del tamaño original")
	Actions.run(host, s, {"action": "grow", "scale": 2.0, "time": 0.3}, PAGE, {})
	await wait_seconds(0.5)
	assert_almost_eq(s.scale, Vector2(1.0, 1.0), Vector2(0.001, 0.001))


func test_grow_keeps_turned_side() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "turn"}, PAGE, {})
	Actions.run(host, s, {"action": "grow", "time": 0.3}, PAGE, {})
	await wait_seconds(0.6)
	assert_almost_eq(s.scale, Vector2(-1.25, 1.25), Vector2(0.001, 0.001))


func test_wobble_sways_and_returns() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "wobble"}, PAGE, {})
	var widest := 0.0
	for i in 30:
		await wait_seconds(0.03)
		widest = maxf(widest, absf(s.rotation))
	assert_gt(widest, 0.03, "se balancea")
	assert_lte(widest, 0.0801, "0.08 rad como mucho")
	await wait_seconds(1.0)
	assert_almost_eq(s.rotation, 0.0, 0.001)


func test_hatch_wobbles_and_settles() -> void:
	var s := _sprite()
	Actions.run(host, s, {"action": "hatch"}, PAGE, {})
	var biggest := 1.0
	for i in 30:
		await wait_seconds(0.03)
		biggest = maxf(biggest, s.scale.x)
		assert_lte(absf(s.rotation), 0.0801)
	assert_gt(biggest, 1.05, "se infla")
	await wait_seconds(1.5)
	assert_almost_eq(s.scale, Vector2.ONE, Vector2(0.001, 0.001))
	assert_almost_eq(s.rotation, 0.0, 0.001)


func test_calm_mode_skips_shakes_and_bounces() -> void:
	Motion.reduced = true
	var s := _sprite()
	for action in ["wobble", "hatch", "bounce", "nod"]:
		Actions.run(host, s, {"action": action}, PAGE, {})
	for i in 10:
		await wait_process_frames(1)
		assert_eq(s.rotation, 0.0)
		assert_eq(s.position, Vector2(100, 100))
		assert_eq(s.scale, Vector2.ONE)


# --- Capa propia del guion (review ronda 1) -----------------------------------

## Un cue con `do: [jump, walk_to]`: empezar a caminar (estado caminar, que
## reinicia el cuerpo del rig) no le borra el salto.
func test_jump_then_walk_in_same_cue_keeps_the_jump() -> void:
	var rig := _rig()  # en (100, 400)
	Actions.run(host, rig, {"action": "jump", "time": 0.5}, PAGE, {})
	Actions.run(host, rig, {"action": "walk_to", "x": 0.8, "time": 0.8}, PAGE, {})
	var top := 0.0
	for i in 15:
		await wait_seconds(0.03)
		top = minf(top, _lift(rig).position.y)
	assert_lt(top * rig.scale.y, -40.0, "el salto llega a su altura")
	await wait_seconds(1.0)
	assert_almost_eq(rig.position, Vector2(800, 400), Vector2(0.5, 0.5), "termina en el destino")
	assert_almost_eq(_lift(rig).position.y, 0.0, 0.001, "y en el piso")


## La sombra no salta: el guion levanta el cuerpo, no al rig entero.
func test_rig_shadow_stays_on_ground_during_jump() -> void:
	var rig := _rig()
	var shadow := rig.get_node("Sombra") as Node2D
	var ground := shadow.global_position
	Actions.run(host, rig, {"action": "jump", "time": 0.5}, PAGE, {})
	var top := 0.0
	for i in 10:
		await wait_seconds(0.03)
		top = minf(top, _lift(rig).position.y)
		assert_eq(shadow.global_position, ground, "la sombra queda en el piso")
	assert_lt(top, -40.0, "mientras el cuerpo sube")
	assert_false(shadow.get_parent() == _lift(rig), "la sombra no cuelga de la capa del guion")


func test_rig_walk_to_keeps_face_set_mid_walk() -> void:
	var r := _rig()
	r.walk_to(300.0, 0.3)
	r.set_state(&"contento")
	await wait_seconds(0.5)
	assert_eq(r.state, &"contento", "el fin de la caminata no pisa la cara")
	r.walk_to(100.0, 0.3)
	await wait_seconds(0.5)
	assert_eq(r.state, &"idle", "una caminata sola termina en idle")


# --- Anticipación y rebote (cuentos pintados, Task 4) -----------------------

func _min_max_scale_y(node: CanvasItem, secs: float) -> Vector2:
	var lo := INF
	var hi := -INF
	var steps := int(secs / 0.02)
	for i in steps:
		await wait_seconds(0.02)
		var sy: float = (node.get("scale") as Vector2).y
		lo = minf(lo, sy)
		hi = maxf(hi, sy)
	return Vector2(lo, hi)


func test_jump_anticipates_with_squash() -> void:
	var rig := _rig()
	var lift := rig.script_lift()
	Actions.run(host, rig, {"action": "jump", "time": 0.8}, PAGE, {})
	await wait_seconds(0.05)
	assert_lt(lift.scale.y, 0.99, "se agacha antes de subir")
	assert_gt(lift.position.y, -6.0, "todavía en el piso")
	await wait_seconds(1.2)
	assert_almost_eq(lift.scale, Vector2.ONE, Vector2(0.01, 0.01))


func test_bounce_squashes_on_landing() -> void:
	var t := _tappable()
	var art := t.script_lift() as Control
	Actions.run(host, t, {"action": "bounce", "time": 0.7}, PAGE, {})
	var r: Vector2 = await _min_max_scale_y(art, 0.9)
	assert_lt(r.x, 0.97, "se aplasta al tocar el piso")
	await wait_seconds(0.3)
	assert_almost_eq(art.scale, Vector2.ONE, Vector2(0.01, 0.01))


func test_scared_stretches_up() -> void:
	var rig := _rig()
	var lift := rig.script_lift()
	Actions.run(host, rig, {"action": "scared"}, PAGE, {})
	var r: Vector2 = await _min_max_scale_y(lift, 0.4)
	assert_gt(r.y, 1.03, "se estira del susto")
	await wait_seconds(1.5)
	assert_almost_eq(lift.scale, Vector2.ONE, Vector2(0.01, 0.01))


func test_fly_to_ground_lands_with_squash() -> void:
	var rig := _rig()
	var lift := rig.script_lift()
	Actions.run(host, rig, {"action": "fly_to", "x": 0.5, "y": 0.8, "time": 0.4}, PAGE, {})
	await wait_seconds(0.38)
	var r: Vector2 = await _min_max_scale_y(lift, 0.4)
	assert_lt(r.x, 0.97, "aterriza aplastándose")
	await wait_seconds(0.3)
	assert_almost_eq(lift.scale, Vector2.ONE, Vector2(0.01, 0.01))


func test_calm_jump_no_squash() -> void:
	Motion.reduced = true
	var rig := _rig()
	var lift := rig.script_lift()
	Actions.run(host, rig, {"action": "jump", "time": 0.4}, PAGE, {})
	var r: Vector2 = await _min_max_scale_y(lift, 0.5)
	assert_eq(r, Vector2.ONE)


func test_breath_phase_differs() -> void:
	var a := _rig()
	var b := _rig("oso")
	await wait_process_frames(1)
	assert_ne(a.breath_delay, b.breath_delay, "no respiran todos a la vez")
	assert_between(a.breath_delay, 0.0, CharacterRig.BREATH_SECONDS)
