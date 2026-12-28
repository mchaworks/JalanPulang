extends Node3D
# Pasar Senja dan Taman Bunga. Lokal: +z menjauhi jalan, pintu masuk di z=-24.
const Orang := preload("res://scripts/karakter.gd")
var game
var batch := {}; var meshes := {}; var induk: Node3D
var nyala := StandardMaterial3D.new(); var lampu: Array[OmniLight3D] = []
var pejalan := []; var waktu := 0.0; var jeda := 0.0
var acak := RandomNumberGenerator.new()

func _ready() -> void:
	acak.seed = 77
	for i in game.datar.size():
		var d: Array = game.datar[i]
		induk = Node3D.new(); add_child(induk)
		induk.position = Vector3(d[0].x,d[1],d[0].y)
		induk.rotation.y = atan2(d[0].x,d[0].y)
		batch = {}
		call(["_pasar","_taman","_teratai","_bambu"][i])
		_pasang()
		var l := OmniLight3D.new(); l.position = Vector3(0,6,0); l.omni_range = 24.0; l.light_color = Color("ffc27a"); induk.add_child(l); lampu.append(l)

func padat(c: Vector3, hx: float, hz: float) -> void:  # tabrakan
	var w := induk.transform*c
	game.add_box(Vector2(w.x,w.z),induk.rotation.y,Vector2(hx,hz),3.0)

# ---------- pembuat bentuk ----------
func _bulat(uk: Vector3) -> ArrayMesh:  # balok bertepi membulat
	var h := uk*0.5; var r := minf(0.09,minf(h.x,minf(h.y,h.z))*0.6); var dlm := h-Vector3(r,r,r)
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]:
		var u := Vector3(n.y,n.z,n.x); var v: Vector3 = n.cross(u)
		for i in 3:
			for j in 3:
				for c in [[0,0],[1,1],[1,0],[0,0],[0,1],[1,1]]:
					var a: int = i+c[0]; var b: int = j+c[1]
					var hu := absf(u.dot(h)); var hv := absf(v.dot(h))
					var p: Vector3 = Vector3(n.x*h.x,n.y*h.y,n.z*h.z)+u*[-hu,-hu+r,hu-r,hu][a]+v*[-hv,-hv+r,hv-r,hv][b]
					var q := p.clamp(-dlm,dlm); var nn := (p-q).normalized()
					s.set_normal(nn); s.add_vertex(q+nn*r)
	return s.commit()

func _taruh(kunci: String, xf: Transform3D, warna: String, glow := false) -> void:
	var k := [kunci,glow]
	if not batch.has(k): batch[k] = []
	batch[k].append([xf,Color(warna)])

func kotak(p: Vector3, uk: Vector3, warna: String, rot := Vector3.ZERO) -> void:
	var k := "k%.2f_%.2f_%.2f" % [uk.x,uk.y,uk.z]
	if not meshes.has(k): meshes[k] = _bulat(uk)
	_taruh(k,Transform3D(Basis.from_euler(rot),p),warna)

func benda(jenis: String, p: Vector3, uk: Vector3, warna: String, rot := Vector3.ZERO, glow := false) -> void:
	if not meshes.has(jenis):
		if jenis == "tabung" or jenis == "batang" or jenis == "ruas":
			var c := CylinderMesh.new(); c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = 1.0; c.rings = 1
			c.radial_segments = 28 if jenis == "tabung" else (10 if jenis == "ruas" else 6); meshes[jenis] = c
		else:
			var m := SphereMesh.new(); m.radius = 1.0; m.height = 2.0
			m.radial_segments = 20 if jenis == "bola" else 8; m.rings = 10 if jenis == "bola" else 4; meshes[jenis] = m
	_taruh(jenis,Transform3D(Basis.from_euler(rot)*Basis.from_scale(uk),p),warna,glow)

