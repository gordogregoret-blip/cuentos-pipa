class_name BendPart
extends MeshInstance2D
## Pieza del rig que se dobla (orejas, alas, colas): una malla subdividida que
## bend.gdshader curva desde el pivote (0,0) hacia la punta. Un resorte hace que
## llegue tarde al movimiento del cuerpo; además se balancea apenas sola.

const BEND := preload("res://art/shaders/bend.gdshader")
const GRID := 6  # cuadrados por lado: alcanza para curvar sin quiebres
const GAIN := 0.0006  # radianes por px/s de velocidad horizontal
const MAX_BEND := 0.35

## Curva actual (radianes en la punta).
var bend: float = 0.0:
	set(v):
		bend = v
		_mat.set_shader_parameter("bend", v)
## Amplitud del balanceo propio (radianes); en modo calma no se aplica.
var sway: float = 0.0
## Cuánto sigue al cuerpo (0 = nada).
var follow: float = 0.0
var spring := Spring.new()

var _mat := ShaderMaterial.new()


func _init() -> void:
	_mat.shader = BEND
	material = _mat


func setup(tex: Texture2D, offset: Vector2, phase: float = 0.0) -> void:
	texture = tex
	var size := tex.get_size()
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var reach := 1.0
	for j in GRID + 1:
		for i in GRID + 1:
			var uv := Vector2(float(i) / GRID, float(j) / GRID)
			var v := offset + uv * size
			verts.append(v)
			uvs.append(uv)
			reach = maxf(reach, v.length())
	for j in GRID:
		for i in GRID:
			var a := j * (GRID + 1) + i
			idx.append_array([a, a + 1, a + GRID + 1, a + 1, a + GRID + 2, a + GRID + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = m
	_mat.set_shader_parameter("reach", reach)
	_mat.set_shader_parameter("phase", phase)
	_mat.set_shader_parameter("sway", 0.0)


## Un paso: velocidad horizontal del cuerpo (px/s) → curva con retraso.
func drive(vel_x: float, delta: float) -> void:
	if not Motion.enabled():
		spring.reset()
		bend = 0.0
		_mat.set_shader_parameter("sway", 0.0)
		return
	_mat.set_shader_parameter("sway", sway)
	bend = clampf(spring.step(-vel_x * follow * GAIN, delta), -MAX_BEND, MAX_BEND)
