shader_type canvas_item;
// Piezas y objetos pintados a la acuarela (tools/art/): se los baña con la luz
// y el color del fondo de la página para que no parezcan pegados encima.

#include "res://art/shaders/painted_inc.gdshaderinc"

void fragment() {
	COLOR = PAINTED(TEXTURE, UV, TEXTURE_PIXEL_SIZE) * COLOR;
}
