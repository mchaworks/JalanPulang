extends "res://scripts/houses.gd"
# Area wisata Danau Ranau dan siluet Gunung Seminung.

const BANGKU_RANAU = preload("res://scripts/bangku.gd")
var peaks: Array = []

func scenery_start() -> void:
	await super()
	build_area()
	build_shore_trees()
	build_seminung()
	_puncak = Vector3.INF  # paksa kirim warna kabut ke gunung yang baru dibuat
	scenery(0)

# nilai terakhir yang dikirim ke shader: menulis ulang uniform yang sama tidak mengubah
# apa pun di layar, tapi memaksa driver menyiapkan ulang materialnya
var _puncak := Vector3.ZERO  # [haze, thick, light]

func scenery(dt: float) -> void:
	super(dt)
	water_mat.set_shader_parameter("rain",rain_mix)
	var thick := Fog.mountain_thick(fog_mix,rain_mix)
	var light := clampf(0.2+sun.light_energy,0.2,1.0)
	var haze := sky.sky_horizon_color
	var now := Vector3(haze.r*1000.0+haze.g*10.0+haze.b,thick*1000.0,light*1000.0)
	var changed := _puncak != now
	_puncak = now
	for m in peaks:
		if changed:
			m.set_shader_parameter("haze",haze)
			m.set_shader_parameter("thick",thick)
			m.set_shader_parameter("light",light)
		m.set_shader_parameter("sun_dir",sun.global_transform.basis.z)
	water_mat.set_shader_parameter("sun_dir",sun.global_transform.basis.z)
	water_mat.set_shader_parameter("sun_color",sun.light_color*sun.light_energy)

