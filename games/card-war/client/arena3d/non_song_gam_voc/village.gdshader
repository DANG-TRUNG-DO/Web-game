shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;

uniform float coverage = 1.0;
varying vec3 pos;
varying vec3 normal_world;
varying vec3 rest;

mat2 turn(float a){
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}

void vertex(){
	int k=int(UV2.x+.5);
	rest=VERTEX;
	vec3 p=VERTEX;
	vec3 n=NORMAL;
	float t=TIME;
	float gust=.56+.44*sin(t*1.86-p.x*.86-p.z*.43);
	float breeze=sin(t*2.9+p.z)*.19+gust;
	if(k==4 || k==5){
		// Flag hoist remains pinned even as the free edge curls.
		float phase=UV.x*8.3-t*4.6+p.x*.38;
		float amp=k==4 ? .28 : .094;
		p.z+=amp*UV.x*(sin(phase)+.35*sin(phase*1.67+UV.y));
		p.y+=amp*UV.x*(.34*cos(phase+UV.y)-.26);
		n.x-=.54*UV.x*cos(phase);
	} else if(k==6){
		p.x+=2.12*sin(t*.092+p.z*.09);
	} else if(k==7 || k==8 || k==9 || k==26){
		float swing=k==7 ? .013 : (k==8 ? .046 : (k==9 ? .213 : .12));
		p.x+=max(p.y,0.)*swing*breeze;
	} else if(k==10){
		p.y+=.026*sin(p.x*2.+t*1.8+p.z);
		p.x+=p.y*.12*gust;
	} else if(k==11){
		mat2 spin=turn(-t*.62);
		vec2 offset=spin*UV-UV;
		p+=vec3(.83646*offset.x,offset.y,-.54802*offset.x);
		vec3 axis=vec3(.83646,0.,-.54802);
		vec2 d=vec2(dot(n,axis),n.y);
		d=spin*d-d;
		n+=axis*d.x+vec3(0.,d.y,0.);
	} else if(k==12){
		p.x+=.36*sin(t*.48);
		p.y+=.039+.031*sin(t*1.63+.62*UV.x);
		p.z+=.131*sin(t*.61);
	} else if(k==13){
		float f=fract(t*1.27+UV.x);
		p.y+=.025+(.9+UV.y*.48)*(1.-f*f);
		p.x+=.34*f;
		p.z+=.29*f;
	} else if(k==14 || k==15){
		p.x+=.49*sin(t*.61);
		p.y+=.23*cos(t*.97)+.024*p.x*sin(t*.44);
		if(k==15){
			p.y+=UV.x*.224*sin(9.*UV.x-4.*t+UV.y);
			p.z+=UV.x*.22*cos(t*3.+UV.x*8.);
		}
	} else if(k==16 || k==17){
		if(k==17){
			float flap=.99*sin(t*4.6+UV.y);
			p.y+=abs(UV.x)*sin(flap);
			p.z+=UV.x*(cos(flap)-1.);
		}
		mat2 orbit=turn(t*.098);
		p.xz=orbit*p.xz;
		n.xz=orbit*n.xz;
		p.y+=.17*sin(t*1.25);
	} else if(k==18){
		p.y+=.22*sin(t*1.2+p.y*3.4);
		p.x+=.34*sin(t*.87+p.y);
	} else if(k==19 || k==29){
		float a=UV.x+t*.81;
		vec2 offset=vec2(UV.y,0.);
		p.xz+=turn(-a)*offset-offset+vec2(.39*sin(a),.36*cos(a));
		if(k==29) p.xz+=turn(-a)*vec2(0.,sin(t*8.+a)*.076);
	} else if(k==20){
		p+=vec3(.41*sin(t*1.47+UV.x),.107*cos(3.2*t+UV.x),.43*cos(t*1.54+UV.x));
	} else if(k==22){
		p.z+=.44*abs(UV.y)*sin(3.51*t);
	} else if(k==23 || k==30){
		bool grazing=rest.x<0.;
		float a=grazing ? .049+.126*sin(1.38*t) : .034*sin(1.066*t);
		vec2 delta=UV-vec2(0.,k==30 ? 4.:0.);
		delta=(turn(a)*delta-delta)*1.07;
		p+=vec3((grazing ? .925 : -.929)*delta.x,delta.y,.38*delta.x);
		if(k==30) p.y+=.059*sin(t*7.)*pow(max(sin(t*2.05),0.),4.);
	}
	pos=(MODEL_MATRIX*vec4(p,1.)).xyz;
	normal_world=mat3(MODEL_MATRIX)*n;
	VERTEX=p;
}

float hash(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p){
	vec2 a=floor(p);
	vec2 f=smoothstep(0.,1.,fract(p));
	return mix(mix(hash(a),hash(a+vec2(1,0)),f.x),mix(hash(a+vec2(0,1)),hash(a+vec2(1)),f.x),f.y);
}

