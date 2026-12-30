// First half of the container outline: draws nothing, but marks the pixels the
// container covers in the stencil buffer, so silhouette.gdshader can stay outside them.
//
// The number in stencil_mode is replaced per container, see Highlighter.gd.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_draw_never, shadows_disabled;
stencil_mode write, compare_always, 1;

void vertex() {
	// A hair closer than the container's own surface, so it is not lost behind it.
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.999;
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
