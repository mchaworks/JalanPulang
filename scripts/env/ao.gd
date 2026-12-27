# Juga hamburan atmosfer (perspektif udara): sekali jalan dengan AO, tanpa pass tambahan.
# Ambient occlusion layar penuh (gaya GTAO/SSAO) dari depth buffer; renderer Compatibility tidak punya SSAO bawaan.
static func pasang(cam: Camera3D) -> MeshInstance3D:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform int jumlah = 8; uniform float radius = 0.7; uniform float kuat = 1.6;
uniform vec3 udara : source_color; uniform vec3 surya : source_color;
uniform vec3 arah_surya = vec3(0.0,1.0,0.0); uniform float tebal = 0.0;
void vertex(){ POSITION = vec4(VERTEX.xy,1.0,1.0); }
vec3 ndc(vec2 uv, float d){
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return vec3(uv,d)*2.0-1.0;
#else
	return vec3(uv*2.0-1.0,d);
#endif
}
vec3 posisi(vec2 uv, mat4 inv){
	vec4 v = inv*vec4(ndc(uv,textureLod(depth_tex,uv,0.0).r),1.0);
	return v.xyz/v.w;
}
void fragment(){
	float d0 = textureLod(depth_tex,SCREEN_UV,0.0).r;
	vec4 pv = INV_PROJECTION_MATRIX*vec4(ndc(SCREEN_UV,d0),1.0);
	vec3 p = pv.xyz/pv.w;
	vec3 n = normalize(cross(dFdx(p),dFdy(p)));
	if (dot(n,p) > 0.0) n = -n;  // selalu menghadap kamera
	float jauh = -p.z;
	float occ = 0.0;
	if (jauh < 60.0) {
		vec2 r = vec2(PROJECTION_MATRIX[0][0],abs(PROJECTION_MATRIX[1][1]))*radius*0.5/jauh;
		r = min(r,vec2(0.08));
		float putar = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(0.06711056,0.00583715))))*6.2831853;
		for (int i = 0; i < jumlah; i++) {
			float a = putar+float(i)*2.39996;
			vec2 uv = SCREEN_UV+vec2(cos(a),sin(a))*r*sqrt((float(i)+0.5)/float(jumlah));
			vec3 d = posisi(uv,INV_PROJECTION_MATRIX)-p;
			float l = max(length(d),0.0001);
			occ += max(dot(n,d/l)-0.12,0.0)*(1.0-smoothstep(radius*0.6,radius*1.6,l));
		}
		occ = clamp(occ/float(jumlah)*kuat,0.0,0.6)*(1.0-smoothstep(35.0,60.0,jauh));
	}
	// makin jauh makin menyatu dengan warna langit, hangat ke arah matahari; langit tidak disentuh
	float kabut = 0.0; vec3 warna = vec3(0.0);
	if (jauh > 60.0 && d0 > 0.000001 && d0 < 0.999999) {
		vec3 arah = normalize(mat3(INV_VIEW_MATRIX)*p);
		float mu = max(dot(arah,arah_surya),0.0);
		float rendah = 1.0-smoothstep(0.0,0.35,arah.y);
		kabut = (1.0-exp(-(jauh-60.0)*0.0012))*tebal*mix(0.6,1.0,rendah);
		warna = mix(udara,surya,mu*mu*mu*0.75);
	}
	float a = 1.0-(1.0-occ)*(1.0-kabut);
	ALBEDO = warna*kabut/max(a,0.0001); ALPHA = a;
}"""
	var m := ShaderMaterial.new(); m.shader = sh; m.render_priority = -127
	var quad := QuadMesh.new(); quad.size = Vector2(2,2); quad.material = m
	var o := MeshInstance3D.new(); o.mesh = quad
	o.layers = 2  # kamera spion tidak menggambar lapisan ini
	o.extra_cull_margin = 16384.0; o.ignore_occlusion_culling = true; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.position = Vector3(0,0,-1); cam.add_child(o)
	return o
