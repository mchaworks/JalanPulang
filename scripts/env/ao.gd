# Juga hamburan atmosfer (perspektif udara): sekali jalan dengan AO, tanpa pass tambahan.
# Ambient occlusion layar penuh (gaya GTAO/SSAO) dari depth buffer; renderer Compatibility tidak punya SSAO bawaan.
static func pasang(cam: Camera3D) -> MeshInstance3D:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform int jumlah = 8; uniform float radius = 1.1; uniform float kuat = 2.0;
uniform vec3 udara : source_color; uniform vec3 surya : source_color;
uniform vec3 arah_surya = vec3(0.0,1.0,0.0); uniform float tebal = 0.0;
uniform float sinar = 0.0; uniform int sinar_sampel = 8; uniform float sinar_aktif = 1.0;  // berkas cahaya (god ray)
uniform float suar = 0.0;  // lens flare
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
	vec3 silang = cross(dFdx(p),dFdy(p));
	vec3 n = silang/max(length(silang),0.00000001);
	if (dot(n,p) > 0.0) n = -n;  // selalu menghadap kamera
	float jauh = -p.z;
	float occ = 0.0;
	if (jauh < 75.0 && jumlah > 0) {
		vec2 r = vec2(PROJECTION_MATRIX[0][0],abs(PROJECTION_MATRIX[1][1]))*radius*0.5/jauh;
		r = min(r,vec2(0.08));
		float putar = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(0.06711056,0.00583715))))*6.2831853;
		for (int i = 0; i < jumlah; i++) {
			float a = putar+float(i)*2.39996;
			vec2 uv = SCREEN_UV+vec2(cos(a),sin(a))*r*((float(i)+0.5)/float(jumlah));
			vec3 d = posisi(uv,INV_PROJECTION_MATRIX)-p;
			float l = max(length(d),0.0001);
			occ += max(dot(n,d/l)-0.12,0.0)*(1.0-smoothstep(radius*0.6,radius*1.6,l));
		}
		occ = clamp(occ/float(jumlah)*kuat,0.0,0.58)*(1.0-smoothstep(45.0,75.0,jauh));
	}
	// makin jauh makin menyatu dengan warna langit, hangat ke arah matahari; langit tidak disentuh
	float kabut = 0.0; vec3 warna = vec3(0.0);
	if (jauh > 60.0 && d0 > 0.000001 && d0 < 0.999999) {
		vec3 arah = normalize(mat3(INV_VIEW_MATRIX)*p);
		float mu = max(dot(arah,arah_surya),0.0);
		float rendah = 1.0-smoothstep(0.0,0.35,arah.y);
		float tinggi = (INV_VIEW_MATRIX*vec4(p,1.0)).y;  // kabut ketinggian: lembah lebih pekat, puncak lebih jernih
		kabut = (1.0-exp(-(jauh-60.0)*0.0012))*tebal*mix(0.6,1.0,rendah)*mix(1.25,0.75,smoothstep(0.0,160.0,tinggi));
		warna = mix(udara,surya,mu*mu*mu*0.75);
	}
	// god ray: dari piksel ini melangkah ke arah matahari, menghitung berapa sampel yang langit
	float s = 0.0;
	vec3 ms = mat3(VIEW_MATRIX)*arah_surya;
	float daya = sinar*sinar_aktif;
	if (daya > 0.004 && ms.z < -0.2) {
		vec4 cs = PROJECTION_MATRIX*vec4(ms,0.0);
		vec2 matahari = cs.xy/cs.w*0.5+0.5;
		vec2 beda = matahari-SCREEN_UV;
		float dekat = 1.0-smoothstep(0.1,1.35,length(beda*vec2(VIEWPORT_SIZE.x/VIEWPORT_SIZE.y,1.0)));
		if (dekat*daya > 0.004) {  // di bawah ~1/255 tidak terlihat: lewati sampel depth
			float acak = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(0.00583715,0.06711056))));
			float terang = 0.0;
			for (int i = 0; i < sinar_sampel; i++) {
				vec2 uv = SCREEN_UV+beda*((float(i)+acak)/float(sinar_sampel))*0.9;
				if (uv == clamp(uv,vec2(0.0),vec2(1.0))) {
					float d = textureLod(depth_tex,uv,0.0).r;
					if (d < 0.000001 || d > 0.999999) terang += 1.0;
				}
			}
			s = terang/float(sinar_sampel)*dekat*daya*smoothstep(0.2,0.5,-ms.z)*(0.92+0.08*sin(TIME*0.4));
			float arah = atan(beda.y,beda.x*VIEWPORT_SIZE.x/VIEWPORT_SIZE.y+0.00001);  // berkas terpisah-pisah
			s = min(s*(0.82+0.36*smoothstep(-0.4,0.8,sin(arah*13.0+sin(arah*5.0+TIME*0.12)*2.0))),0.5);
		}
	}
	float dasar = 1.0-(1.0-occ)*(1.0-kabut);
	float a = 1.0-(1.0-dasar)*(1.0-s);
	// lens flare: hanya saat matahari di dalam layar dan tidak tertutup
	vec3 fl = vec3(0.0);
	if (suar > 0.004 && ms.z < -0.2) {
		vec4 cf = PROJECTION_MATRIX*vec4(ms,0.0);
		vec2 mh = cf.xy/cf.w*0.5+0.5;
		vec2 tp = min(mh,1.0-mh);
		float kuat_f = suar*smoothstep(0.0,0.08,min(tp.x,tp.y));
		if (kuat_f > 0.004) {
			vec2 asp = vec2(VIEWPORT_SIZE.x/VIEWPORT_SIZE.y,1.0);
			vec2 dm = (SCREEN_UV-mh)*asp;
			fl = surya*exp(-length(dm)*11.0)*0.45;  // pendar
			fl += surya*exp(-abs(dm.y)*110.0)*exp(-abs(dm.x)*3.5)*0.22;  // garis anamorfik
			vec2 sumbu = vec2(0.5)-mh;
			vec4 pos = vec4(0.55,1.25,1.6,2.05); vec4 r = vec4(0.028,0.055,0.022,0.095); vec4 g;
			for (int i = 0; i < 4; i++) {
				float jr = length((SCREEN_UV-mh-sumbu*pos[i])*asp)/r[i];
				g[i] = (1.0-smoothstep(0.75,1.0,jr))*(0.45+0.55*jr*jr);
			}
			fl += g.x*vec3(0.12,0.09,0.03)+g.y*vec3(0.03,0.09,0.07)+g.z*vec3(0.11,0.05,0.09)+g.w*vec3(0.03,0.05,0.10);
			if (max(fl.r,max(fl.g,fl.b)) > 0.004) {  // baru sampel depth kalau terlihat
				float tampak = 0.0;
				for (int i = 0; i < 5; i++) {
					vec2 o = i == 0 ? vec2(0.0) : vec2(cos(float(i)*1.5708),sin(float(i)*1.5708))*0.012/asp;
					float d = textureLod(depth_tex,mh+o,0.0).r;
					if (d < 0.000001 || d > 0.999999) tampak += 0.2;
				}
				fl *= tampak*kuat_f;
			}
		}
	}
	float fa = clamp(max(fl.r,max(fl.g,fl.b)),0.0,0.9);
	ALBEDO = (warna*kabut*(1.0-s)+surya*s+udara*0.1*occ*(1.0-kabut)*(1.0-s))/max(a,0.0001);
	float akhir = 1.0-(1.0-a)*(1.0-fa);
	ALBEDO = (ALBEDO*a*(1.0-fa)+min(fl,vec3(fa)))/max(akhir,0.0001); ALPHA = akhir;
}"""
	var m := ShaderMaterial.new(); m.shader = sh; m.render_priority = -127
	var quad := QuadMesh.new(); quad.size = Vector2(2,2); quad.material = m
	var o := MeshInstance3D.new(); o.mesh = quad
	o.layers = 2  # kamera spion tidak menggambar lapisan ini
	o.extra_cull_margin = 16384.0; o.ignore_occlusion_culling = true; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.position = Vector3(0,0,-1); cam.add_child(o)
	return o
