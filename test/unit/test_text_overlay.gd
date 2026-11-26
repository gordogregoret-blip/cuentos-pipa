extends GutTest
## El texto del cuento no tapa la ilustración: sin panel opaco, letra con borde
## para leerse sobre el dibujo, arriba por defecto y abajo si la página lo pide.

const MINI := "res://test/fixtures/stories/mini"
const PlayerScene := preload("res://src/ui/StoryPlayer.tscn")

var p: StoryPlayer


func before_each() -> void:
	Store.save_path = "user://test_text_overlay.json"
	Store.data = SaveData.defaults()
	p = PlayerScene.instantiate()
	p.turn_time = 0.03
	p.narration_delay = 0.01
	add_child_autofree(p)


func test_panel_has_no_opaque_background() -> void:
	p.open(MINI)
	var sb := p.text_panel.get_theme_stylebox("panel")
	assert_true(sb is StyleBoxEmpty, "el texto va sin caja que tape el dibujo")


func test_text_has_outline_for_legibility() -> void:
	p.open(MINI)
	assert_gt(p.text_label.get_theme_constant("outline_size"), 0, "borde para leerse sobre cualquier fondo")


func test_text_sits_on_top_by_default() -> void:
	p.open(MINI)
	assert_eq(p.text_panel.anchor_top, 0.0)
	assert_eq(p.text_panel.anchor_bottom, 0.0)


func test_page_can_ask_for_text_at_bottom() -> void:
	p.open(MINI)
	p.data.page(p.state.current)["text_position"] = "bottom"
	p._show_page(&"none")
	assert_eq(p.text_panel.anchor_top, 1.0)
	assert_eq(p.text_panel.anchor_bottom, 1.0)