void fragment(){
	// Screen-door transition preserves depth ordering on double-sided roofs,
	// overlapping leaves and layered trim in the Compatibility renderer.
	if(coverage<1. && fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))))>=coverage){
		discard;
	}
	int k=int(UV2.x+.5);
	// Clip in the fragment stage so a bird crossing the near hemisphere
	// never stretches an individual wing across the field.
	if(k>=14 && k<=17 && dot(normalize(CAMERA_POSITION_WORLD.xz),normalize(pos.xz))>.17){
		discard;
	}
	vec3 albedo=COLOR.rgb;
	vec3 n=normalize(normal_world);
	vec3 eye=normalize(CAMERA_POSITION_WORLD-pos);
	vec3 sun=normalize(vec3(-.48,.83,.31));
	float sunlight=UV2.y;
	float ao=COLOR.a;
	float facing=abs(dot(n,eye));
	float ndl=dot(n,sun);
	float warm=max(0.,ndl);
	float soft=smoothstep(-.45,.81,ndl);
	vec2 surface=vec2(abs(n.z)>.6 ? rest.x : rest.z,rest.y);
	if(k==1){
		vec2 tile=fract(UV);
		float ridge=cos(tile.x*6.283);
		float lip=smoothstep(.8,.99,tile.y);
		float aa=1.-smoothstep(.41,1.2,length(fwidth(UV)));
		albedo*=1.+aa*(.141*ridge-.29*lip+.157*(hash(floor(UV))-.5));
	} else if(k==2){
		vec2 brick=surface*vec2(3.9,8.2);
		brick.x+=.5*mod(floor(brick.y),2.);
		albedo*=.885+.213*hash(floor(brick));
		albedo+=.091*(1.-smoothstep(.032,.094,min(fract(brick.x),fract(brick.y))));
	} else if(k==3){
		albedo*=.83+.27*noise(rest.xz*vec2(23.,3.));
	} else if(k==4){
		// Five-pointed star, circumradius 3/10 of the short side.
		vec2 q=(UV-.5)*vec2(1.5,1.);
		float a=abs(mod(atan(q.x,q.y+.00001)+.62831853,1.25663706)-.62831853);
		float d=length(q)*cos(1.25663706-a)-.0927051;
		float aa=max(fwidth(d)*.53,.001);
		albedo=mix(vec3(.981,.061,.04),vec3(1.,.873,.047),1.-smoothstep(-aa,aa,d));
	} else if(k==5){
		float border=max(abs(UV.x-.5),abs(UV.y-.5));
		albedo=border>.413 ? vec3(1.,.26,.072) : (border>.346 ? vec3(1.,.93,.15) :
			(border>.283 ? vec3(.07,.42,.82) : (border>.209 ? vec3(.17,.7,.275) : vec3(.947,.07,.03))));
	} else if(k==7){
		float cluster=noise((rest.xz+rest.y*vec2(.37,-.79))*4.8);
		albedo*=.907+.149*smoothstep(.23,.74,cluster);
		albedo+=vec3(.156,.098,0.)*smoothstep(.47,.72,cluster)*max(n.y,0.);
	} else if(k==24){
		float grain=noise(vec2(rest.x*8.,rest.z*8.)+vec2(-TIME,.0));
		albedo*=.92+.186*grain;
	} else if(k==25){
		float cliff=noise(rest.xz*1.49+rest.y*.23);
		albedo=mix(vec3(.67,.592,.497),vec3(.284,.566,.298),smoothstep(.14,.56,n.y+.5*cliff));
	}
	vec3 shade=mix(vec3(.739,.676,.717),vec3(1.102,1.051,.963),soft*(.36+.64*sunlight));
	vec3 color=albedo*shade*mix(vec3(.68,.58,.57),vec3(1.),ao);
	color+=vec3(.142,.093,.045)*pow(1.-clamp(facing,0.,1.),3.)*(.61+.39*warm);
	color+=.059*pow(max(dot(normalize(eye+sun),n),0.),22.)*sunlight;
	if(k==4 || k==5) color=albedo*(.934+.11*ndl);
	if(k==14 || k==15) color=albedo*(.97+.066*ndl);
	if(k==7){
		color=mix(color,albedo*(.58+.47*soft),.48);
		float leaf=noise(rest.xz*13.+rest.y*vec2(4.,-12.));
		color+=vec3(.12,.106,.017)*smoothstep(.58,.77,leaf)*max(0.,n.y);
	}
	if(k==24) {
		float bank=smoothstep(.045,.245,UV.y)*(1.-smoothstep(.93,1.,UV.y));
		color=mix(vec3(.454,.659,.137),albedo,bank)*(.923+.093*ndl);
	}
	if(k==0 || k==2) color*=.93+.103*noise(surface*13.);
	if(k==2) color+=vec3(.085,.041,.017);
	if(k==28) color=vec3(1.,.782,.377);
	if(k==25) {
		float flank=noise(rest.xz*2.37+rest.y*.26);
		color=mix(vec3(.788,.71,.614),vec3(.24,.524,.256),smoothstep(.458,.92,n.y+.698*flank))*(.643+.357*soft);
	}
	if(k==26 || k==10 || k==9) color=mix(color,albedo,.52);
	if(k==6 || k==18) color=mix(vec3(.75,.86,.907),vec3(1.,.999,.943),smoothstep(-.9,.6,ndl));
	if(k==16 || k==17) color=albedo;
	float far=smoothstep(16.,49.,length(pos.xz));
	float mist=far*(.44+.45*(1.-smoothstep(0.,4.5,pos.y)));
	ALBEDO=mix(color,vec3(.686,.875,.959),mist);
}