func _pasang() -> void:
	var biasa := StandardMaterial3D.new(); biasa.vertex_color_use_as_albedo = true; biasa.vertex_color_is_srgb = true; biasa.roughness = 0.68
	# serat halus di semua permukaan: variasi warna dan relief dari noise
	var derau := FastNoiseLite.new(); derau.frequency = 0.045; derau.fractal_octaves = 4
	var relief := NoiseTexture2D.new(); relief.noise = derau; relief.seamless = true; relief.as_normal_map = true; relief.bump_strength = 6.0
	var rona := Gradient.new(); rona.colors = PackedColorArray([Color(0.8,0.8,0.8),Color.WHITE])
	var bercak := NoiseTexture2D.new(); bercak.noise = derau; bercak.seamless = true; bercak.color_ramp = rona
	biasa.albedo_texture = bercak; biasa.normal_enabled = true; biasa.normal_texture = relief; biasa.normal_scale = 0.55
	biasa.uv1_triplanar = true; biasa.uv1_world_triplanar = true; biasa.uv1_scale = Vector3(0.45,0.45,0.45)
	nyala.vertex_color_use_as_albedo = true; nyala.vertex_color_is_srgb = true; nyala.emission_enabled = true; nyala.emission = Color("ff9a45")
	for k in batch:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		mm.mesh = meshes[k[0]]; mm.instance_count = batch[k].size()
		for i in batch[k].size():
			mm.set_instance_transform(i,batch[k][i][0]); mm.set_instance_color(i,batch[k][i][1])
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = nyala if k[1] else biasa
		o.visibility_range_end = 320.0; induk.add_child(o)

func orang(p: Vector3, yaw: float, baju: String, pose: Dictionary) -> Node3D:
	var k := Orang.new(); k.tampilan = Orang.tampil({"baju":baju}); induk.add_child(k)
	k.position = p; k.rotation.y = yaw; k.atur(pose)
	return k

func papan(p: Vector3, teks: String, ukuran := 96) -> void:
	var l := Label3D.new(); l.text = teks; l.font_size = ukuran; l.pixel_size = 0.008; l.modulate = Color("fff1d0")
	l.outline_size = 18; l.position = p; l.rotation.y = PI; l.visibility_range_end = 120.0; induk.add_child(l)

func lantai(warna: Array) -> void:
	for x in range(-11,12):
		for z in range(-11,12):
			if x*x+z*z > 121: continue
			kotak(Vector3(x*2.0,0.02,z*2.0),Vector3(1.94,0.14,1.94),warna[acak.randi()%warna.size()])

