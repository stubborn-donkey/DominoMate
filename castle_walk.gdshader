// 도전 창의 성(castle_walk.gd): 밖은 달빛, 안은 횃불. 밝기를 몇 단계로 끊어 도트 그림처럼 보이게 함
shader_type spatial;
render_mode unshaded;

const float GATE = 14.0;      // 성문의 z. 이보다 크면 바깥
const float STEP_Z = 3.2;     // 횃불 사이 거리
uniform vec3 col : source_color = vec3(.5);
uniform vec3 moon : source_color = vec3(.6, .6, .9);
uniform int pattern = 0;      // 0 민무늬 · 1 벽돌 · 2 체스판
uniform float beat = 0.0;     // 횃불 일렁임
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 c = col;
	if (pattern == 1) {
		vec2 uv = abs(wn.x) > .5 ? wp.zy : wp.xy;
		float line = floor(uv.y / .55);
		vec2 q = vec2(fract(uv.x / 1.3 + mod(line, 2.0) * .5), fract(uv.y / .55));
		float far = smoothstep(10.0, 18.0, length(CAMERA_POSITION_WORLD - wp));   // 멀면 줄눈이 자글거리지 않게
		if (q.x < .08 || q.y < .16) c *= mix(.62, .92, far);
		else if (fract(sin(line * 12.9 + floor(uv.x / 1.3 + mod(line, 2.0) * .5) * 78.2) * 437.5) > .7) c *= mix(1.16, 1.0, far);
	} else if (pattern == 2) {
		c *= mod(floor(wp.x / 1.1 + .5) + floor(wp.z / 1.1), 2.0) < .5 ? .62 : 1.12;
	}
	vec3 n = normalize(wn);
	vec3 lit;
	if (wp.z > GATE + .05) {
		float m = .34 + .5 * max(dot(n, normalize(vec3(-.55, .6, .6))), 0.0);
		lit = moon * floor(m * 7.0 + .5) / 7.0 * 1.35;
		float door = 1.0 - smoothstep(.5, 5.5, length(wp - vec3(0.0, .6, GATE)));   // 성문에서 새어 나오는 불빛
		lit += vec3(1.0, .5, .18) * floor(door * 5.0) / 5.0 * .8;
	} else {
		float t = 0.0;
		for (int i = 0; i < 5; i++) {
			float z = 12.0 - float(i) * STEP_Z;
			for (int s = -1; s <= 1; s += 2) {
				vec3 d = vec3(float(s) * 2.45, 2.5, z) - wp;
				float power = .92 + .08 * sin(beat * 5.0 + float(i) * 2.1 + float(s));
				t += power * (.35 + .65 * max(dot(n, normalize(d)), 0.0)) / (1.0 + dot(d, d) * .55);
			}
		}
		t = floor(min(t, 1.15) * 7.0 + .5) / 7.0;
		lit = vec3(.26, .17, .30) + vec3(1.25, .74, .40) * t;
		float king = 1.0 - smoothstep(.8, 4.2, length(wp - vec3(0.0, 2.2, .4)));
		lit += vec3(.85, .5, .16) * floor(king * 5.0) / 5.0 * .55;
	}
	ALBEDO = c * lit;
}
