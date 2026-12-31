shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 col : source_color;
uniform bool vertex_colors = false;
uniform bool court_shadow = false;
uniform bool chipped = false;
uniform bool bishop = false;
varying vec3 normal_world;
varying vec3 point;
void vertex() {
	normal_world = MODEL_NORMAL_MATRIX * NORMAL;
	point = VERTEX;
}
void fragment() {
	float l = dot(normalize(normal_world), normalize(vec3(-0.61, 0.92, 0.34)));
	ALBEDO = (vertex_colors ? COLOR.rgb : col.rgb) * (l > 0.63 ? 1.0 : (l > 0.03 ? 0.71 : 0.41));
	if (court_shadow) {
		float edge = point.y - point.x*.46;
		ALBEDO *= edge > 1.37 ? .84 : (edge > 1.23 ? .69 : .51);
	}
	if (bishop && point.y > 1.064 && abs(point.x - (point.y - 1.078) * 0.73) < 0.033) {
		ALBEDO = vec3(0.075, 0.075, 0.13);
	}
	// Local coordinates keep the split on the same facet during recoil.
	if (chipped && point.y > 0.09 && point.y < 0.91) {
		vec2 p = floor(point.xy * 22.0);
		float seam = p.y < 7.0 ? 4.0 - p.y : (p.y < 12.0 ? p.y - 9.0 : 14.0 - p.y);
		if (abs(p.x - seam) < 0.5 || (p.y > 9.0 && p.y < 15.0 && p.x == 11.0 - p.y)) {
			ALBEDO = vec3(0.031, 0.013, 0.035);
		} else if (p.x == seam + 1.0) {
			ALBEDO = mix(ALBEDO, vec3(1.0, 0.76, 0.41), 0.55);
		}
	}
}
