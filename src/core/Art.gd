class_name Art
extends RefCounted
## Arte con calidad de libro: tools/art/paint.py deja una versión pintada
## <nombre>.png (mismo tamaño que el viewBox) al lado de cada .svg. Si existe,
## se usa esa; si no, el vector original. Los pivotes no cambian.


static func path(p: String) -> String:
	if p.get_extension() == "svg":
		var painted := p.get_basename() + ".png"
		if ResourceLoader.exists(painted):
			return painted
	return p


static func load_tex(p: String) -> Texture2D:
	var real := path(p)
	return load(real) as Texture2D if real != "" and ResourceLoader.exists(real) else null
