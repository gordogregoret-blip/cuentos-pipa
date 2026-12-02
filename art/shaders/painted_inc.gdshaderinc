// Aspecto pintado compartido (painted, bend, ambient): luz suave de arriba,
// volumen leve junto al borde, grano de papel y la luz de la escena.
// El color de la escena es global: lo fija PageView con el color medio del fondo.

global uniform vec4 scene_tint;
global uniform float tint_amount;

uniform float light : hint_range(0.0, 0.3) = 0.05;
uniform float rim : hint_range(0.0, 0.4) = 0.05;
uniform float rim_px = 9.0;
uniform float grain : hint_range(0.0, 0.15) = 0.02;

float painted_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Godot no deja pasar TEXTURE a una función: el muestreo va en una macro.
#define PAINTED_INSIDE(T, uv, px) (texture(T, uv + vec2(px.x, 0.0)).a * texture(T, uv - vec2(px.x, 0.0)).a * texture(T, uv + vec2(0.0, px.y)).a * texture(T, uv - vec2(0.0, px.y)).a)
#define PAINTED(T, uv, texel) painted_shade(texture(T, uv), PAINTED_INSIDE(T, uv, (texel * rim_px)), uv, texel)

vec4 painted_shade(vec4 c, float inside, vec2 uv, vec2 texel) {
	if (c.a > 0.01) {
		float shade = mix(1.0 + light, 1.0 - light, uv.y);
		shade *= mix(1.0 - rim, 1.0, inside);
		float g = (painted_hash(floor(uv / texel / 2.0)) - 0.5) * grain;
		vec3 col = c.rgb * shade + g;
		// Multiplica por el color del ambiente normalizado a su brillo (tiñe sin
		// oscurecer) y empuja apenas hacia el aire de la escena.
		vec3 t = scene_tint.rgb / max(0.001, dot(scene_tint.rgb, vec3(0.333)));
		col = mix(col, col * t, tint_amount);
		col = mix(col, scene_tint.rgb, tint_amount * 0.12);
		c.rgb = clamp(col, 0.0, 1.0);
	}
	return c;
}
