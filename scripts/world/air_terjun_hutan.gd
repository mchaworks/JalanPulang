extends Node3D
# Air terjun tersembunyi di ujung Jalur Air Terjun. Lokal: +z menuju tebing, jalan berakhir di z=0.
var game
var mats: Array[ShaderMaterial] = []; var partikel: Array[CPUParticles3D] = []
var suara := AudioStreamPlayer3D.new(); var t := 1.0
const NOISE := "float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.55);} float nz(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}"

func _ready() -> void:
	var u: Vector2 = game.terjun_ujung; var a: Vector2 = game.terjun_arah
	position = Vector3(u.x,game.hgt(u.x,u.y),u.y); rotation.y = atan2(a.x,a.y)
	game.add_box(u+a*16.0,rotation.y,Vector2(18,12),3.0)
	_batu()
	var jatuh := "shader_type spatial; render_mode cull_disabled, depth_draw_never; uniform float terang = 1.0; uniform float laju = 1.0;"+NOISE+"void vertex(){ VERTEX.z += sin(UV.y*14.0-TIME*6.0+UV.x*9.0)*0.14*UV.y; } void fragment(){ vec2 p = vec2(UV.x*10.0, pow(UV.y,0.6)*7.0-TIME*2.6*laju); float n = nz(p*vec2(1.0,0.7))*0.6+nz(p*vec2(2.6,1.3)+7.0)*0.4; float busa = max(smoothstep(0.45,0.78,n), smoothstep(0.78,1.0,UV.y)); float tepi = smoothstep(0.0,0.2,UV.x+n*0.1-0.05)*smoothstep(0.0,0.2,1.05-UV.x-n*0.1); ALBEDO = mix(vec3(0.3,0.6,0.66),vec3(0.96),busa); EMISSION = ALBEDO*0.22*terang; ROUGHNESS = 0.3; ALPHA = tepi*mix(0.45,0.95,busa); }"
	_lembar(jatuh,0.0,6.5,20.3,21.8,3.8,1.0)
	_lembar(jatuh,0.3,3.0,19.9,21.0,4.4,1.35)
	_lembar(jatuh,-6.5,1.6,14.0,20.4,2.6,0.85)
	_lembar(jatuh,7.0,1.1,11.0,20.0,2.2,0.75)
	var kolam := PlaneMesh.new(); kolam.size = Vector2(18,18); kolam.subdivide_width = 30; kolam.subdivide_depth = 30
	_mesh(kolam,"shader_type spatial; uniform float terang = 1.0; varying vec2 q;"+NOISE+"void vertex(){ q = VERTEX.xz; float r = length(q-vec2(0.0,6.0)); VERTEX.y += sin(r*3.5-TIME*5.0)*0.07*exp(-r*0.2); } void fragment(){ float d = length(q)/8.8; if (d > 1.0) discard; float r = length(q-vec2(0.0,6.0)); float busa = 1.0-smoothstep(1.6,4.8,r+nz(q*1.8+vec2(TIME*1.5))*1.8); vec3 c = mix(vec3(0.01,0.2,0.24),vec3(0.1,0.55,0.48),smoothstep(0.35,1.0,d)); c += sin(r*3.5-TIME*5.0)*0.07*exp(-r*0.18); c = mix(c,vec3(0.93),max(busa,smoothstep(0.93,1.0,d)*0.5)); ALBEDO = c; EMISSION = c*0.1*terang; ROUGHNESS = 0.07; METALLIC = 0.15; NORMAL = normalize(NORMAL+vec3(nz(q*2.0+TIME)-0.5,0.0,nz(q*2.0-TIME)-0.5)*0.18); }",Vector3(0,0.2,11))
	var pelangi := QuadMesh.new(); pelangi.size = Vector2(18,9)
	_mesh(pelangi,"shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled; uniform float terang = 1.0; void fragment(){ float r = length(vec2((UV.x-0.5)*2.0,1.0-UV.y)); float k = clamp((r-0.72)/0.22,0.0,1.0); ALBEDO = clamp(abs(mod((1.0-k)*4.5+vec3(0.0,4.0,2.0),6.0)-3.0)-1.0,0.0,1.0); ALPHA = sin(k*3.14159)*0.16*terang*smoothstep(0.0,0.35,1.0-UV.y); }",Vector3(1,4.5,13))
	_partikel(55,4.5,Vector3(0,1,17),2.2,0.4,1.4,Vector3(0,0.25,-0.5),Color(1,1,1,0.17),25.0)
	_partikel(90,0.9,Vector3(0,0.4,17),0.28,3.0,7.0,Vector3(0,-12,0),Color(0.92,0.97,1,0.85),50.0)
	var st: AudioStreamOggVorbis = load("res://audio/hujan.ogg"); st.loop = true
	suara.stream = st; suara.pitch_scale = 0.65; suara.volume_db = 5.0; suara.unit_size = 14.0; suara.max_distance = 120.0
	suara.position = Vector3(0,2,17); add_child(suara)

func _mesh(m: Mesh, kode: String, at: Vector3) -> ShaderMaterial:
	var sh := Shader.new(); sh.code = kode
	var mt := ShaderMaterial.new(); mt.shader = sh; mats.append(mt)
	var o := MeshInstance3D.new(); o.mesh = m; o.material_override = mt; o.position = at
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.visibility_range_end = 400.0; add_child(o)
	return mt

