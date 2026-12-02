extends GutTest
## Piezas que se doblan (orejas, alas, colas) movidas por resortes: llegan un
## poco tarde al movimiento del cuerpo y se asientan solas.


func before_each() -> void:
	Motion.reduced = false


func after_each() -> void:
	Motion.reduced = false


func test_spring_converges() -> void:
	var s := Spring.new()
	for i in 180:
		s.step(1.0, 1.0 / 60.0)
	assert_almost_eq(s.value, 1.0, 0.01)


func test_spring_overshoots_a_little() -> void:
	var s := Spring.new()
	var peak := 0.0
	for i in 180:
		peak = maxf(peak, s.step(1.0, 1.0 / 60.0))
	assert_between(peak, 1.02, 1.3)


func test_bend_part_mesh_covers_texture() -> void:
	var img := Image.create(100, 200, false, Image.FORMAT_RGBA8)
	var part := BendPart.new()
	part.setup(ImageTexture.create_from_image(img), Vector2(-50, -200))
	add_child_autofree(part)
	var box := part.mesh.get_aabb()
	assert_eq(Rect2(box.position.x, box.position.y, box.size.x, box.size.y), Rect2(-50, -200, 100, 200))


func _rig(id: String) -> CharacterRig:
	var rig := CharacterRig.new()
	rig.character_id = id
	add_child_autofree(rig)
	return rig


func test_ears_are_bend_parts() -> void:
	var rig := _rig("oso")
	await wait_process_frames(1)
	assert_true(rig.get_part("oreja_izq") is BendPart)
	assert_true(rig.get_part("ojo_izq") is Sprite2D)
	assert_gt(rig.bend_parts().size(), 1)


func test_moving_rig_bends_ears_then_settles() -> void:
	var rig := _rig("oso")
	await wait_process_frames(2)
	var ear := rig.get_part("oreja_izq") as BendPart
	var t := create_tween()
	t.tween_property(rig, "position:x", 400.0, 0.2)
	await wait_seconds(0.1)
	assert_gt(absf(ear.bend), 0.02, "la oreja se queda atrás mientras se mueve")
	await wait_seconds(2.1)
	assert_lt(absf(ear.bend), 0.005, "y se asienta al parar")


func test_calm_mode_no_bend() -> void:
	Motion.reduced = true
	var rig := _rig("oso")
	await wait_process_frames(2)
	var ear := rig.get_part("oreja_izq") as BendPart
	var t := create_tween()
	t.tween_property(rig, "position:x", 400.0, 0.2)
	await wait_seconds(0.1)
	assert_eq(ear.bend, 0.0)
	assert_eq(float((ear.material as ShaderMaterial).get_shader_parameter("sway")), 0.0)
