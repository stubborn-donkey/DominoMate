shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;

// tools/palette/pal32.txt 순서와 snap.py의 밝기 가중치
const vec3 inks[32] = vec3[32](
	vec3(7.,4.,9.),
	vec3(23.,13.,14.),
	vec3(24.,16.,29.),
	vec3(32.,27.,35.),
	vec3(48.,26.,11.),
	vec3(43.,37.,47.),
	vec3(66.,42.,19.),
	vec3(62.,53.,65.),
	vec3(93.,55.,35.),
	vec3(108.,71.,62.),
	vec3(92.,85.,96.),
	vec3(109.,98.,113.),
	vec3(232.,50.,60.),
	vec3(222.,68.,44.),
	vec3(162.,100.,47.),
	vec3(129.,119.,131.),
	vec3(60.,140.,217.),
	vec3(186.,113.,36.),
	vec3(163.,130.,124.),
	vec3(58.,160.,255.),
	vec3(255.,107.,61.),
	vec3(164.,155.,152.),
	vec3(234.,140.,44.),
	vec3(134.,174.,205.),
	vec3(226.,169.,64.),
	vec3(245.,197.,66.),
	vec3(168.,219.,198.),
	vec3(250.,203.,66.),
	vec3(159.,224.,255.),
	vec3(229.,207.,161.),
	vec3(255.,240.,160.),
	vec3(250.,240.,206.)
);

void fragment() {
	vec3 rgb = textureLod(scene, SCREEN_UV, 0.).rgb * 255.;
	float best = 1e6;
	vec3 ink = inks[0];
	for (int i=0; i<32; i++) {
		vec3 delta = rgb - inks[i];
		float dist = dot(delta*delta,vec3(.30,.59,.11));
		if (dist < best) {
			best = dist;
			ink = inks[i];
		}
	}
	COLOR = vec4(ink/255.,1.);
}
