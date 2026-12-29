shader_type canvas_item;
render_mode unshaded;

void fragment() {
	// 저해상도 색 번짐으로 영상 가장자리의 명암만 이어 준다.
	vec2 uv = floor(UV * vec2(60.,34.)) / vec2(60.,34.);
	vec3 sum = vec3(0.);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			sum += texture(TEXTURE, uv + vec2(float(x),float(y)) * vec2(0.025,0.044)).rgb;
		}
	}
	COLOR = vec4(sum * (0.42/9.) + vec3(0.03,0.02,0.045),1.);
}