# ---------- Pasar Senja ----------
func _pasar() -> void:
	lantai(["a4785a","b08566","96705a","bd9474"])
	for sx in [-1.0,1.0]:  # gerbang beratap gonjong
		benda("tabung",Vector3(sx*4.0,2.4,-22),Vector3(0.28,4.8,0.28),"6e2f1f")
		kotak(Vector3(sx*4.0,0.3,-22),Vector3(0.9,0.6,0.9),"8d8a80")
	for i in range(-12,13):
		var x := i*0.45; var y := 5.0+x*x*0.055
		kotak(Vector3(x,y,-22),Vector3(0.5,0.22,1.5),"3a2a26",Vector3(0,0,atan(x*0.11)))
		kotak(Vector3(x,y-0.25,-22),Vector3(0.48,0.18,1.0),"b8862f",Vector3(0,0,atan(x*0.11)))
	papan(Vector3(0,4.3,-22.6),"PASAR SENJA",130)
	var nama := ["Sate Padang","Buah Segar","Kopi Kawa","Kain Songket","Kerupuk","Es Tebak","Anyaman","Bika"]
	for i in 8:
		var sx := -1.0 if i%2 == 0 else 1.0
		var c := Vector3(sx*9.0,0,-12.0+(i/2)*8.0)
		var tenda: String = ["c8452f","2f7f78","d99a2b","7a4a9a"][i%4]
		padat(c,1.3,2.5)
		for j in 9: kotak(c+Vector3(-sx*0.9,0.55,-2.0+j*0.5),Vector3(0.14,1.0,0.47),["8a5a34","9a6840"][j%2])
		kotak(c+Vector3(-sx*0.8,1.12,0),Vector3(0.8,0.1,4.7),"c99a62")
		for px in [-1.0,1.3]:
			for pz in [-2.3,2.3]:
				benda("tabung",c+Vector3(sx*px,1.55,pz),Vector3(0.07,3.1,0.07),"5a3a24")
				benda("bola",c+Vector3(sx*px,3.15,pz),Vector3(0.11,0.11,0.11),"d9ae55")
		for j in 10:  # tenda bergaris dengan rumbai
			var z := -2.25+j*0.5
			kotak(c+Vector3(0,3.0,z),Vector3(2.9,0.07,0.48),tenda if j%2 == 0 else "f3e7cc",Vector3(0,0,-sx*0.2))
			benda("bulir",c+Vector3(-sx*1.42,2.7,z),Vector3(0.05,0.14,0.22),tenda if j%2 == 0 else "f3e7cc")
		for j in 4:  # keranjang dan isinya
			var b := c+Vector3(-sx*0.8,1.3,-1.6+j*1.07)
			benda("tabung",b,Vector3(0.36,0.24,0.36),"a77b45")
			var buah: String = ["e8862a","d63b32","8cae3a","f0c53c"][(i+j)%4]
			for n in 9: benda("bulir",b+Vector3(acak.randf_range(-0.22,0.22),0.18+(n/6)*0.13,acak.randf_range(-0.22,0.22)),Vector3(0.11,0.11,0.11),buah)
		papan(c+Vector3(-sx*1.5,2.45,0),nama[i],48)
		orang(c+Vector3(sx*0.3,0,0.4),-sx*PI/2,["c4202c","1f6f8b","e0a030","3d7a4a"][i%4],Orang.berdiri())
	for z in [-16.0,-8.0,0.0,8.0,16.0]:  # untaian lampion
		for i in 17:
			var t := i/16.0; var p := Vector3(lerpf(-10,10,t),4.9-sin(t*PI)*0.8,z)
			benda("batang",p,Vector3(0.015,1.3,0.015),"2a2420",Vector3(0,0,PI/2))
			if i%2 == 1:
				benda("bola",p+Vector3(0,-0.4,0),Vector3(0.26,0.32,0.26),["ff6a3c","ffc24a","ff4f5e"][i/2%3],Vector3.ZERO,true)
				for dy in [-0.08,-0.72]: benda("tabung",p+Vector3(0,dy,0),Vector3(0.13,0.07,0.13),"b8862f")
	for l in [[3.4,0.35,0.7,"9a958a"],[2.9,0.1,0.95,"4aa6b0"],[0.5,1.6,1.4,"b5b0a4"],[1.4,0.25,2.2,"9a958a"],[1.15,0.08,2.36,"6cc4cc"]]:  # air mancur
		benda("tabung",Vector3(0,l[2]*1.0,0),Vector3(l[0],l[1],l[0]),l[3])
	padat(Vector3.ZERO,3.3,3.3)
	for i in 28: kotak(Vector3(cos(i*TAU/28)*3.5,0.95,sin(i*TAU/28)*3.5),Vector3(0.75,0.22,0.35),"cfc8b8",Vector3(0,PI/2-i*TAU/28,0))
	for m in [Vector3(-4.2,0,10),Vector3(4.2,0,10),Vector3(-4.2,0,-10),Vector3(4.2,0,-10)]:
		benda("tabung",m+Vector3(0,0.75,0),Vector3(0.75,0.08,0.75),"b57d4c"); benda("tabung",m+Vector3(0,0.4,0),Vector3(0.1,0.7,0.1),"4a3020")
		for s in [-1.0,1.0]:
			benda("tabung",m+Vector3(s*1.1,0.55,0),Vector3(0.28,0.1,0.28),"8a5a34")
			orang(m+Vector3(s*1.1,0,0),-s*PI/2,"5566aa" if s > 0 else "aa5548",Orang.duduk())
	for i in 4: pejalan.append([orang(Vector3.ZERO,0,["d8d0c0","2e4a6e","9c3d54","44664a"][i],Orang.berdiri()),i*TAU/4])

