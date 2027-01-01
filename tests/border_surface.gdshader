shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float tick;
uniform bool hot;
uniform bool slow_flow=false;
uniform bool surge;
varying vec2 p;
varying float crest;
vec2 hash(vec2 v){
	return fract(sin(vec2(dot(v,vec2(123.4,234.3)),dot(v,vec2(456.1,53.2))))*437.3);
}
float cracks(vec2 st){
	vec2 f=fract(st),i=floor(st);
	float a=9.,b=9.;
	for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){
		vec2 n=vec2(float(x),float(y));
		vec2 d=n+.15+.7*hash(i+n)-f;
		float l=dot(d,d);
		b=min(b,max(l,a));a=min(a,l);
	}
	return b-a;
}
void vertex(){
	p=VERTEX.xz;
	float w=sin(p.x*2.1+tick*3.)*.18+sin(p.x*4.2-tick*2.)*.08;
	float front=(tick-1.55)*5.7-2.3-.14*p.x*p.x+w;
	float u=p.y-front;
	crest=0.;
	if(!hot){
		if(surge){
			crest=exp(-u*u*.62)*(1.22+w*1.25);
			VERTEX.y+=crest-2.7*smoothstep(.2,1.9,u);
		}
		VERTEX.y+=.11*sin(3.6*p.y-6.*tick+p.x)+.06*cos(5.2*p.y-8.*tick-p.x);
	}else{
		if(slow_flow) VERTEX.y+=.084*sin(p.y*1.4-tick*.88+p.x*.6);
		else VERTEX.y+=.04*sin(3.*p.y-1.7*tick+p.x);
	}
}
void fragment(){
	float t=tick;
	vec2 uv=p;
	if(hot){
		if(slow_flow){t*=.36;uv*=vec2(.79,.45);}
		uv.y-=t*.35;
		uv+=.17*sin(uv.yx*3.+t)+.05*sin(uv.yx*6.1-t);
		float c=cracks(uv*.86);
		float v=sin(uv.x*2.+t)*sin(uv.y*2.4-t);
		float l=c+.12*v;
		ALBEDO=l<.036?vec3(1,.9,.38):l<.13?vec3(1,.42,.08):l<.21?vec3(.87,.16,.04):l<.32?vec3(.4,.12,.05):vec3(.16,.10,.15);
		if(slow_flow) ALBEDO=l<.017?vec3(1.,.67,.22):l<.074?vec3(1.,.32,.045):l<.19?vec3(.94,.075,.017):l<.31?vec3(.55,.043,.022):vec3(.165,.075,.10);
	}else{
		uv.y-=t*2.45;
		uv.x+=.25*sin(uv.y*2.+t);
		float c=cracks(uv*vec2(.85,2.1));
		float s=sin(uv.y*5.+uv.x*1.7+sin(uv.x*3.+t));
		float foam=crest+.42*s-.88*c+.23*sin(uv.x*18.+uv.y*12.);
		ALBEDO=foam>1.08?vec3(1.,1.,.94):foam>.64||c<.016?vec3(.6,.91,1.):s>.18?vec3(.29,.68,1.):vec3(.19,.47,.82);
	}
}
