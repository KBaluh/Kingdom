shader_type canvas_item;
// The level's painting as if seen through moving water: a slow wobble and
// caustic light that dances on the upper part of the scene.

// Size of the painting in play field pixels, whatever its resolution:
// keeps the wobble and the caustics the same size on every level.
uniform vec2 field_size = vec2(1366.0, 1024.5);
// How far the water bends the picture, in pixels.
uniform float wobble = 1.6;
// Brightness of the caustic light; 0 turns it off.
uniform float caustics = 0.12;
uniform vec4 light_color : source_color = vec4(0.75, 0.95, 1.0, 1.0);

// Network of thin bright lines, like sunlight through waves: bright where
// two warped wave fields cancel each other out. Always 0..1.
float caustic(vec2 p, float t) {
	float a = sin(p.x + 1.5 * sin(p.y * 1.3 + t) + t * 0.7);
	float b = sin(p.y * 1.1 + 1.5 * sin(p.x * 0.9 - t * 1.1) - t * 0.5);
	return pow(clamp(1.0 - abs(a + b) * 0.5, 0.0, 1.0), 8.0);
}

// The node's modulate: COLOR in fragment() already has the texture in it.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 px = UV * field_size;
	float t = TIME;
	vec2 bend = vec2(
		sin(px.y * 0.021 + t * 1.1) + 0.5 * sin(px.y * 0.047 - t * 1.7),
		cos(px.x * 0.018 + t * 0.9) + 0.5 * cos(px.x * 0.039 + t * 1.3)) * wobble / 1.5;
	vec4 base = texture(TEXTURE, (px + bend) / field_size);

	// Light comes from above: strong near the surface, gone at the bottom.
	float depth = clamp(UV.y, 0.0, 1.0);
	float fade = 1.0 - smoothstep(0.05, 0.85, depth);
	float c = caustic(px / 30.0, t * 0.6);
	base.rgb += light_color.rgb * c * caustics * fade;
	COLOR = base * tint;
}