# ---------- Taman Bunga ----------
func _taman() -> void:
	lantai(["6f9a4a","7aa652","668f45"])
	for i in range(-12,6): kotak(Vector3(0,0.12,i*2.0),Vector3(3.2,0.1,1.85),"d8cdb4")
	var g := Vector3(0,0,9)  # gazebo putih
	benda("tabung",g+Vector3(0,0.25,0),Vector3(5.0,0.5,5.0),"e8e2d4")
	for i in 8:
		var s := i*TAU/8+PI/8; var p := g+Vector3(sin(s)*4.2,0,cos(s)*4.2)
		benda("tabung",p+Vector3(0,2.3,0),Vector3(0.2,3.6,0.2),"f7f3e8")
		for dy in [0.62,4.15]: benda("tabung",p+Vector3(0,dy,0),Vector3(0.34,0.22,0.34),"d9ae55")
		if i != 3:
			for j in range(1,6):
				var q := p.lerp(g+Vector3(sin(s+TAU/8)*4.2,0,cos(s+TAU/8)*4.2),j/6.0)
				benda("bola",q+Vector3(0,0.9,0),Vector3(0.09,0.4,0.09),"f7f3e8")
				kotak(q+Vector3(0,1.35,0),Vector3(0.6,0.12,0.16),"f7f3e8",Vector3(0,s+TAU/16,0))
	for i in 9: benda("tabung",g+Vector3(0,4.4+i*0.24,0),Vector3(5.0-i*i*0.055-i*0.08,0.25,5.0-i*i*0.055-i*0.08),"2f7f78" if i%2 == 0 else "3b948c")
	benda("bola",g+Vector3(0,6.9,0),Vector3(0.35,0.55,0.35),"e8bd55")
	var warna := ["e8447a","f7a8c4","f4c430","ffffff","9b6bd6","e8582f"]
	for i in 260:  # bunga: batang, lima kelopak, putik
		var sx := -1.0 if i%2 == 0 else 1.0
		var p := Vector3(sx*acak.randf_range(2.4,15.0),0,acak.randf_range(-19.0,1.0))
		if Vector2(p.x-9,p.z+9).length() < 5.6 or (p.x < -3.6 and p.x > -5.4): continue
		var y := acak.randf_range(0.35,0.75); var w: String = warna[int(absf(p.x)/2.4)%6]
		benda("batang",p+Vector3(0,y*0.5,0),Vector3(0.025,y,0.025),"3f7a34")
		for k in 5:
			var s := k*TAU/5
			benda("bulir",p+Vector3(cos(s)*0.12,y,sin(s)*0.12),Vector3(0.13,0.04,0.08),w,Vector3(0,-s,0.3))
		benda("bulir",p+Vector3(0,y+0.04,0),Vector3(0.07,0.06,0.07),"ffd84a")
	var kolam := Vector3(9,0,-9)
	padat(kolam,4.4,4.4); padat(g,4.4,4.4)
	benda("tabung",kolam+Vector3(0,0.14,0),Vector3(4.6,0.12,4.6),"2b7f88")
	for i in 40:
		var s := i*TAU/40
		benda("bola",kolam+Vector3(cos(s)*4.8,0.22,sin(s)*4.8),Vector3(0.5,0.3,0.42)*acak.randf_range(0.8,1.25),"a8a296" if i%2 == 0 else "8c877c",Vector3(0,-s,0))
	for i in 12:
		var p := kolam+Vector3(acak.randf_range(-3,3),0.22,acak.randf_range(-3,3)); var s := acak.randf()*TAU
		if i < 6:
			benda("tabung",p,Vector3(0.5,0.03,0.5),"4f8f3c")
			if i%2 == 0: benda("bola",p+Vector3(0,0.12,0),Vector3(0.17,0.12,0.17),"f7a8c4")
		else:
			var ikan: String = "f26a21" if i%2 == 0 else "f5f0e6"
			benda("bola",p,Vector3(0.14,0.1,0.42),ikan,Vector3(0,s,0))
			benda("bola",p-Vector3(sin(s),0,cos(s))*0.5,Vector3(0.2,0.03,0.14),ikan,Vector3(0,s,0))
	for z in [-22.0,-15.0,-8.0]:  # lengkung bunga
		for i in 33:
			var s := i*PI/32; var p := Vector3(cos(s)*2.4,sin(s)*3.6,z)
			benda("batang",p,Vector3(0.07,0.42,0.07),"6e4a2c",Vector3(0,0,s))
			for k in 3: benda("bulir",p+Vector3(acak.randf_range(-0.28,0.28),acak.randf_range(-0.2,0.2),acak.randf_range(-0.35,0.35)),Vector3(0.17,0.13,0.17),["4f8f3c","e8447a","f7a8c4"][k])
	for t in [Vector3(-15,0,6),Vector3(15,0,6),Vector3(-12,0,15),Vector3(12,0,15),Vector3(-17,0,-8),Vector3(0,0,19)]:  # pohon tabebuya
		benda("tabung",t+Vector3(0,1.8,0),Vector3(0.3,3.6,0.3),"7a5638")
		for k in 4: benda("tabung",t+Vector3(cos(k*PI/2)*0.7,3.8,sin(k*PI/2)*0.7),Vector3(0.12,2.0,0.12),"7a5638",Vector3(sin(k*PI/2)*0.7,0,-cos(k*PI/2)*0.7))
		var daun: String = "f39ac0" if t.x < 0 else "f7d23e"
		for i in 110:
			var v := Vector3(acak.randfn(),acak.randfn()*0.55,acak.randfn()).normalized()*acak.randf_range(1.5,3.0)
			benda("bulir",t+Vector3(0,5.0,0)+v,Vector3(0.45,0.3,0.45)*acak.randf_range(0.6,1.2),daun)
	for z in [-18.0,-11.0,-4.0]:
		for sx in [-1.0,1.0]:
			var p := Vector3(sx*2.1,0,z)
			benda("tabung",p+Vector3(0,1.4,0),Vector3(0.06,2.8,0.06),"2c3a34")
			benda("bola",p+Vector3(0,2.95,0),Vector3(0.22,0.22,0.22),"ffe2a8",Vector3.ZERO,true)
		for j in 4:
			kotak(Vector3(-4.2,0.55,z-2.0+j*0.01)+Vector3(-j*0.17,0,0),Vector3(0.15,0.08,1.8),"a8713f")
			kotak(Vector3(-4.95,0.75+j*0.17,z-2.0),Vector3(0.07,0.14,1.8),"a8713f")
		orang(Vector3(-4.4,0,z-2.0),PI/2,"d8708a",Orang.duduk())
	papan(Vector3(0,4.2,-22.4),"TAMAN BUNGA",110)

