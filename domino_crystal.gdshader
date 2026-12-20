shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 col : source_color;
uniform bool bishop = false;
varying vec3 normal_world;
varying vec3 point;
void vertex() {
	normal_world = MODEL_NORMAL_MATRIX * NORMAL;
	point = VERTEX;
}
void fragment() {
	float l = dot(normalize(normal_world), normalize(vec3(-0.61, 0.92, 0.34)));
	ALBEDO = col.rgb * (l > 0.63 ? 1.0 : (l > 0.03 ? 0.71 : 0.41));

  vec2 st=floor(point.xy*32.)/32.;
  float b=st.x+st.y*.37;
  if(col.r<col.b*.2){
   if(b>.57 || b<-.02) ALBEDO*=1.48;
   if(b>.73 || b<-.18) ALBEDO*=1.45;
   if(abs(st.x)>.32 && abs(st.y-.71)<.48) ALBEDO*=1.35;
  }else{
   float r=abs(st.x)-.37+.13*abs(sin(st.y*10.+st.x*4.));
   if(r>0.) ALBEDO*=.46;
   if(abs(r)<.021 && (st.y<.46 || st.y>1.02)) ALBEDO=vec3(.95,.075,.01);
  }
  }
