extends GutTest
## Los personajes vectoriales llevan el shader "pintado" (volumen suave y grano
## de papel) para combinar con los fondos de acuarela.

func test_every_rig_sprite_uses_the_painted_shader() -> void:
	var rig := CharacterRig.new()
	rig.character_id = "pipa"
	add_child_autofree(rig)
	await wait_process_frames(1)
	var sprites := rig.find_children("*", "Sprite2D", true, false)
	assert_gt(sprites.size(), 3)
	for s in sprites:
		if s.name == "Sombra":
			continue  # la sombra es un degradé, no se pinta
		var m := (s as Sprite2D).material as ShaderMaterial
		assert_not_null(m, "%s sin material" % s.name)
		if m:
			assert_eq(m.shader, CharacterRig.PAINTED)


const MINI := "res://test/fixtures/stories/mini"


func test_tappable_art_uses_the_painted_shader() -> void:
	var data := StoryData.load_from(MINI)
	var t := Tappable.new()
	for pid in data.pages:
		var defs: Array = data.page(pid).get("tappables", [])
		for d in defs:
			if not String(d["art"]).begins_with("cast:"):
				t.setup(d, data, pid)
				add_child_autofree(t)
				var tr := t.find_children("*", "TextureRect", true, false)[0] as TextureRect
				assert_true(tr.material is ShaderMaterial)
				return
	fail_test("el fixture no tiene tocables con arte propio")


func test_decision_card_prefers_painted_art() -> void:
	assert_eq(DecisionCards.image_path("res://test/fixtures/art/pintada.svg"), "res://test/fixtures/art/pintada.png")


## Tinte de escena: los personajes y objetos toman el color medio del fondo.
func test_scene_tint_is_mean_color() -> void:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	for y in 4:
		for x in 4:
			img.set_pixel(x, y, Color(1, 0, 0) if x < 2 else Color(0, 0, 1))
	var c := PageView.scene_tint_of(ImageTexture.create_from_image(img))
	assert_almost_eq(c.r, 0.5, 0.05)
	assert_almost_eq(c.g, 0.0, 0.05)
	assert_almost_eq(c.b, 0.5, 0.05)


func test_page_sets_global_tint() -> void:
	# El render headless no devuelve los globales: se mira lo que la página fijó.
	var pv := PageView.new()
	add_child_autofree(pv)
	pv.build(StoryData.load_from(MINI), "p1")
	assert_eq(PageView.TINT_AMOUNT, 0.35)
	assert_ne(pv.scene_tint, Color.WHITE, "toma el color del fondo")


func test_shadow_is_soft_gradient() -> void:
	var rig := CharacterRig.new()
	rig.character_id = "pipa"
	add_child_autofree(rig)
	await wait_process_frames(1)
	var sh := rig.get_node_or_null("Sombra")
	assert_true(sh is Sprite2D, "la sombra es un degradé, no un polígono")
	if sh is Sprite2D:
		var g := (sh as Sprite2D).texture as GradientTexture2D
		assert_not_null(g)
		if g:
			assert_eq(g.fill, GradientTexture2D.FILL_RADIAL)


## Ambiente: agua y pasto se mueven apenas en los fondos que traen máscara
## (<fondo>_amb.png: R = agua, G = pasto).
const RIO := "res://test/fixtures/stories/mini/art/rio.svg"


func test_ambient_only_with_mask() -> void:
	var m := PageView.ambient_material(RIO)
	assert_true(m is ShaderMaterial, "fondo con máscara")
	if m:
		assert_eq(m.shader.resource_path, "res://art/shaders/ambient.gdshader")
		assert_not_null(m.get_shader_parameter("mask"))
	assert_null(PageView.ambient_material("res://test/fixtures/stories/mini/art/fondo.svg"))
	var pv := PageView.new()
	add_child_autofree(pv)
	pv.build(StoryData.load_from(MINI), "p1")
	assert_null((pv.get_node("Fondo") as TextureRect).material, "sin máscara, sin material")


func test_ambient_off_in_calm() -> void:
	Motion.reduced = true
	var m := PageView.ambient_material(RIO)
	Motion.reduced = false
	assert_not_null(m)
	if m:
		assert_eq(m.get_shader_parameter("strength"), 0.0)
	var on := PageView.ambient_material(RIO)
	if on:
		assert_eq(on.get_shader_parameter("strength"), 1.0)
