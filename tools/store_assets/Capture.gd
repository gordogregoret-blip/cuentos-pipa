extends Node
## Captura una pantalla de la app a PNG (para la ficha de Play y revisiones).
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 \
##     res://tools/store_assets/Capture.tscn -- --scene story --story res://stories/dino \
##     --page p1 --out build/store/p1.png [--wait 1.5] [--level simple] [--age 6]
## --at 1,3,5: además de la final, una captura a cada segundo de la lista
##     (build/store/p1_1.png, build/store/p1_3.png…), para revisar un guion animado.
## --movie true: no guarda PNG; corre `--wait` segundos y sale. Para grabar con
##     Movie Maker: godot … --write-movie p1.avi --fixed-fps 30 res://…/Capture.tscn
##     -- --scene story --page p1 --level cuento --wait 15 --movie true
##     (Movie Maker graba la ventana principal: sin --size, con --resolution).

var _args := {}


func _ready() -> void:
	var raw := OS.get_cmdline_user_args()
	var i := 0
	while i < raw.size():
		if raw[i].begins_with("--") and i + 1 < raw.size():
			_args[raw[i].substr(2)] = raw[i + 1]
			i += 2
		else:
			i += 1
	Store.save_path = "user://capture_save.json"
	Store.data = SaveData.defaults()
	Store.data["age"] = int(_args.get("age", "6"))
	if _args.has("level"):
		Store.data["settings"]["level"] = _args["level"]
	for key in ["calm", "easy_font"]:
		if _args.has(key):
			Store.data["settings"][key] = _args[key] == "true"
	# La app pausa el relato al perder el foco (bien en el celular). La ventana
	# de captura suele abrirse sin foco y el relato quedaría quieto: acá no se pausa.
	Audio.paused_changed.connect(func(is_paused: bool) -> void:
		if is_paused:
			Audio.resume_all.call_deferred())
	Audio.resume_all()
	# Si algo falla y _run no llega a quit(), igual se cierra.
	get_tree().create_timer(float(_args.get("wait", "1.2")) + 20.0).timeout.connect(func() -> void:
		push_error("captura: tiempo agotado")
		get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	var node: Node = CaptureScenes.make(String(_args.get("scene", "story")), _args)
	# --size WxH: se renderiza fuera de pantalla a ese tamaño exacto (sirve en
	# Windows, donde la ventana no puede ser más grande que el monitor).
	var target: Viewport = get_viewport()
	if _args.has("size"):
		var wh := String(_args["size"]).split("x")
		var sv := SubViewport.new()
		sv.size = Vector2i(int(wh[0]), int(wh[1]))
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sv.transparent_bg = false
		get_tree().root.add_child(sv)
		sv.add_child(node)
		target = sv
	else:
		get_tree().root.add_child(node)
	var out := String(_args.get("out", "build/capture.png"))
	var wait := float(_args.get("wait", "1.2"))
	var elapsed := 0.0
	for s in _stills():
		if s >= wait:
			break
		await get_tree().create_timer(s - elapsed).timeout
		elapsed = s
		await _save(target, "%s_%s.%s" % [out.get_basename(), String.num(s), out.get_extension()])
	await get_tree().create_timer(maxf(0.0, wait - elapsed)).timeout
	if _args.get("movie", "false") != "true":
		await _save(target, out)
	get_tree().quit()


## Segundos de `--at`, ordenados.
func _stills() -> Array[float]:
	var out: Array[float] = []
	for part in String(_args.get("at", "")).split(",", false):
		out.append(float(part))
	out.sort()
	return out


func _save(target: Viewport, path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := target.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("captura: ", path, " ", img.get_size())
