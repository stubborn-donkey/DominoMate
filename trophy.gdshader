// 우승 왕관: 밝은 면·중간·그늘 세 단계. 그늘은 붉은 쪽으로 물들여 금이 탁해지지 않게 하고, 정면을 스치는 면은 하얗게 반짝임
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 col : source_color;
uniform float shine = 0.0;
varying vec3 normal_world;
void vertex() {
	normal_world = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec3 n = normalize(normal_world);
	float l = dot(n, normalize(vec3(-0.5, 0.62, 0.72)));
	vec3 mid = col.rgb * vec3(0.84, 0.62, 0.58);
	vec3 dark = col.rgb * vec3(0.52, 0.27, 0.34);
	ALBEDO = l > 0.62 ? col.rgb : (l > 0.12 ? mid : dark);
	float glint = dot(n, normalize(vec3(-0.28, 0.22, 0.93)));
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.97, 0.80), glint > 0.965 ? shine : 0.0);
}