func _process(dt: float) -> void:
	waktu += dt; jeda += dt
	var dekat := induk != null and game.cam.global_position.distance_to(get_child(0).global_position) < 90.0
	if dekat and jeda > 0.1:  # pengunjung berkeliling air mancur
		jeda = 0.0
		for w in pejalan:
			var s: float = waktu*0.17+w[1]; var o: Node3D = w[0]
			o.position = Vector3(cos(s)*6.0,0,sin(s)*6.0); o.rotation.y = -s
			o.atur(Orang.jalan(waktu*5.0+w[1]))
	var malam := clampf((0.9-game.sun.light_energy)*2.0,0.0,1.0)
	nyala.emission_energy_multiplier = 0.25+malam*1.8
	for l in lampu: l.visible = malam > 0.1; l.light_energy = malam*1.6

# ---------- bentuk tambahan ----------
func _kelopak() -> ArrayMesh:  # helai melengkung dua sisi, panjang 1 ke +z
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		for j in 7:
			var tri := [[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]
			for sisi in [1.0,-1.0]:
				for n in 6:
					var c: Array = tri[n if sisi > 0 else 5-n]
					var a: float = (i+c[0])/4.0-0.5; var t: float = (j+c[1])/7.0
					var x := a*sin(PI*pow(t,0.75)*0.96+0.06)
					s.set_normal(Vector3(-1.6*x,1.0,-0.7*t).normalized()*float(sisi))
					s.add_vertex(Vector3(x,t*t*0.35+x*x*0.8,t))
	return s.commit()

func helai(p: Vector3, lebar: float, panjang: float, warna: String, yaw: float, angkat: float) -> void:
	if not meshes.has("helai"): meshes["helai"] = _kelopak()
	_taruh("helai",Transform3D(Basis.from_euler(Vector3(-angkat,yaw,0))*Basis.from_scale(Vector3(lebar,panjang,panjang)),p),warna)

func air(at: Vector3, r: float) -> void:
	var m := PlaneMesh.new(); m.size = Vector2(r*2,r*2)
	var sh := Shader.new()
	sh.code = "shader_type spatial; varying vec2 q; void vertex(){ q = VERTEX.xz; } void fragment(){ float d = length(q)/%.1f; if (d > 1.0) discard; vec2 g = vec2(cos(q.x*1.7+TIME*1.1)+cos((q.x+q.y)*2.9-TIME*1.6), cos(q.y*2.1-TIME*0.9)+cos((q.x-q.y)*3.3+TIME*1.3))*0.035; NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(g.x,0.0,g.y,0.0)).xyz); ALBEDO = mix(vec3(0.02,0.13,0.13),vec3(0.08,0.3,0.24),d*d); ROUGHNESS = 0.04; METALLIC = 0.35; SPECULAR = 0.8; }" % r
	var mt := ShaderMaterial.new(); mt.shader = sh
	var o := MeshInstance3D.new(); o.mesh = m; o.material_override = mt; o.position = at; induk.add_child(o)

func atap(c: Vector3, lebar: float, tinggi: float, warna: Array) -> void:  # genteng satu per satu, sudut melentik
	var baris := 7; var dz := lebar*0.75/baris
	for sisi in 4:
		var yaw := sisi*PI/2; var b := Basis(Vector3.UP,yaw)
		for r in baris:
			var t := float(r)/baris; var w := lebar*(1.0-0.75*t)
			var dy := tinggi*(pow(t+1.0/baris,1.6)-pow(t,1.6))
			var n := int(w*2.0/0.42)+1
			for i in n:
				var x := -w+(i+0.5)*w*2.0/n
				var y := tinggi*pow(t,1.6)+0.55*pow(absf(x)/lebar,4.0)*(1.0-t)
				kotak(c+b*Vector3(x,y+dy*0.5,w-dz*0.5),Vector3(snappedf(w*2.0/n,0.05),0.09,snappedf(Vector2(dz,dy).length()+0.12,0.05)),warna[(i+r)%warna.size()],Vector3(atan2(dy,dz),yaw,0))
	benda("tabung",c+Vector3(0,tinggi+0.1,0),Vector3(lebar*0.27,0.3,lebar*0.27),"6e2f1f")
	benda("bola",c+Vector3(0,tinggi+0.65,0),Vector3(0.25,0.5,0.25),"e8bd55")

func lentera(p: Vector3) -> void:  # lentera batu
	for l in [[0.45,0.2,0.1],[0.16,0.9,0.65],[0.38,0.14,1.17]]:
		benda("tabung",p+Vector3(0,l[2],0),Vector3(l[0],l[1],l[0]),"9b978c")
	benda("bola",p+Vector3(0,1.42,0),Vector3(0.2,0.2,0.2),"ffd58a",Vector3.ZERO,true)
	for i in 4: kotak(p+Vector3(cos(i*PI/2+PI/4)*0.27,1.42,sin(i*PI/2+PI/4)*0.27),Vector3(0.09,0.4,0.09),"77746a")
	benda("bola",p+Vector3(0,1.72,0),Vector3(0.55,0.2,0.55),"6f6c63")
	benda("bola",p+Vector3(0,1.95,0),Vector3(0.12,0.15,0.12),"6f6c63")

# ---------- Kolam Teratai ----------
func _teratai() -> void:
	air(Vector3(0,0.14,0),18.0); padat(Vector3.ZERO,15.0,15.0)
	for i in 90:  # batu tepi dan alang-alang
		var s := i*TAU/90; var p := Vector3(sin(s)*18.2,0.15,cos(s)*18.2)
		benda("bola",p,Vector3(0.75,0.45,0.6)*acak.randf_range(0.8,1.3),["9d998c","87847a","a9a392"][i%3],Vector3(0,s,0))
		if i%3 == 0:
			for k in 7: helai(p*1.05,0.16,acak.randf_range(0.9,1.7),["4f7f35","6b9a42"][k%2],k*0.9,acak.randf_range(1.0,1.4))
	for i in 46:  # daun dan bunga teratai
		var s := acak.randf()*TAU; var p := Vector3(sin(s),0,cos(s))*acak.randf_range(7.5,16.5)+Vector3(0,0.17,0)
		if absf(p.x) < 2.2 and p.z < 0.0: continue
		var r := acak.randf_range(0.45,0.9)
		benda("tabung",p,Vector3(r,0.02,r),["3f7f3a","559447","2f6b35"][i%3])
		if i%2 == 0:
			var warna: String = ["f59ac0","ffffff","ee6f9f"][i%3]
			for lapis in [[9,0.62,0.25],[7,0.52,0.7],[5,0.38,1.15]]:
				for k in lapis[0]: helai(p+Vector3(0,0.1,0),0.27,lapis[1],warna,k*TAU/lapis[0]+lapis[2],lapis[2])
			benda("bola",p+Vector3(0,0.3,0),Vector3(0.13,0.09,0.13),"f4c430")
	for i in 40:  # jembatan lengkung
		var t := i/39.0; var p := Vector3(0,lerpf(0.25,1.05,t)+sin(t*PI)*0.9,lerpf(-20.0,-6.0,t))
		var miring := -atan((0.8+cos(t*PI)*PI*0.9)/14.0)
		kotak(p,Vector3(2.8,0.14,0.34),["9a6840","8a5a34","a87448"][i%3],Vector3(miring,0,0))
		for sx in [-1.35,1.35]:
			kotak(p+Vector3(sx,0.9,0),Vector3(0.14,0.12,0.42),"6e2f1f",Vector3(miring,0,0))
			if i%3 == 0:
				benda("tabung",p+Vector3(sx,0.45,0),Vector3(0.08,0.95,0.08),"6e2f1f")
				benda("bola",p+Vector3(sx,1.05,0),Vector3(0.11,0.13,0.11),"e8bd55")
	for x in range(-12,13):  # panggung pendopo
		kotak(Vector3(x*0.48,0.98,0),Vector3(0.46,0.18,12.0),["8a5a34","96663e"][absi(x)%2])
	for x in [-5.4,-1.8,1.8,5.4]:
		for z in [-5.4,-1.8,1.8,5.4]:
			benda("tabung",Vector3(x,0.45,z),Vector3(0.2,0.95,0.2),"4a3020")
			if absf(x) > 5.0 or absf(z) > 5.0:
				benda("tabung",Vector3(x,3.0,z),Vector3(0.17,3.8,0.17),"7a3a22")
				for dy in [1.2,4.75]: benda("tabung",Vector3(x,dy,z),Vector3(0.3,0.24,0.3),"e8bd55")
	atap(Vector3(0,4.9,0),7.6,2.6,["b0452f","9c3a28","bd5338"])
	atap(Vector3(0,7.2,0),4.4,2.4,["b0452f","9c3a28"])
	for sx in [-2.0,2.0]: orang(Vector3(sx,1.07,1.0),-sx*PI/4,"3d6a8a" if sx < 0 else "c45a6a",Orang.berdiri())
	for i in 10:
		var s := (i+0.5)*TAU/10
		lentera(Vector3(sin(s)*20.0,0,cos(s)*20.0))
	papan(Vector3(0,3.4,-21.5),"KOLAM TERATAI")

# ---------- Hutan Bambu ----------
func _bambu() -> void:
	for i in 70:  # setapak batu pipih
		var z := -23.0+i*0.5
		kotak(Vector3(sin(i*2.1)*0.55,0.05,z),Vector3(1.5,0.14,0.42),["a5a094","8f8b80","b3ad9e"][i%3],Vector3(0,sin(i*1.3)*0.25,0))
		for sx in [-1.0,1.0]: benda("bulir",Vector3(sx*1.8+acak.randf_range(-0.3,0.3),0.08,z),Vector3(0.35,0.16,0.35),["4f7f35","6b9a42","3f6b30"][i%3])
	for i in 130:  # rumpun bambu beruas
		var sx := -1.0 if i%2 == 0 else 1.0
		var p := Vector3(sx*acak.randf_range(3.6,19.0),0,acak.randf_range(-22.0,21.0))
		if absf(p.x) < 8.5 and p.z > 6.0: continue
		var tinggi := acak.randf_range(6.0,9.5); var lean := -sx*acak.randf_range(0.0,0.1)
		var b := Basis(Vector3.BACK,lean)
		var warna: String = ["8fae3e","a3bd4a","759a35","b9b85a"][i%4]
		for k in 8:
			var h := tinggi/8.0
			benda("ruas",p+b*Vector3(0,(k+0.5)*h,0),Vector3(0.11,h-0.04,0.11),warna,Vector3(0,0,lean))
			benda("ruas",p+b*Vector3(0,(k+1)*h,0),Vector3(0.14,0.06,0.14),"d8cf8a",Vector3(0,0,lean))
		for k in 16:
			var q := p+b*Vector3(0,tinggi*acak.randf_range(0.55,1.03),0)
			var yaw := acak.randf()*TAU
			helai(q+Vector3(sin(yaw),0,cos(yaw))*0.25,0.2,acak.randf_range(0.6,1.1),["5f8f2f","7aab3c","91bd48"][k%3],yaw,acak.randf_range(-0.6,0.2))
	for z in [-22.0,-12.0,-2.0]:  # gapura kayu
		for sx in [-2.3,2.3]:
			benda("tabung",Vector3(sx,1.9,z),Vector3(0.2,3.8,0.2),"b8402a")
			kotak(Vector3(sx,0.25,z),Vector3(0.6,0.5,0.6),"6f6c63")
		kotak(Vector3(0,3.45,z),Vector3(5.2,0.24,0.26),"b8402a")
		for i in range(-7,8): kotak(Vector3(i*0.42,4.0+i*i*0.006,z),Vector3(0.45,0.26,0.5),"2f2a28",Vector3(0,0,atan(i*0.029)))
	for z in [-17.0,-7.0,3.0]:
		for sx in [-2.6,2.6]: lentera(Vector3(sx,0,z))
	var c := Vector3(0,0,14); padat(c,5.5,4.5)  # rumah teh
	for x in range(-11,12): kotak(c+Vector3(x*0.5,0.6,0),Vector3(0.48,0.22,9.0),["9a6840","8a5a34"][absi(x)%2])
	for x in [-5.0,0.0,5.0]:
		for z in [-4.0,4.0]: benda("tabung",c+Vector3(x,2.3,z),Vector3(0.18,4.4,0.18),"4a3020")
	for x in range(-9,10):  # dinding kertas berkisi
		kotak(c+Vector3(x*0.52,2.2,4.0),Vector3(0.07,3.0,0.12),"5a3a24")
		if x%3 == 0: benda("bola",c+Vector3(x*0.52,2.2,4.12),Vector3(0.7,1.3,0.03),"ffe6bd",Vector3.ZERO,true)
	for y in [1.2,2.2,3.2]: kotak(c+Vector3(0,y,4.0),Vector3(10.0,0.08,0.14),"5a3a24")
	atap(c+Vector3(0,4.4,0),6.6,2.8,["4a5a52","56685e","3f4e47"])
	benda("tabung",c+Vector3(0,1.1,0),Vector3(1.0,0.14,1.0),"6e4a2c")
	benda("bola",c+Vector3(0,1.38,0),Vector3(0.22,0.18,0.22),"3a6a62")
	for i in 4:
		var s := i*PI/2
		benda("tabung",c+Vector3(sin(s)*0.6,1.24,cos(s)*0.6),Vector3(0.09,0.12,0.09),"f2eee2")
		if i != 2: orang(c+Vector3(sin(s)*1.6,0.15,cos(s)*1.6),s+PI,["7a5a9a","3d7a4a","b86a3a","b86a3a"][i],Orang.duduk())
	papan(Vector3(0,4.55,-22.4),"HUTAN BAMBU")