func build_area() -> void:
	var b := []; var roof := []; var lamps := []
	var put := func(x: float, z: float, o: Vector3, s: Vector3, c: String): part(b,Vector3(x,PAD_Y,z),0.0,o,s,c)
	# parkir dan jalur ke dermaga
	drape(b,Vector3(-2,PAD_Y,66),0.0,Vector3(0,0.03,0),Vector3(10,0.06,16),"6e6a62")
	for i in 7: drape(b,Vector3(-2,PAD_Y,59.5+i*2.2),0.0,Vector3(0,0.09,0),Vector3(4,0.02,0.1),"e8e2d0")
	# jalur diteruskan sampai lereng bertemu papan dermaga, berapa pun bentuk tanahnya
	var tepi := -40.0
	while tepi > -60.0 and hgt(tepi,90.0) > DECK_Y: tepi -= 0.5
	drape(b,Vector3((tepi+6.0)*0.5,PAD_Y,90),0.0,Vector3(0,0.02,0),Vector3(6.0-tepi,0.06,3),"827a6c")
	# dermaga: papan, tiang, pagar satu sisi
	for i in 38:
		var x := DOCK.position.x+0.6+i*1.2
		if hgt(x,90.0) > DECK_Y+0.1: continue  # terkubur: tiang jangan menyembul dari tanah
		part(b,Vector3(x,DECK_Y-0.07,90),0.0,Vector3.ZERO,Vector3(1.12,0.14,3.2),"72503a" if i%2 == 0 else "83603f")
		if i%3 == 0:
			for z in [88.5,91.5]: part(b,Vector3(x,DECK_Y-1.3,z),0.0,Vector3.ZERO,Vector3(0.22,2.5,0.22),"4a3320")
			part(b,Vector3(x,DECK_Y,88.5),0.0,Vector3(0,0.45,0),Vector3(0.14,0.9,0.14),"72503a")
	# warung menghadap danau (barat)
	put.call(-10,112.5,Vector3(1.8,1.4,0),Vector3(0.2,2.8,8),"d6c7ac")
	for z in [-3.9,3.9]:
		put.call(-10,112.5,Vector3(0,1.4,z),Vector3(3.8,2.8,0.18),"b9794a")
		put.call(-10,112.5,Vector3(-2.8,1.4,z),Vector3(0.14,2.8,0.14),"72503a")
	part(roof,Vector3(-10.4,PAD_Y+3.5,112.5),0.0,Vector3.ZERO,Vector3(6.4,1.4,9),"985642")
	put.call(-10,112.5,Vector3(-1.6,0.55,0),Vector3(0.6,1.1,6),"72503a")
	for i in 14: put.call(-10,109.9+i*0.4,Vector3(-1.6,1.3,0),Vector3(0.22,0.4,0.22),["d9433a","f0b429","5aa05a"][i%3])
	for z in [103.0,108.0]:
		put.call(-17,z,Vector3(0,0.75,0),Vector3(1.3,0.08,1.3),"987451")
		put.call(-17,z,Vector3(0,0.37,0),Vector3(0.12,0.74,0.12),"4a3320")
		for dz in [-1.0,1.0]:
			put.call(-17,z,Vector3(0,0.45,dz),Vector3(0.48,0.08,0.48),"327b91")
			for y in [0.73,0.9]: put.call(-17,z,Vector3(0,y,dz*1.22),Vector3(0.44,0.1,0.04),"3f93a8")
			for dx in [-0.19,0.19]:
				for k in [-0.18,0.18]: put.call(-17,z,Vector3(dx,0.22,dz+k),Vector3(0.055,0.44,0.055),"276274")
	papan(Vector3(-10,PAD_Y,112.5),0.0,Vector3(-2.89,2.45,0),-1.0,3.6,0.5,"WARUNG KOPI RANAU\nkopi · pisang goreng")
	part(fine,Vector3(-10,PAD_Y,112.5),0.0,Vector3(-2.8,2.72,0),Vector3(0.18,0.18,7.9),"72503a",false)
	# gazebo
	for x in [-2.0,2.0]:
		for z in [-2.0,2.0]: put.call(-30,62,Vector3(x,1.35,z),Vector3(0.22,2.7,0.22),"72503a")
	put.call(-30,62,Vector3(0,0.1,0),Vector3(4.6,0.2,4.6),"83603f")
	part(roof,Vector3(-30,PAD_Y+3.3,62),0.0,Vector3.ZERO,Vector3(5.6,1.3,5.6),"985642")
	for x: float in [-2.0,2.0]:
		for z: float in [-2.0,2.0]: put.call(-30+x,62+z,Vector3(0,0.3,0),Vector3(0.36,0.2,0.36),"8f8a80")  # umpak
	for h: float in [0.6,0.95]:  # pagar tiga sisi, sisi setapak terbuka
		put.call(-32,62,Vector3(0,h,0),Vector3(0.07,0.07,4.0),"72503a")
		for z: float in [60.0,64.0]: put.call(-30,z,Vector3(0,h,0),Vector3(4.0,0.07,0.07),"72503a")
	for k in range(1,8):
		put.call(-32,60+k*0.5,Vector3(0,0.58,0),Vector3(0.05,0.75,0.05),"83603f")
		for z: float in [60.0,64.0]: put.call(-32+k*0.5,z,Vector3(0,0.58,0),Vector3(0.05,0.75,0.05),"83603f")
	for s: float in [-2.82,2.82]:  # lisplang atap
		part(b,Vector3(-30,PAD_Y+2.65,62),0.0,Vector3(s,0,0),Vector3(0.08,0.18,5.7),"e8e2d0",false)
		part(b,Vector3(-30,PAD_Y+2.65,62),0.0,Vector3(0,0,s),Vector3(5.7,0.18,0.08),"e8e2d0",false)
	put.call(-30,62,Vector3(0,0.82,0),Vector3(1.2,0.08,1.2),"a9825a")  # meja
	put.call(-30,62,Vector3(0,0.5,0),Vector3(0.14,0.6,0.14),"4a3320")
	# bangku menghadap danau
	var duduk := []
	for z: float in [96.0,101.0,116.0]:
		duduk.append([Transform3D(Basis.IDENTITY,Vector3(-28,PAD_Y+0.06,z)),Color.WHITE])
		add_box(Vector2(-28,z),0.0,Vector2(0.3,0.9),0.95)
	batch(BANGKU_RANAU.badan(),null,duduk,"detail",1); batch(BANGKU_RANAU.baut(),null,duduk,"detail",0,30.0)
	# lampu, tempat sampah, papan informasi
	for x in [-38.0,-24.0,-10.0,2.0]:
		put.call(x,87.6,Vector3(0,1.3,0),Vector3(0.12,2.6,0.12),"3d3a36")
		part(lamps,Vector3(x,PAD_Y,87.6),0.0,Vector3(0,2.7,0),Vector3(0.3,0.3,0.3),"ffd6a0")
	part(lamps,Vector3(-30,PAD_Y,62),0.0,Vector3(0,2.5,0),Vector3(0.3,0.3,0.3),"ffd6a0")
	part(lamps,Vector3(-10.5,PAD_Y,112.5),0.0,Vector3(0,2.6,0),Vector3(0.2,0.15,6),"ffd6a0")
	for p in [Vector2(-7.5,84),Vector2(-14,117),Vector2(-27,66)]: put.call(p.x,p.y,Vector3(0,0.4,0),Vector3(0.5,0.8,0.5),"355b3d")
	put.call(1,84,Vector3(0,1.3,0),Vector3(0.15,1.2,2.2),"d6c7ac")
	for z in [-1.0,1.0]: put.call(1,84,Vector3(0,0.9,z),Vector3(0.12,1.8,0.12),"72503a")
	sign_at(Vector3(-40,PAD_Y+1.6,87),"Spot foto",true)
	sign_at(Vector3(565,6.0,8),"Danau Ranau\n600 m",true)
	for set_ in [[bulat(),b],[atap(0.22),roof]]:
		batch_one(set_[0],bulat_mat(true) if set_[1] == b else atap_mat(true),set_[1],"detail")
		(get_child(get_child_count()-1) as MultiMeshInstance3D).cast_shadow = 1
	batch_one(BoxMesh.new(),lamp_mat,lamps,"detail")

