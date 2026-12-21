shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
 float r=length((UV-.5)*2.);
 ALBEDO=vec3(.052,.029,.031);
 ALPHA=.61*(1.-smoothstep(.17,1.,r));
}
