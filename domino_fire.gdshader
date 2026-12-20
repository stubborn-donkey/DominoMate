shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_back;
uniform float age;
uniform float seed;
varying vec3 entry;
varying vec3 ray;
void vertex(){
 entry=VERTEX;
 ray=normalize(inverse(mat3(MODELVIEW_MATRIX))*vec3(0.,0.,-1.));
}
void fragment(){
 float t=age;
 float lift=smoothstep(0.,.29,t);
 float width=(.21+.79*smoothstep(0.,.19,t))*(1.-smoothstep(.42,1.,t));
 float height=.13+lift*.99-.34*smoothstep(.58,1.,t);
 float intensity=0.;
 for(int i=0;i<24;i++){
  vec3 p=floor((entry+ray*(float(i)*.081)) * 20.+.5)/20.;
  float y=(p.y+.69)/height;
  if(y<-.04 || y>1.18) continue;
  float phase=seed*1.92-t*10.+y*5.;
  p.x+=.135*y*sin(phase)+.05*sin(p.z*11.+phase);
  p.z+=.09*y*cos(phase*1.35);
  float curl=sin(p.z*14.+y*6.-t*10.)*cos(p.x*11.-y*5.+t*9.);
  float crown=.13*sin(p.z*16.+seed+phase*.35)+.12*curl;
  float h=y+smoothstep(.23,.8,y)*crown;
  float core=1.-length(vec3(p.x/.36,p.z/.55,(h-.12)*2.12));
  core+=.12*curl-.16*y;
  for(int j=-1;j<=1;j++){
   float s=float(j);
   float bend=.36*s+.13*sin(phase+s*2.)*y;
   float top=1.05-.24*abs(s)+.115*sin(phase*.62+s*8.);
   float taper=max(.22,1.22-y/top);
   float rise=(y-.24)/(top-.24);
   float flame=1.-length(vec3((p.x-.17*s)/(.24*taper),(p.z-bend)/(.25*taper),rise+crown*.62));
   core=max(core,flame*.81);
  }
  float split=smoothstep(.36,.88,t)*(.36+.41*sin(phase*1.8+p.z*15.+p.x*7.));
  float d=core-.71*(1.-width)-split-.43*smoothstep(.76,1.,t);
  intensity=max(intensity,d);
 }
 if(intensity<.022)discard;
 vec3 color=vec3(.87,.024,.004);
 if(intensity>.115)color=vec3(1.,.102,.005);
 if(intensity>.235)color=vec3(1.,.37,.013);
 if(intensity>.39)color=vec3(1.,.73,.062);
 if(intensity>.70)color=vec3(1.,.97,.53);
 ALBEDO=color;
 ALPHA=1.-smoothstep(.74,1.,t);
}
