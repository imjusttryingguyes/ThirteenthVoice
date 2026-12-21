shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D paint : source_color,filter_linear_mipmap;
uniform vec4 pigment : source_color;
uniform bool textile;
uniform bool glazed;
uniform bool luminous;
uniform bool person;
uniform bool floorboard;
varying vec3 pos;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.54);}
float noise(vec2 p){
 vec2 i=floor(p),f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void vertex(){pos=VERTEX;}
void fragment(){
 vec3 c=pigment.rgb;
 if(textile){
  c=texture(paint,UV).rgb;
  float l=dot(c,vec3(.26,.64,.1));
  c=mix(c,l*vec3(1.08,.93,.76),.23);
  c=mix(c,floor(c*15.+.5)/15.,.17);
  c=c*1.12+vec3(.009,.007,.008);
 }
 vec2 v=floorboard?pos.xz*vec2(2.,110.):vec2(pos.x+pos.z*.51,pos.y-pos.z*.67)*17.;
 float wash=noise(v+noise(v*.4)*1.6)*.68+noise(v*3.2)*.32;
 c*=.82+floor(wash*5.)*.076;
 float value=dot(c,vec3(.28,.57,.15));
 c=mix(c,vec3(value)*vec3(1.04,.99,.95),person?.16:.22);
 c*=person?.89:.84;
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 float rim=pow(1.-abs(dot(NORMAL,VIEW)),3.);
 ALBEDO=c*(1.-rim*(person?.29:.12));
 ROUGHNESS=.95;
 EMISSION=luminous?vec3(1.,.84,.59):c*(person?.26:.115);
 if(glazed){EMISSION+=vec3(.065,.034,.008);}
}