func build_shore_trees() -> void:
	var list := []
	for i in 260:  # berkelompok, ada celah pandang
		var t := wrapf(i*TAU/260.0,-PI,PI)
		if absf(t) < 0.22 or noise(i/9.0,3.0) < 0.5: continue
		var p := lake_point(t,69.0+hash2(i,61)*6.0)
		if branch_dist(p) < 9.0 or RANAU_BERSIH.any(func(r): return r.grow(2.5).has_point(p)): continue
		list.append(p)
	list.append_array([Vector2(-24,54),Vector2(-31,71),Vector2(-30,122),Vector2(-5,124)])
	var all := list
	for v in 3:
		var mesh: ArrayMesh = call("broad",v)
		list = all.filter(func(q): return int(hash2(q.x,q.y)*3.0)%3 == v)
		var entries := []
		for i in list.size():
			var p: Vector2 = list[i]
			var k := 0.65+hash2(i,62)*0.75
			var basis_t := Basis(Vector3.UP,hash2(i,63)*TAU).scaled(Vector3(k,k*(0.8+hash2(i,64)*0.5),k))
			entries.append([Transform3D(basis_t,Vector3(p.x,hgt(p.x,p.y)-0.2,p.y)),Color(0.8+hash2(i,65)*0.35,0.85+hash2(i,66)*0.25,0.85)])
			trees[Vector2i(floori(p.x/4),floori(p.y/4))] = p
			add_box(p,0.0,Vector2(0.3,0.3),4.0)
		batch(mesh,tree_mat(),entries,"detail",1)

# satu gunung: tapak lonjong, puncak miring, punggung bukit tak beraturan
func massif(at: Vector2, radius: float, height: float, stretch: float, lean: Vector2, seed_: float, haze_mix: float) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(i: int, j: int) -> Vector3:
		var a := (i%96)*TAU/96.0; var u := j/22.0
		var ca := cos(a); var sa := sin(a)
		# punggungan besar dan alur kecil, sedikit memilin ke arah puncak
		var t := a+(noise(u*3.0+seed_,seed_)-0.5)*0.9
		var ridge := 1.0-absf(noise(cos(t)*3.2+seed_,sin(t)*3.2)*2.0-1.0)
		var rib := noise(cos(t)*9.0,sin(t)*9.0+seed_)-0.5
		var carve := (pow(ridge,2.0)*0.14+rib*0.05)*sin(minf(1.0,u*1.08)*PI)
		# satu sisi landai, sisi lain curam
		var side := 1.0+0.2*cos(a-seed_)+0.07*sin(2.0*a+seed_*2.0)
		var r := radius*cos(u*PI*0.5)*side*(0.94+carve)  # kubah membulat
		var y := height*(0.35*u+0.65*sin(u*PI*0.5))+(noise((i%96)*0.21+seed_,j*0.45)-0.5)*height*0.03*sin(u*PI)
		return Vector3(at.x+ca*r+lean.x*u*u,y-12.0,at.y+sa*r*stretch+lean.y*u*u)
	# normal halus per titik, supaya lerengnya tidak bersegi-segi
	var put := func(i: int, j: int):
		var n := Vector3.UP
		if j < 22:
			n = (point.call(i,j+1)-point.call(i,maxi(j-1,0))).cross(point.call(i+1,j)-point.call(i+95,j)).normalized()
			if n.y < 0: n = -n
		st.set_normal(n); st.add_vertex(point.call(i,j))
	for i in 96:
		for j in 22:
			for q: Vector2i in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i,j+1),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				put.call(q.x,q.y)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 haze : source_color; uniform float light = 1.0; uniform float haze_mix = 0.4; uniform float top = 400.0; uniform float thick = 0.0;
