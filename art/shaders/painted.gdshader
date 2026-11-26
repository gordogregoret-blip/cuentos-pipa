shader_type canvas_item;
// Aspecto "pintado a mano" para las piezas vectoriales de los personajes:
// luz suave de arriba, sombra interior cerca del borde (volumen) y grano de
// papel muy sutil, para que combinen con los fondos de acuarela.

uniform float light : hint_range(0.0, 0.3) = 0.10;   // cuánto más clara arriba que abajo
uniform float rim : hint_range(0.0, 0.4) = 0.16;     // oscurecido junto al contorno
uniform float rim_px = 9.0;                           // ancho del oscurecido, en píxeles de textura
uniform float grain : hint_range(0.0, 0.15) = 0.035; // grano de papel

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.01) {
		vec2 px = TEXTURE_PIXEL_SIZE * rim_px;
		float inside = texture(TEXTURE, UV + vec2(px.x, 0.0)).a
			* texture(TEXTURE, UV - vec2(px.x, 0.0)).a
			* texture(TEXTURE, UV + vec2(0.0, px.y)).a
			* texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		float shade = mix(1.0 + light, 1.0 - light, UV.y);
		shade *= mix(1.0 - rim, 1.0, inside);
		float g = (hash(floor(UV / TEXTURE_PIXEL_SIZE / 2.0)) - 0.5) * grain;
		c.rgb = clamp(c.rgb * shade + g, 0.0, 1.0);
	}
	COLOR = c * COLOR;
}
