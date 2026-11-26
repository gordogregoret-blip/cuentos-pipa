extends GutTest
## Opción del panel de adultos: al terminar el relato de una página donde cambió
## el colgante, una voz dice "El colgante está X. Pipa está Y." (apagada por defecto).

const MINI := "res://test/fixtures/stories/mini"
const PlayerScene := preload("res://src/ui/StoryPlayer.tscn")

var p: StoryPlayer


func before_each() -> void:
	Store.save_path = "user://test_say_emotion.json"
	Store.data = SaveData.defaults()
	p = PlayerScene.instantiate()
	p.turn_time = 0.03
	p.narration_delay = 0.01
	add_child_autofree(p)


func _read_page() -> void:
	await wait_until(func() -> bool: return not p.is_transitioning() and p.narrator.is_running(), 3.0)
	for i in 80:
		if not p.narrator.is_running():
			break
		p.narrator.advance(0.2)


func test_off_by_default() -> void:
	assert_false(SaveData.defaults()["settings"]["say_emotion"])
	p.open(MINI)
	await _read_page()
	assert_eq(p.last_emotion_vo, "")


func test_on_says_the_pendant_phrase_after_narration() -> void:
	Store.data["settings"]["say_emotion"] = true
	p.open(MINI)
	await _read_page()
	assert_eq(p.last_emotion_vo, "res://audio/ui/pend_amarillo.ogg")


func test_every_color_has_a_phrase_to_record() -> void:
	var phrases: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/ui/phrases.json"))
	for color in Pendant.COLORS:
		assert_eq(phrases.get("pend_" + color, ""), Pendant.phrase(color))
