shader_type canvas_item;
// Pieza que se dobla (BendPart): cada vértice gira alrededor del pivote (0,0)
// un ángulo que crece hacia la punta, así la pieza se curva en vez de girar
// rígida. Se pinta igual que el resto (painted_inc).

#include "res://art/shaders/painted_inc.gdshaderinc"

uniform float bend = 0.0;   // curva en la punta, radianes
uniform float sway = 0.0;   // balanceo propio, radianes
uniform float phase = 0.0;  // desfase del balanceo
uniform float reach = 100.0; // distancia del pivote a la punta

void vertex() {
	float t = clamp(length(VERTEX) / reach, 0.0, 1.0);
	float a = (bend + sway * sin(TIME * 1.3 + phase)) * t * t;
	VERTEX = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX;
}

void fragment() {
	COLOR = PAINTED(TEXTURE, UV, TEXTURE_PIXEL_SIZE) * COLOR;
}
