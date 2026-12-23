shader_type canvas_item;

// Bend only the trailing silhouette of the original pixel art. These masks
// are in texture space so mirroring the combatant mirrors the cloth too.
uniform bool is_wing = false;
uniform float sway : hint_range(-1.0, 1.0) = 0.0;
varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

void fragment() {
	float left_edge = 1.0 - smoothstep(0.08, is_wing ? 0.46 : 0.42, UV.x);
	float detail = is_wing
		? (1.0 - smoothstep(0.31, 0.57, UV.y))
		: smoothstep(0.51, 0.80, UV.y);
	vec2 motion = is_wing ? vec2(0.006, 0.018) : vec2(0.022, 0.007);
	vec2 pos = UV - motion * sway * left_edge * detail;
	COLOR = texture(TEXTURE, pos) * sprite_tint;
}
