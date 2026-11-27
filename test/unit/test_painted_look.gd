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
