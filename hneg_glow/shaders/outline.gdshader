// Coloured rim around a mesh, used as a material overlay. The mesh is drawn again,
// slightly inflated and inside out, so only the part sticking out past the original shows.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform float brightness = 0.6;
uniform float thickness = 0.003;   // metres, up close
uniform bool pulse = false;
uniform bool rainbow = false;

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void vertex() {
	// Grow with distance so the rim does not get thinner than a pixel.
	float view_distance = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float mesh_scale = max(length(MODEL_MATRIX[0].xyz), 0.001);
	VERTEX += NORMAL * thickness * (1.0 + view_distance * 0.15) / mesh_scale;
}

void fragment() {
	ALBEDO = (rainbow ? hue(TIME * 0.2) : color.rgb) * brightness;
	ALPHA = pulse ? 0.5 + 0.5 * sin(TIME * 4.0) : 1.0;
}
