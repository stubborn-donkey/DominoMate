shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float dawn : hint_range(0,1);
uniform float drift;
uniform vec2 area = vec2(480.,270.);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	if (abs(world.y)<.001) { NORMAL = (VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz; }
	vec2 p = (SCREEN_UV-.5)*area + vec2(240.,135.);
	float air = smoothstep(22.,58.,-world.z);
	float ray = p.x - drift*13. + p.y*.93;
	float opening = smoothstep(260.,435.,ray)*(1.-smoothstep(487.,625.,ray));
	float shafts = opening*(.6+.23*step(9.,abs(mod(ray,39.)-19.))+.17*step(21.,abs(mod(ray,51.)-25.)));
	float glow = max(0.,1.-length((p-vec2(362.+drift*13.,96.))/vec2(145.,139.)));
	vec3 sky = mix(vec3(.44,.55,.74),vec3(1.,.64,.28),dawn);
	float shade = 1.-.53*(1.-smoothstep(.45,1.,length((p-vec2(137.,31.))/vec2(191.,94.))));
	shade *= 1.-.44*smoothstep(120.,342.,length((p-vec2(248.,135.))*vec2(.93,1.24)));
	vec3 haze = sky*(glow*.44+shafts*.25)*smoothstep(17.,36.,-world.z);
	haze += sky*air*(world.z < -68. ? .57 : .16);
	EMISSION = haze*shade;
	ALBEDO = COLOR.rgb*shade*(1.-air*.8)*.66;
}
