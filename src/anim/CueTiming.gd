class_name CueTiming
extends RefCounted
## Resuelve el ancla de cada cue: la palabra del texto narrado a la que se pega,
## o el punto relativo `at` (0..1) cuando no hay ancla o no se encuentra.

const _ACCENTS := {
	"á": "a", "à": "a", "ä": "a", "â": "a",
	"é": "e", "è": "e", "ë": "e", "ê": "e",
	"í": "i", "ì": "i", "ï": "i", "î": "i",
	"ó": "o", "ò": "o", "ö": "o", "ô": "o",
	"ú": "u", "ù": "u", "ü": "u", "û": "u",
}


## Minúsculas, sin tildes, solo letras y números (la ñ se conserva).
static func normalize(w: String) -> String:
	var out := ""
	for ch in w.to_lower():
		var c: String = _ACCENTS.get(ch, ch)
		var code: int = c.unicode_at(0)
		if (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or c == "ñ":
			out += c
	return out


## Un elemento por cue, en orden: {"word": int} si halló la palabra, {"at": float} si no.
## Cada búsqueda arranca después de la última palabra resuelta por ancla.
static func resolve(cues: Array, words: PackedStringArray) -> Array[Dictionary]:
	var norm: Array[String] = []
	for w in words:
		norm.append(normalize(w))
	var result: Array[Dictionary] = []
	var from: int = 0
	for cue in cues:
		var found: int = -1
		var on: String = normalize(str(cue.get("on", "")))
		if on != "":
			for i in range(from, norm.size()):
				if norm[i] == on:
					found = i
					break
		if found >= 0:
			result.append({"word": found})
			from = found + 1
		else:
			result.append({"at": float(cue.get("at", 0.0))})
	return result
