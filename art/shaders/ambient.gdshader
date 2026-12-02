// Ambiente leve de los fondos pintados. La máscara (<fondo>_amb.png) marca
// el agua en R (ondula 2 px como mucho a 0.4 Hz y brilla +6 %) y el pasto en
// G (se mece 1.5 px de lado; la máscara ya crece hacia las puntas). Los bordes
// de la máscara son suaves: el desplazamiento se apaga sin cortes.
shader_type canvas_item;

uniform sampler2D mask : filter_linear, repeat_disable;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

const float WATER_PX = 2.0;
const float GRASS_PX = 1.5;
const float W = 6.2831853 * 0.4;

void fragment() {
	vec4 m = texture(mask, UV);
	float t = TIME;
	vec2 off = m.r * WATER_PX * vec2(sin(t * W + UV.y * 70.0), 0.5 * cos(t * W + UV.x * 45.0));
	off.x += m.g * GRASS_PX * sin(t * 1.6 + UV.x * 25.0);
	vec4 c = texture(TEXTURE, UV + off * strength * TEXTURE_PIXEL_SIZE);
	c.rgb *= 1.0 + 0.06 * m.r * strength * (0.5 + 0.5 * sin(t * W + UV.x * 90.0 - UV.y * 30.0));
	COLOR = c * COLOR;
}
