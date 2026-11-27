extends GutTest
## CueTiming: resuelve la palabra ancla de cada cue dentro del texto narrado.

func test_anchor_found() -> void:
	var words := PackedStringArray(["Pipa", "juega.", "¡Clic!", "La", "puerta"])
	var r: Array[Dictionary] = CueTiming.resolve([{"on": "clic", "at": 0.9}], words)
	assert_eq(r, [{"word": 2}] as Array[Dictionary])


func test_repeated_anchor_takes_next_occurrence() -> void:
	var words := PackedStringArray(["pum,", "pum,", "pum,", "y", "frena"])
	var cues: Array = [{"on": "pum", "at": 0.1}, {"on": "pum", "at": 0.2}, {"on": "pum", "at": 0.3}]
	var r: Array[Dictionary] = CueTiming.resolve(cues, words)
	assert_eq(r, [{"word": 0}, {"word": 1}, {"word": 2}] as Array[Dictionary])


func test_missing_anchor_falls_back_to_at() -> void:
	var words := PackedStringArray(["Pipa", "juega."])
	var r: Array[Dictionary] = CueTiming.resolve([{"on": "rodando", "at": 0.35}], words)
	assert_eq(r, [{"at": 0.35}] as Array[Dictionary])


func test_no_on_uses_at() -> void:
	var words := PackedStringArray(["Pipa", "juega."])
	var r: Array[Dictionary] = CueTiming.resolve([{"at": 0.2}], words)
	assert_eq(r, [{"at": 0.2}] as Array[Dictionary])


func test_normalize() -> void:
	assert_eq(CueTiming.normalize("¡Brilla!"), "brilla")
	assert_eq(CueTiming.normalize("Árbol"), "arbol")
