shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color;
uniform float age;
void vertex(){
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
 vec2 p=(UV-.5)*2.;
 float d=length(p);
 float strength=1.-smoothstep(.03,1.,age);
 float glow=pow(max(0.,1.-d),2.);
 float ray=max(0.,1.-abs(p.y)*19.)*max(0.,1.-abs(p.x)*1.25);
 ALBEDO=mix(tint.rgb,vec3(1.,.97,.84),.68*(1.-smoothstep(.0,.36,d)));
 ALPHA=clamp(strength*(glow*1.32+ray*.62*(1.-smoothstep(.0,.44,age))),0.,1.);
}
