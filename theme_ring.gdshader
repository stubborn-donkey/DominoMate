shader_type canvas_item;
// 테마 회전판의 둥근 돌판. 모형이 돋보이도록 채도를 낮게 둔다. 원근이 있는 원을 도트 한 점씩 계산해 그린다.
uniform vec2 view = vec2(480.0, 270.0);
uniform float horizon = 58.0;
uniform float drop = 122.0;
uniform float deep = 3.0;
uniform float radius = 325.0;
uniform float turn = 0.0;
const float EDGE = 1.10;
varying float shown;   // 서서히 사라질 때의 투명도

void vertex() {
	shown = COLOR.a;
}

float reach(vec2 p) {   // 판 한가운데에서 떨어진 거리 (1 = 땅들이 선 고리)
	float s = (p.y - horizon) / drop;
	if (s <= 0.02) return 9.0;
	return length(vec2((p.x - view.x * 0.5) / (radius * s), 1.0 - 2.0 * (1.0 / s - 1.0) / deep));
}

vec4 paint(vec2 p) {
	float r = reach(p);
	if (r > EDGE) {   // 판의 옆면: 몇 점 위에 판이 있으면 두께로 칠함
		if (reach(p - vec2(0.0, 1.0)) <= EDGE) return vec4(0.36, 0.31, 0.30, 1.0);
		if (reach(p - vec2(0.0, 6.0)) <= EDGE) return vec4(0.19, 0.16, 0.18, 1.0);
		if (reach(p - vec2(0.0, 8.0)) <= EDGE) return vec4(0.09, 0.06, 0.11, 1.0);
		return vec4(0.0);
	}
	float s = (p.y - horizon) / drop;
	vec2 q = vec2((p.x - view.x * 0.5) / (radius * s), 1.0 - 2.0 * (1.0 / s - 1.0) / deep);
	float a = atan(q.x, q.y) / TAU + turn;
	float cell = mod(floor(a * 24.0 + 0.5) + floor(r * 5.0), 2.0);
	vec3 c = mix(vec3(0.175, 0.160, 0.195), vec3(0.225, 0.205, 0.245), cell);
	if (r > 1.03) c = vec3(0.215, 0.185, 0.200);
	if (r > 1.077) c = vec3(0.375, 0.325, 0.305);
	if (abs(r - 1.03) < 0.008) c = vec3(0.13, 0.08, 0.12);
	if (r > 1.03 && r < 1.077 && abs(fract(a * 24.0 + 0.5) - 0.5) < 0.06) c = vec3(0.56, 0.49, 0.37);
	return vec4(c * mix(0.55, 1.0, smoothstep(0.25, 1.0, s)), 1.0);
}

void fragment() {
	vec2 p = floor(UV * view) + 0.5;
	if (p.y < horizon) discard;
	// 한 점 안을 네 번 재서 섞음: 먼 쪽의 가는 줄이 끊겨 보이지 않게
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		vec4 c = paint(p + vec2(i % 2 == 0 ? -0.25 : 0.25, i < 2 ? -0.25 : 0.25));
		sum += vec4(c.rgb * c.a, c.a);
	}
	if (sum.a < 0.5) discard;
	COLOR = vec4(sum.rgb / sum.a, sum.a * 0.25 * shown);
}
