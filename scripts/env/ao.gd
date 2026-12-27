# Ambient occlusion layar penuh (gaya GTAO/SSAO) dari depth buffer; renderer Compatibility tidak punya SSAO bawaan.
static func pasang(cam: Camera3D) -> MeshInstance3D:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float radius = 0.7; uniform float kuat = 1.6;
void vertex(){ POSITION = vec4(VERTEX.xy,1.0,1.0); }
vec3 posisi(vec2 uv, mat4 inv){
	vec3 ndc = vec3(uv,textureLod(depth_tex,uv,0.0).r)*2.0-1.0;
	vec4 v = inv*vec4(ndc,1.0);
	return v.xyz/v.w;
}
void fragment(){
	vec3 p = posisi(SCREEN_UV,INV_PROJECTION_MATRIX);
	vec3 n = normalize(cross(dFdx(p),dFdy(p)));
	float jauh = -p.z;
	float occ = 0.0;
	if (jauh < 60.0) {
		vec2 r = vec2(PROJECTION_MATRIX[0][0],abs(PROJECTION_MATRIX[1][1]))*radius*0.5/jauh;
		r = min(r,vec2(0.08));
		float putar = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(0.06711056,0.00583715))))*6.2831853;
		for (int i = 0; i < 8; i++) {
			float a = putar+float(i)*2.39996;
			vec2 uv = SCREEN_UV+vec2(cos(a),sin(a))*r*sqrt((float(i)+0.5)/8.0);
			vec3 d = posisi(uv,INV_PROJECTION_MATRIX)-p;
			float l = max(length(d),0.0001);
			occ += max(dot(n,d/l)-0.12,0.0)*(1.0-smoothstep(radius*0.6,radius*1.6,l));
		}
		occ = clamp(occ/8.0*kuat,0.0,0.6)*(1.0-smoothstep(35.0,60.0,jauh));
	}
	ALBEDO = vec3(0.0); ALPHA = occ;
}"""
	var m := ShaderMaterial.new(); m.shader = sh; m.render_priority = -127
	var quad := QuadMesh.new(); quad.size = Vector2(2,2); quad.material = m
	var o := MeshInstance3D.new(); o.mesh = quad
	o.layers = 2  # kamera spion tidak menggambar lapisan ini
	o.extra_cull_margin = 16384.0; o.ignore_occlusion_culling = true; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.position = Vector3(0,0,-1); cam.add_child(o)
	return o
