shader_type canvas_item;
void fragment(){
 vec2 p=vec2(.496,.42)+(UV-.5)*vec2(.32,.57);
 vec3 c=texture(TEXTURE,p).rgb;
 float gray=dot(c,vec3(.3,.6,.1));
 vec3 ink=mix(vec3(.115,.074,.067),vec3(.99,.855,.63),floor(gray*8.)/7.);
 vec3 result=mix(c,ink,.45);
 float veil=smoothstep(.29,.58,length(UV-.5));
 COLOR=vec4(mix(result,vec3(.122,.098,.099),veil),1.);
}
