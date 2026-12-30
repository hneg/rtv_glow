// Light added on top of a mesh's own surface, used as a material overlay:
// a steady glow that is strongest at the edges, or a band of light sweeping across.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform float brightness = 0.6;
uniform bool glint = false;

varying vec3 world_position;

void vertex() {
	float mesh_scale = max(length(MODEL_MATRIX[0].xyz), 0.001);
	VERTEX += NORMAL * 0.0005 / mesh_scale;   // keeps clear of the surface below
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float mask;
	if (glint) {
		float sweep = fract(dot(world_position, vec3(0.35, 0.5, 0.35)) - TIME * 0.4);
		mask = smoothstep(0.80, 0.90, sweep) * smoothstep(1.0, 0.90, sweep);
	} else {
		float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		mask = 0.12 + 0.88 * rim * rim;
	}
	ALBEDO = color.rgb * brightness;
	ALPHA = mask;
}