uniform vec3 sun_dir = vec3(0.6,0.55,-0.4);
varying vec3 w; varying vec3 n;
void vertex(){ w = VERTEX; n = NORMAL; vec3 d = VERTEX-CAMERA_POSITION_WORLD; float m = length(d); if (m > 850.0) VERTEX = CAMERA_POSITION_WORLD+d*((850.0+(m-850.0)*0.05)/m); }
float h21(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float vn(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	vec2 q = vec2(w.x+w.z, w.y*1.6);
	float broad = vn(q/70.0)*0.65+vn(q/27.0)*0.35;  // petak hutan lebat, semak, dan ladang
	float crown = vn(q/8.0);  // tajuk pohon
	vec3 c = mix(vec3(0.16,0.27,0.13),vec3(0.21,0.33,0.15),smoothstep(0.35,0.65,broad));
	c = mix(c,vec3(0.28,0.35,0.15),smoothstep(0.62,0.72,broad)*(1.0-smoothstep(0.12,0.32,w.y/top)));  // kebun di kaki gunung
	c *= 0.93+0.14*crown;
	float steep = 1.0-clamp(abs(n.y),0.0,1.0);
	float rock = smoothstep(0.68,0.9,w.y/top+(broad-0.5)*0.35+steep*0.12);
	c = mix(c,vec3(0.27,0.30,0.20),rock*0.35);
	c *= (0.45+0.9*clamp(dot(n,normalize(sun_dir)),0.0,1.0))*light;
	ALBEDO = mix(mix(c,haze,clamp(haze_mix+0.18+0.3*(1.0-smoothstep(0.0,top*0.45,w.y)),0.0,0.9)),haze,thick);
}"""
	var m := ShaderMaterial.new(); m.shader = sh
	m.set_shader_parameter("haze_mix",haze_mix); m.set_shader_parameter("top",height)
	peaks.append(m); var puncak := inst(st.commit(),m); puncak.extra_cull_margin = 2000.0; puncak.ignore_occlusion_culling = true

func build_seminung() -> void:
	massif(Vector2(-1520,200),660.0,560.0,1.25,Vector2(30,-70),2.0,0.28)  # Seminung
	massif(Vector2(-1250,60),260.0,100.0,1.8,Vector2(25,40),3.3,0.42)  # bukit berlapis di kaki
	massif(Vector2(-1310,-150),290.0,145.0,1.5,Vector2(-30,10),9.1,0.36)
	massif(Vector2(-1420,-330),340.0,230.0,1.4,Vector2(-20,40),7.0,0.45)
	massif(Vector2(-1400,720),380.0,260.0,1.2,Vector2(0,-50),11.0,0.5)
	massif(Vector2(-1280,330),230.0,120.0,1.9,Vector2(20,30),5.0,0.15)  # bukit depan
	build_shore_detail()
	build_facilities()

func waterline(t: float) -> Vector2:
	var d := 40.0
	while d < 78.0 and hgt(lake_point(t,d).x,lake_point(t,d).y) < -1.95: d += 0.5
	return lake_point(t,d)

func build_shore_detail() -> void:
	var stones := []; var boulders := []; var roots := []; var grass_ := []
	for i in 1100:
		var t := wrapf(i*TAU/1100.0,-PI,PI)
		if absf(t) < 0.2: continue  # area dermaga tetap bersih
		var p := waterline(t); var out := (p-LAKE).normalized()
		p += out*(hash2(i,201)*3.0-1.0)
		var section := noise(i/45.0,21.0)  # ruas berbatu, berumput, atau berpasir
		var k := 0.25+hash2(i,202)*0.45
		var tf := Transform3D(Basis(Vector3.UP,hash2(i,203)*TAU).scaled(Vector3.ONE*k),Vector3(p.x,hgt(p.x,p.y),p.y))
		if section > 0.6: stones.append([tf,Color("77736a").darkened(hash2(i,204)*0.3)])
		elif section < 0.42: grass_.append([tf.scaled_local(Vector3.ONE*2.2),Color.WHITE])
		if i%47 == 0 and branch_dist(p) > 9.0:
			boulders.append([tf.scaled_local(Vector3.ONE*(1.6/k*0.9)),Color("6c685e")]); block_rock(p,1.0)
		if i%23 == 0:
			for r in 3:
				var dir_ := Basis(Vector3.UP,atan2(-out.x,-out.y)+(r-1)*0.5)
				roots.append([Transform3D(dir_*Basis.from_scale(Vector3(0.16,0.12,2.6)),tf.origin+dir_.z*1.2+Vector3.UP*0.08),Color("4a3626")])
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.roughness = 0.6
	batch(call("stone",4,0.4,0.55),m,stones,"clutter")
	batch(call("stone",8,0.8,0.8),m,boulders,"detail")
	batch(BoxMesh.new(),m,roots,"clutter")
	batch(call("tuft",14,0.7,0.35,0.04,"3d5a22","9fb050",0.2),m,grass_,"clutter")

func build_facilities() -> void:
	var w := []; var glow := []
	var put := func(x: float, z: float, o: Vector3, s: Vector3, c: String): part(w,Vector3(x,PAD_Y,z),0.0,o,s,c)
	# jalan setapak parkir - gazebo - bangku
	ribbon([Vector2(-6.9,62),Vector2(-29.5,62)],1.6,0.05,"8f8675")
	ribbon([Vector2(-25,62),Vector2(-25,118)],1.6,0.05,"8f8675")
	# warung: rak pajang, gelas, lampu gantung
	for y in [1.1,1.7,2.3]:
		put.call(-8.5,112.5,Vector3(0,y,0),Vector3(0.4,0.07,6.0),"72503a")
		for i in 16: put.call(-8.5,109.8+i*0.36,Vector3(0,y+0.18,0),Vector3(0.18,0.28,0.18),["d9433a","f0b429","5aa05a","e8e2d0","327b91"][(i+int(y*3))%5])
	for z in [103.0,108.0]:
		for x in [-0.3,0.3]: put.call(-17+x,z,Vector3(0,0.86,0),Vector3(0.13,0.15,0.13),"f4f4ee")
	for z in [109.5,112.5,115.5]: part(glow,Vector3(-12.6,PAD_Y,z),0.0,Vector3(0,2.45,0),Vector3(0.18,0.24,0.18),"ffc066")
	for z in [109.5,112.5,115.5]: put.call(-12.6,z,Vector3(0,2.7,0),Vector3(0.025,0.28,0.025),"2e2e30")  # gantungan lampion
	for z in [110.0,115.0]: put.call(-10.5,z,Vector3(0,2.75,0),Vector3(0.025,0.18,0.025),"2e2e30")
	for i in 4: call("parked",Vector3(1.6,hgt(1.6,60.6+i*1.7),60.6+i*1.7),PI/2+0.12,i)
	# papan informasi beratap
	part(w,Vector3(1,PAD_Y,84),0.0,Vector3(0,2.1,0),Vector3(0.7,0.14,2.6),"8a3f2c")
	papan(Vector3(1,PAD_Y,84),0.0,Vector3(-0.1,1.3,0),-1.0,1.9,0.95,"DANAU RANAU\nGunung Seminung\ndi seberang danau")
	# bingkai foto menghadap Seminung
	for z in [-1.5,1.5]: put.call(-37,80,Vector3(0,1.2,z),Vector3(0.2,2.4,0.2),"72503a")
	put.call(-37,80,Vector3(0,2.45,0),Vector3(0.22,0.22,3.3),"72503a")
	put.call(-37,80,Vector3(0,0.06,0),Vector3(3.0,0.1,3.6),"83603f")
	for z in [-1.5,1.5]: round_blocks.append([Vector2(-37,80+z),0.25])
	# perahu tertambat di dermaga
	for i in 2:
		var at := Vector3(-70.0+i*14.0,-2.0,93.6)
		part(w,at,0.0,Vector3(0,0.12,0),Vector3(3.6,0.35,1.2),"7a4a2c")
		for z in [-0.62,0.62]: part(w,at,0.0,Vector3(0,0.34,z),Vector3(3.6,0.16,0.1),["c8382e","4f6fa8"][i])
	# hiasan warung: papan dinding, umbul-umbul, kursi bar, pot bunga, payung, papan menu
	for n in 11: put.call(-8.09,112.5,Vector3(0,1.4,-3.5+n*0.7),Vector3(0.03,2.8,0.05),"b0a088")
	for n in 22: part(w,Vector3(-13.55,PAD_Y,108.3+n*0.4),0.0,Vector3(0,2.66,0),Vector3(0.05,0.28,0.34),"c8382e" if n%2 == 0 else "f4efe2",false)
	for i in 4:
		var z := 110.3+i*1.5
		put.call(-12.7,z,Vector3(0,0.66,0),Vector3(0.38,0.08,0.38),"a9703c")
		put.call(-12.7,z,Vector3(0,0.31,0),Vector3(0.09,0.62,0.09),"2e2e30")
		put.call(-12.7,z,Vector3(0,0.025,0),Vector3(0.34,0.05,0.34),"2e2e30")
	var npot := 0
	for p: Vector2 in [Vector2(-13.3,108.0),Vector2(-13.3,117.0),Vector2(-27.2,59.0),Vector2(-27.2,65.0),Vector2(-36.6,77.6),Vector2(-36.6,82.4),Vector2(-6.5,74.5)]:
		pot(w,Vector3(p.x,hgt(p.x,p.y),p.y),npot); npot += 1
	for z: float in [103.0,108.0]:
		put.call(-17,z,Vector3(0,1.6,0),Vector3(0.07,1.6,0.07),"d8d2c0")
		var tudung := inst(cylinder(0.05,1.35,0.5,20),mat(Color("e0752e" if z < 105.0 else "2f8a8a")))
		tudung.position = Vector3(-17,PAD_Y+2.5,z); tudung.visibility_range_end = 250.0
	put.call(-14,117.9,Vector3(0,0.55,0),Vector3(0.08,1.1,1.15),"5b3b25")
	papan(Vector3(-14,PAD_Y,117.9),0.0,Vector3(-0.06,0.68,0),-1.0,1.0,0.7,"MENU\nkopi 5rb\nmie rebus 10rb","23352c","f4efe2")
	# untaian lampu: tepi dermaga dan keliling gazebo
	var kabel := []
	for i in 3: untai(kabel,glow,Vector3(-38+i*14,PAD_Y+2.62,87.6),Vector3(-24+i*14 if i < 2 else 2,PAD_Y+2.62,87.6),16)
	var sudut := [Vector3(-32,0,60),Vector3(-28,0,60),Vector3(-28,0,64),Vector3(-32,0,64)]
	for i in 4: untai(kabel,glow,sudut[i]+Vector3.UP*(PAD_Y+2.6),sudut[(i+1)%4]+Vector3.UP*(PAD_Y+2.6),8)
	batch(BoxMesh.new(),mat(Color.WHITE,true),kabel,"clutter")
	var plain := StandardMaterial3D.new(); plain.vertex_color_use_as_albedo = true; plain.vertex_color_is_srgb = true; plain.roughness = 0.9
	batch(bulat(),bulat_mat(true),w,"detail"); batch(BoxMesh.new(),lamp_mat,glow,"detail")
	detail_perabot()

# untaian lampu kendur dari a ke b
func untai(kabel: Array, lampu: Array, a: Vector3, b: Vector3, ruas: int) -> void:
	var lalu := a
	for i in range(1,ruas+1):
		var t := float(i)/ruas
		var p := a.lerp(b,t)+Vector3.DOWN*(1.2*t*(1.0-t))
		kabel.append([Transform3D(Basis.looking_at(p-lalu)*Basis.from_scale(Vector3(0.018,0.018,lalu.distance_to(p))),(p+lalu)*0.5),Color("2e2e30")])
		if i < ruas: lampu.append([Transform3D(Basis.from_scale(Vector3(0.09,0.13,0.09)),p+Vector3.DOWN*0.08),Color("ffc066" if i%3 else "ff8a5c")])
		lalu = p

func pot(list: Array, at: Vector3, i: int) -> void:
	part(list,at,0.0,Vector3(0,0.18,0),Vector3(0.36,0.36,0.36),"a4532f",false)
	part(list,at,0.0,Vector3(0,0.5,0),Vector3(0.48,0.34,0.48),"3f7a34",false)
	for k in 5:
		part(list,at,0.0,Vector3(cos(k*1.26)*0.18,0.68+(k%2)*0.07,sin(k*1.26)*0.18),Vector3(0.12,0.1,0.12),["f4e04d","f08a9b","ffffff","e8622c"][i%4],false)

# rincian perabot: semua tanpa tabrakan, digambar dari dekat saja
func detail_perabot() -> void:
	var d := []
	var q := func(x: float, z: float, o: Vector3, u: Vector3, c: String): part(d,Vector3(x,PAD_Y,z),0.0,o,u,c,false)
	var kayu_tua := "4a3320"; var besi := "2e2e30"
	for z: float in [103.0,108.0]:  # meja kopi
		for n in [-2,-1,1,2]: q.call(-17,z,Vector3(n*0.24-signf(n)*0.12,0.794,0),Vector3(0.012,0.008,1.28),"6b5030")  # sambungan papan
		for k: float in [-0.56,0.56]:
			q.call(-17,z,Vector3(k,0.67,0),Vector3(0.06,0.09,1.18),kayu_tua)
			q.call(-17,z,Vector3(0,0.67,k),Vector3(1.18,0.09,0.06),kayu_tua)
			for j: float in [-0.56,0.56]: q.call(-17,z,Vector3(k,0.797,j),Vector3(0.035,0.012,0.035),besi)  # paku
		q.call(-17,z,Vector3(0,0.04,0),Vector3(0.7,0.08,0.1),kayu_tua); q.call(-17,z,Vector3(0,0.04,0),Vector3(0.1,0.08,0.7),kayu_tua)
		for x: float in [-0.3,0.3]:
			q.call(-17+x,z,Vector3(0,0.797,0),Vector3(0.22,0.012,0.22),"d8d2c0")  # tatakan
			q.call(-17+x,z,Vector3(0.09,0.86,0),Vector3(0.05,0.08,0.03),"f4f4ee")  # kuping gelas
			q.call(-17+x,z,Vector3(0,0.938,0),Vector3(0.1,0.006,0.1),"3b2416")  # kopi
		for dz: float in [-1.0,1.0]:
			for dx: float in [-0.19,0.19]: q.call(-17,z,Vector3(dx,0.75,dz*1.22),Vector3(0.05,0.62,0.09),"276274")
			q.call(-17,z,Vector3(0,1.05,dz*1.22),Vector3(0.52,0.06,0.09),"276274")
			q.call(-17,z,Vector3(0,0.18,dz),Vector3(0.38,0.04,0.04),"276274")
	for x: float in [-2.0,2.0]:  # gazebo: umpak dan siku penyangga
		for z: float in [-2.0,2.0]:
			q.call(-30,62,Vector3(x,0.27,z),Vector3(0.38,0.16,0.38),"8a857c")
			for n in 5:
				q.call(-30,62,Vector3(x-signf(x)*(0.12+n*0.11),2.2+n*0.11,z),Vector3(0.13,0.13,0.09),"5b3b25")
				q.call(-30,62,Vector3(x,2.2+n*0.11,z-signf(z)*(0.12+n*0.11)),Vector3(0.09,0.13,0.13),"5b3b25")
	for k: float in [-2.0,2.0]:
		q.call(-30,62,Vector3(k,2.7,0),Vector3(0.18,0.18,4.2),"5b3b25")
		q.call(-30,62,Vector3(0,2.7,k),Vector3(4.2,0.18,0.18),"5b3b25")
		for y: float in [0.55,0.95]: q.call(-30,62,Vector3(0,y,k),Vector3(4.0,0.08,0.07),"72503a")
		for n in 9: q.call(-30,62,Vector3(-1.6+n*0.4,0.58,k),Vector3(0.06,0.76,0.05),"83603f")
	for n in 11: q.call(-30,62,Vector3(-2.0+n*0.4,0.204,0),Vector3(0.015,0.008,4.55),"5b4028")
	q.call(-30,62,Vector3(0,3.22,0),Vector3(0.05,1.2,0.05),besi)  # gantungan lentera
	q.call(-30,62,Vector3(0,2.69,0),Vector3(0.42,0.07,0.42),besi)
	q.call(-30,62,Vector3(0,4.02,0),Vector3(0.16,0.3,0.16),"5b3b25")  # puncak atap
	for x: float in [-38.0,-24.0,-10.0,2.0]:  # tiang lampu dermaga
		for e: Array in [[0.08,0.36,0.16],[0.5,0.2,0.08],[2.52,0.36,0.07],[2.9,0.42,0.08],[2.99,0.14,0.1]]:
			q.call(x,87.6,Vector3(0,e[0],0),Vector3(e[1],e[2],e[1]),"2a2825")
		for i: float in [-0.16,0.16]:
			for j: float in [-0.16,0.16]: q.call(x,87.6,Vector3(i,2.7,j),Vector3(0.035,0.34,0.035),"2a2825")
	for p: Vector2 in [Vector2(-7.5,84),Vector2(-14,117),Vector2(-27,66)]:  # tempat sampah
		q.call(p.x,p.y,Vector3(0,0.85,0),Vector3(0.58,0.1,0.58),"27422c")
		q.call(p.x,p.y,Vector3(0,0.93,0),Vector3(0.2,0.06,0.08),besi)
		for y: float in [0.12,0.66]: q.call(p.x,p.y,Vector3(0,y,0),Vector3(0.53,0.05,0.53),besi)
		for s_: float in [-1.0,1.0]: q.call(p.x,p.y,Vector3(s_*0.255,0.45,0),Vector3(0.01,0.2,0.26),"e8e2d0")
	# papan informasi: tiang sampai menyentuh atapnya, bingkai, paku
	for z: float in [-1.0,1.0]:
		q.call(1,84,Vector3(0,1.9,z),Vector3(0.12,0.3,0.12),"72503a")
		q.call(1,84,Vector3(0,0.06,z),Vector3(0.3,0.12,0.3),"8a857c")
	for y: float in [0.72,1.88]: q.call(1,84,Vector3(0,y,0),Vector3(0.2,0.08,2.2),"5b3b25")
	for y: float in [0.82,1.78]:
		for z: float in [-0.9,0.9]: q.call(1,84,Vector3(-0.085,y,z),Vector3(0.02,0.05,0.05),besi)
	q.call(1,84,Vector3(0,2.2,0),Vector3(0.12,0.09,2.7),"5b3b25")
	# bingkai foto: bingkai dalam, siku, pelat baut, papan lantai
	for y: float in [0.55,2.2]: q.call(-37,80,Vector3(0,y,0),Vector3(0.1,0.1,2.8),"c9a15a")
	for z: float in [-1.35,1.35]: q.call(-37,80,Vector3(0,1.375,z),Vector3(0.1,1.75,0.1),"c9a15a")
	for z: float in [-1.5,1.5]:
		q.call(-37,80,Vector3(0,0.2,z),Vector3(0.4,0.18,0.4),"8a857c")
		for y: float in [0.55,2.2,2.45]:
			q.call(-37,80,Vector3(0,y,z),Vector3(0.23,0.14,0.23),besi)
		for n in 4: q.call(-37,80,Vector3(0,1.98+n*0.1,z-signf(z)*(0.45-n*0.1)),Vector3(0.09,0.12,0.12),"5b3b25")
	for n in 8: q.call(-37,80,Vector3(-1.31+n*0.375,0.115,0),Vector3(0.014,0.008,3.55),"5b4028")
	q.call(-37,80,Vector3(0.14,2.72,0),Vector3(0.05,0.32,1.8),"e8dcc0")
	papan(Vector3(-37,PAD_Y,80),0.0,Vector3(0.14,2.72,0),1.0,1.8,0.32,"DANAU RANAU")
	batch(bulat(),bulat_mat(true),d,"",0,70.0)
