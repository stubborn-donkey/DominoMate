shader_type spatial;
render_mode unshaded, cull_disabled;
uniform int region;
uniform vec2 half_board;

varying vec2 ground;
void vertex(){ground=VERTEX.xz;}
float hash(vec2 p){
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float noise2(vec2 p){
	vec2 f=fract(p), i=floor(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void fragment(){
	vec2 p=floor(ground*19.)/19.;
	float t=floor(TIME*10.)*.1;
	vec2 edge=abs(p)-half_board;
	float d=max(edge.x,edge.y);
	float shade=smoothstep(.5,2.4,d);
	vec3 col;
	if(region==0){
		float field=noise2(p*.86)+.28*noise2(p*3.9);
		float path=abs(d-2.25+.68*sin(p.y*1.32)+field*.69);
		col=field>.85?vec3(.197,.292,.178):field>.54?vec3(.152,.245,.163):vec3(.108,.191,.143);
		if(path<.54) col=field>.6?vec3(.32,.236,.178):vec3(.27,.2,.164);
		if(noise2(p*6.)>.79)col*=1.24;
		vec2 leaf=p+vec2(t*.48,t*.14+.28*sin(t+p.x));
		vec2 cell=floor(leaf*.56);
		vec2 local=fract(leaf*.56)-.5;
		if(hash(cell)>.57 && abs(local.x)+abs(local.y*1.6)<.071)col=vec3(.48,.48,.20);
	}else if(region==1){
		vec2 uv=p*vec2(.62,1.1);
		uv.x+=.5*mod(floor(uv.y),2.);
		float rock=hash(floor(uv));
		vec2 border=abs(fract(uv)-.5);
		col=mix(vec3(.153,.143,.204),vec3(.287,.263,.315),rock);
		if(border.x>.474 || border.y>.46)col*=.56;
		if(noise2(p*2.6)>.71)col*=.8;
		if(rock>.75 && abs(fract(uv).x-.45-.23*sin(p.y*6.))<.028)col*=.51;
		float span=max(half_board.y-1.08,.5);
		float run=p.y/span;
		float offset=edge.x-1.02-.81*(1.-run*run);
		if(abs(run)<1. && abs(offset)<.28){
			float link=p.y*2.15;
			vec2 local=vec2(offset,fract(link)-.5);
			float rim=length(local*vec2(mod(floor(link),2.)<.5?6.:11.,1.65));
			if(rim<1.22)col*=.34;
			if(rim>.47&&rim<1.)col=offset<-.033?vec3(.45,.414,.43):vec3(.24,.212,.254);
		}
	}else if(region==2){
		float wave=noise2(p*vec2(.85,3.8)+vec2(.21*t,.13*t));
		float water=noise2(p*.51-vec2(.07*t,0))+.21*wave;
		col=water>.73?vec3(.104,.31,.36):water>.45?vec3(.083,.24,.32):vec3(.071,.167,.246);
		vec2 walk=p*vec2(.87,1.21)+.17;
		if(abs(d-2.55)<.76 && hash(floor(walk))>.38 && max(abs(fract(walk.x)-.5),abs(fract(walk.y)-.5))<.44)col=mix(col,vec3(.26,.35,.33),.53);
		if(wave>.8 && water>.4)col+=vec3(.135,.18,.169);
	}else if(region==5){
		vec2 uv=p*.78;
		float marble=sin(dot(p,vec2(2.,4.))+noise2(p*1.9)*5.);
		col=mix(vec3(.15,.123,.19),vec3(.27,.225,.266),mod(floor(uv.x)+floor(uv.y),2.));
		if(marble>.92)col*=1.09;
		float runner=abs(edge.x-1.67);
		if(runner<.79){
			col=vec3(.334,.068,.134);
			if(abs(runner-.66)<.043 || abs(runner-.53)<.026)col=vec3(.63,.407,.19);
			float emblem=runner+abs(fract(p.y*.64)-.5)*1.56;
			if(abs(emblem-.36)<.044)col=vec3(.498,.209,.166);
		}
		if(hash(floor((p+vec2(0,t*.17))*8.))>.998)col+=vec3(.39,.29,.10);
	}else if(region==4){
		float rough=noise2(p*1.4)+.44*noise2(p*4.4);
		float depth=d-1.45+.78*rough+.36*sin(p.y*1.7+p.x);
		float river=abs(depth-1.78-.54*noise2(p*.74));
		float heat=noise2(p*vec2(.96,.63)-vec2(0,t*.16));
		float seam=abs(heat+.22*rough-.66);
		col=river<.78?vec3(.38,.075,.067):vec3(.095,.062,.099);
		if(river<.68)col=seam<.055?vec3(.82,.29,.108):seam<.16?vec3(.62,.127,.06):vec3(.27,.061,.075);
		else if(depth>.2)col=seam<.018?vec3(.41,.09,.073):rough>.94?vec3(.187,.104,.134):vec3(.126,.081,.116);
		if(depth<.12)col=vec3(.083,.05,.088);
	}else{
		vec2 drift=vec2(.116,-.033)*t;
		float cloud=noise2(p*vec2(.32,.51)-drift)*.59+noise2(p*.91-drift*1.34)*.29+noise2(p*2.32-drift)*.12;
		float mist=floor(smoothstep(.23,.85,cloud)*6.)/6.;
		col=mix(vec3(.13,.13,.225),vec3(.40,.425,.565),mist);
		float crag=d+.91*noise2(p*1.13)+.35*noise2(p*3.2);
		if(crag<2.12)col=crag<1.67?vec3(.085,.084,.15):vec3(.155,.155,.234);
		float flash=max(0.,1.-abs(mod(t,14.)-10.)*3.);
		col+=vec3(.077,.10,.16)*flash*mist;
	}
	ALBEDO=col*mix(.54,1.,shade);
}
