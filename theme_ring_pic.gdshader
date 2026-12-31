shader_type canvas_item;
// 도트 그림을 어중간한 크기로 늘려도 점 크기가 고르게 보이게 한다.
// 점 안쪽은 원래 색 그대로, 점과 점 사이의 화면 한 칸만 섞는다.
varying vec4 tone;

void vertex() {
	tone = COLOR;
}

void fragment() {
	vec2 at = UV / TEXTURE_PIXEL_SIZE;
	vec2 wide = clamp(fwidth(at), 0.0001, 1.0);
	vec2 seam = floor(at + 0.5);
	at = seam + clamp((at - seam) / wide, -0.5, 0.5);
	COLOR = texture(TEXTURE, at * TEXTURE_PIXEL_SIZE) * tone;
}
