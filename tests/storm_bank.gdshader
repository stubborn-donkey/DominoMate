shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float layer;
uniform float pulse;
uniform float heat;
float hash21(vec2 p){
	return fract(sin(dot(p,vec2(41.73,91.12)))*15364.52);
}
float fog(vec2 p){
	vec2 i=floor(p), a=fract(p);
	a=a*a*(3.-2.*a);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),a.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1)),a.x),a.y);
}
void fragment(){
	vec2 p=UV*vec2(13.,4.8)+layer*13.7;
	float billow=.58*fog(p)+.27*fog(p*2.42)+.11*fog(p*5.7)+.04*fog(p*12.);
	float depth=1.-UV.y+.51*(billow-.5);
	if(depth<.16) discard;
	float rim=1.-smoothstep(.16,.43,depth);
	float light=floor(6.*(.67*rim+.33*billow))/6.;
	vec3 base=mix(vec3(.15,.135,.23),vec3(.46,.45,.58),light);
	base*=1.-layer*.18;
	base+=vec3(.37,.08,.02)*rim*heat;
	base+=vec3(.44,.57,.87)*pulse*exp(-abs(UV.x-.56)*14.)*(.42+billow);
	ALBEDO=base;
}
