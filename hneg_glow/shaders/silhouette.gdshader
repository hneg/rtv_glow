// Second half of the container outline: a slightly inflated copy of the container,
// drawn only on pixels silhouette_mask.gdshader has not marked.
//
// Loose loot uses the simpler outline.gdshader, which shows the far side of an
// inflated mesh. That does not work for box shaped containers standing against a
// wall: their far side ends up inside the wall and there is no rim left to see.
//
// The number in stencil_mode is replaced per container, see Highlighter.gd.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;

uniform vec4 color : source_color = vec4(1.0);
uniform float brightness = 0.6;
uniform float thickness = 0.003;   // metres, up close
uniform bool pulse = false;
uniform bool rainbow = false;

const float PULL = 0.03;   // metres towards the camera, in front of adjoining walls and containers

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void vertex() {
	vec3 position = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Grow with distance so the rim does not get thinner than a pixel.
	float view_distance = length(position);
	position += normalize(MODELVIEW_NORMAL_MATRIX * NORMAL) * thickness * (1.0 + view_distance * 0.15);
	VERTEX = position * (1.0 - PULL / max(view_distance, 0.1));
}

void fragment() {
	ALBEDO = (rainbow ? hue(TIME * 0.2) : color.rgb) * brightness;
	ALPHA = pulse ? 0.5 + 0.5 * sin(TIME * 4.0) : 1.0;
}
