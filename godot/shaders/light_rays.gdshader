shader_type canvas_item;
render_mode blend_add;
// Shafts of sunlight that fan out from above the surface and slowly sway.

uniform vec4 color : source_color = vec4(0.6, 0.9, 1.0, 1.0);
uniform float strength = 0.22;
// Where the light comes from, in UV of this rect (y < 0 is above it).
uniform vec2 source = vec2(0.5, -0.25);
// Width over height of the rect, so the rays are not squashed.
uniform float aspect = 1.333;
// How far down the rays reach, in rect heights.
uniform float reach = 0.9;

void fragment() {
	vec2 d = (UV - source) * vec2(aspect, 1.0);
	float angle = atan(d.x, d.y);
	float t = TIME;
	float r = (0.5 + 0.5 * sin(angle * 23.0 + t * 0.31))
			* (0.5 + 0.5 * sin(angle * 37.0 - t * 0.23 + 1.3))
			* (0.6 + 0.4 * sin(angle * 9.0 + t * 0.11 + 2.1));
	r = pow(r, 1.6);
	// Brightest in the middle of the fan, fading with depth and to the sides.
	float side = 1.0 - smoothstep(0.25, 0.75, abs(angle));
	float fall = 1.0 - smoothstep(0.0, reach, UV.y);
	float breathe = 0.8 + 0.2 * sin(t * 0.5);
	COLOR = vec4(color.rgb * r * side * fall * strength * breathe, 1.0);
}
