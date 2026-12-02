extends SceneTree
## Vuelca CharacterDefs a tools/art/rigs.json para que paint_cast.py pinte y
## corte las piezas con la misma geometría que usa el juego (sin copiarla).
## Uso: godot --headless -s tools/art/dump_rigs.gd

const OUT := "res://tools/art/rigs.json"


func _init() -> void:
	var out := {}
	var ids: Array = []
	for v in CharacterDefs.CAST_IDS.values():
		if not v in ids:
			ids.append(v)
	for id in ids:
		var def := CharacterDefs.get_def(id)
		var parts: Array = []
		var offsets := {}
		for p: Dictionary in def.get("parts", []):
			var tex: String = String(p.get("tex", "")).get_file()
			var n := String(p["name"])
			var kind := "face" if n.begins_with("ojo_") or n == "boca" or n.begins_with("ceja_") else ""
			var pos: Vector2 = p.get("pos", Vector2.ZERO)
			parts.append({"name": n, "tex": tex, "pos": [pos.x, pos.y], "rot": float(p.get("rot", 0.0)),
				"mirror": bool(p.get("mirror", false)), "parent": String(p.get("parent", "")), "kind": kind,
				"hidden": bool(p.get("hidden", false))})
			if tex != "":
				var o := CharacterDefs.offset_for(tex)
				offsets[tex] = [o.x, o.y]
		out[id] = {"parts": parts, "offsets": offsets}
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  ", true) + "\n")
	f.close()
	print("rigs.json: ", ids)
	quit()
