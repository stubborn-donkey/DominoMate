shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 col : source_color;
uniform int tier; uniform float beat; uniform float power; uniform int element;
varying vec3 normal_world;
varying vec3 point;
void vertex() {
	normal_world = MODEL_NORMAL_MATRIX * NORMAL;
	point = VERTEX;
}
void fragment() {
	float l = dot(normalize(normal_world), normalize(vec3(-0.61, 0.92, 0.34)));
	ALBEDO = col.rgb * (l > 0.63 ? 1.0 : (l > 0.03 ? 0.71 : 0.41));
 vec3 q=floor(point*24.0+0.5)/24.0;
 float x=q.x/0.45;
 float y=q.y/1.4;
 float t=beat;
 float light=l>.63?1.0:(l>.03?.81:.55);
 vec3 pigment;
 if(element==0){
  float a=x+q.z*1.8+.12*sin(y*9.-t*11.);
  float crest=.61+.17*sin(a*8.+t*7.)+.12*cos(a*13.-t*10.)+.17*abs(x);
  float d=crest-y+.08*sin(a*19.+t*16.);
  pigment=mix(col.rgb,vec3(1.,.16,.035),.39)*light;
  if(d>-.10) pigment=vec3(.95,.045,.012)*light;
  if(d>.02) pigment=vec3(1.,.26,.012)*light;
  if(d>.2) pigment=vec3(1.,.66,.055)*light;
  if(d>.36) pigment=vec3(1.,.92,.37);
 }else if(element==1){
  float crest=.57+.18*sin(t*8.-1.)+.115*sin(x*3.1-t*9.)+.04*cos(x*6.+t*10.);
  float d=crest-y;
  pigment=mix(col.rgb,vec3(.29,.85,1.),.55)*light;
  if(d>-.025) pigment=vec3(.78,1.,1.);
  if(d>.045) pigment=vec3(.025,.74,1.)*light;
  if(d>.15) pigment=vec3(.015,.37,.99)*light;
  if(d>.36) pigment=vec3(.01,.16,.73)*light;
  if(abs(d-.24-.055*sin(x*4.+t*7.))<.022) pigment=vec3(.26,.92,1.);
 }else{
  float step_t=floor(t*12.);
  float wave=y*9.+q.z*1.3;
  x+=q.z*1.5;
  float zig=.35*(abs(fract(wave*.47+step_t*.31)*2.-1.)*2.-1.);
  float dist=min(abs(x-.44-zig),abs(x+.50+.24*cos(wave*2.2+step_t)));
  pigment=mix(col.rgb,vec3(1.,.48,.01),.56)*light;
  if(dist<.23) pigment=vec3(1.,.44,.005)*light;
  if(dist<.145) pigment=vec3(1.,.88,.01);
  if(dist<.085) pigment=vec3(1.,1.,.86);
 }
 if(element==3) pigment=mix(col.rgb,vec3(1.,.63,.13),.36)*light;
 float sweep=y-1.5*t+.23;
 if(tier==2){
  if(element==0 && pigment.g<.12) pigment=vec3(.27,.009,.035)*light;
  if(element==1 && pigment.g<.47) pigment=vec3(.008,.045,.35)*light;
  if(element==2 && pigment.g<.62) pigment=vec3(.045,.043,.11)*light;
  if(element==3) pigment=vec3(.25,.075,.105)*light;
  if(element==3 && abs(x)>.82 && abs(sweep)<.38) pigment=vec3(1.,.68,.13);
 }
 if(tier>0 && abs(sweep)<.055) pigment=mix(pigment,vec3(1.,.95,.64),.68);
 ALBEDO=mix(ALBEDO,pigment,power);
}