# lembaran air melengkung mengikuti gravitasi, dari bibir tebing ke kolam
func _lembar(kode: String, x: float, lebar: float, tinggi: float, z: float, maju: float, laju: float) -> void:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		for c in [[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]:
			var v: float = (i+c[1])/18.0; var uu: float = c[0]
			s.set_uv(Vector2(uu,v)); s.set_normal(Vector3(0,0.3,-1).normalized())
			s.add_vertex(Vector3(x+(uu-0.5)*lebar*(1.0+v*0.45),tinggi*(1.0-v*v),z-maju*v))
	_mesh(s.commit(),kode,Vector3.ZERO).set_shader_parameter("laju",laju)

func _batu() -> void:
	var bola := SphereMesh.new(); bola.radius = 1.0; bola.height = 2.0; bola.radial_segments = 7; bola.rings = 3
	var arr := bola.get_mesh_arrays(); var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_smooth_group(-1)
	for i in arr[Mesh.ARRAY_INDEX]:
		var p: Vector3 = vs[i]
		s.add_vertex(p*(0.8+0.45*absf(sin(p.x*7.1+p.y*13.3+p.z*5.7))))
	s.generate_normals()
	var daftar := []  # [transform, warna]
	var acak := RandomNumberGenerator.new(); acak.seed = 1104
	var taruh := func(p: Vector3, uk: Vector3, warna: String) -> void:
		var b := Basis.from_euler(Vector3(acak.randf()*0.4,acak.randf()*TAU,acak.randf()*0.4))*Basis.from_scale(uk*acak.randf_range(0.8,1.25))
		daftar.append([Transform3D(b,p),Color(warna)])
	for x in range(-18,19,3):
		for k in 9:
			var y := k*2.5
			var z: float = 24.0-x*x*0.022+(1.2 if absi(x) < 5 else 0.0)+acak.randf_range(-0.9,0.9)
			var lumut := k == 8 or acak.randf() < 0.17
			taruh.call(Vector3(x,y,z),Vector3(2.4,1.7,2.3),["4f6b35","5d7a3a"][k%2] if lumut else ["5f625c","73746a","4b504d"][(k+absi(x))%3])
			if k%2 == 0: taruh.call(Vector3(x+1.5,y,z+3.0),Vector3(3.0,2.6,2.6),"454a45")
	for i in 40:  # batu tepi kolam, bukaan di depan untuk pengunjung
		var sdt := i*TAU/40.0
		var p := Vector3(sin(sdt)*9.0,0.25,11.0+cos(sdt)*9.0)
		if p.z < 5.0 and absf(p.x) < 4.0: continue
		taruh.call(p,Vector3(1.0,0.65,1.0),["77786e","5c615a"][i%2])
		if i%2 == 0: taruh.call(p+Vector3(sin(sdt),0.4,cos(sdt))*1.2,Vector3(0.9,1.0,0.9),["3f6b34","567d38","6f9440"][i%3])
	for p in [Vector3(-3,0.5,17),Vector3(2.5,0.3,17.5),Vector3(0.5,0.2,15.8)]: taruh.call(p,Vector3(1.3,0.9,1.3),"3e4440")
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	mm.mesh = s.commit(); mm.instance_count = daftar.size()
	for i in daftar.size():
		mm.set_instance_transform(i,daftar[i][0]); mm.set_instance_color(i,daftar[i][1])
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.85
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.visibility_range_end = 450.0; add_child(o)

func _partikel(n: int, umur: float, at: Vector3, uk: float, v0: float, v1: float, g: Vector3, warna: Color, sebar: float) -> void:
	var gr := Gradient.new(); gr.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var tx := GradientTexture2D.new(); tx.gradient = gr; tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5,0.5); tx.fill_to = Vector2(0.5,0.0); tx.width = 32; tx.height = 32
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = tx
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.vertex_color_use_as_albedo = true
	var q := QuadMesh.new(); q.size = Vector2(uk,uk); q.material = m
	var p := CPUParticles3D.new(); p.mesh = q; p.amount = n; p.lifetime = umur; p.preprocess = umur
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(4,0.3,1.2)
	p.direction = Vector3(0,1,-0.3); p.spread = sebar; p.initial_velocity_min = v0; p.initial_velocity_max = v1; p.gravity = g
	p.scale_amount_min = 0.7; p.scale_amount_max = 1.7; p.color = warna
	var ramp := Gradient.new(); ramp.offsets = PackedFloat32Array([0.0,0.25,1.0])
	ramp.colors = PackedColorArray([Color(1,1,1,0),Color.WHITE,Color(1,1,1,0)]); p.color_ramp = ramp
	p.position = at; p.emitting = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(p); partikel.append(p)

func _process(dt: float) -> void:
	t += dt
	if t < 0.5: return
	t = 0.0
	var dekat: bool = game.cam.global_position.distance_to(global_position) < 140.0
	for p in partikel: p.emitting = dekat; p.visible = dekat
	if dekat != suara.playing: suara.playing = dekat
	var terang := clampf((game.sun.light_energy-0.3)*1.4,0.0,1.0)
	for m in mats: m.set_shader_parameter("terang",terang)
