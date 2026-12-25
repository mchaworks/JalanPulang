extends "res://scripts/controls.gd"

const DAY_STEP := 90.0  # detik per suasana
# [tinggi matahari, arah, warna, energi, langit atas, cakrawala, kabut, ambient]
const TIMES := [
	[-12.0,80.0,"ffd9b0",0.55,"7d9ab8","e8d8c4",0.0045,0.6],
	[-52.0,35.0,"fff2dc",0.95,"4f86c6","cfe0ea",0.0012,0.65],
	[-16.0,-40.0,"ffb466",0.9,"5a6fa8","f3a262",0.0022,0.55],
	[-8.0,-75.0,"8c8fd0",0.3,"1d2450","6a5a86",0.0025,0.5],
	[-40.0,20.0,"9db4ff",0.16,"050816","18203a",0.0022,0.35]]

var day_t := 2.0*DAY_STEP  # mulai dari golden hour
var sky_t := 1.0
var fireflies := CPUParticles3D.new()
var lamp_mat := StandardMaterial3D.new()
var headlight := SpotLight3D.new()
var rain := CPUParticles3D.new()
var rain_audio: AudioStreamGeneratorPlayback; var rain_gain := 0.0; var rain_low := 0.0

func set_weather() -> void:
	wet = weather == 2
	sky_t = 1.0  # terapkan suasana di frame berikutnya

func road_point(a: float, off: float) -> Vector3:
	var p := Vector3(cos(a)*(rr(a)+off),0,sin(a)*(rr(a)+off))
	p.y = hgt(p.x,p.z)
	return p

func part(list: Array, origin: Vector3, heading: float, offset: Vector3, size: Vector3, color: String) -> void:
	var b := Basis(Vector3.UP,heading)
	list.append([Transform3D(b*Basis.from_scale(size),origin+b*offset),Color(color)])

func batch(mesh: Mesh, m: Material, list: Array, group := "detail") -> void:
	var sectors := {}
	for e in list:
		var o: Vector3 = e[0].origin
		var k := floori((atan2(o.z,o.x)+PI)/(TAU/24))
		if not sectors.has(k): sectors[k] = []
		sectors[k].append(e)
	for k in sectors: batch_one(mesh,m,sectors[k],group)

func batch_one(mesh: Mesh, m: Material, list: Array, group: String) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	mm.mesh = mesh; mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i,list[i][0]); mm.set_instance_color(i,list[i][1])
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.cast_shadow = 0
	add_child(o); o.add_to_group(group)

func build_roadside() -> void:
	var boxes := []; var roofs := []; var lamps := []; var tops := []
	for site in sites():
		var p := road_point(site["a"],site["off"]); var h: float = site["h"]; var i: int = site["i"]
		if site["kind"] == "pole":
			part(boxes,p,h,Vector3(0,3,0),Vector3(0.18,6,0.18),"4a3b2c")
			part(boxes,p,h,Vector3(0,5.7,0),Vector3(1.3,0.1,0.12),"4a3b2c")
			tops.append([p+Vector3.UP*5.75,Basis(Vector3.UP,h).x*0.55])
		elif site["kind"] == "house":
			var warung := i%3 == 0
			var wall: String = "b9794a" if warung else ["d8cdb4","a9bdb0","c9a39a"][i%3]
			part(boxes,p,h,Vector3(0,1.3,0),Vector3(3.5,2.8,5),wall)
			part(roofs,p,h,Vector3(0,3.45,0),Vector3(4.6,1.5,5.8),"5c5f63" if warung else "8a3f2c")
			for face in [-1.78,1.78]:
				for z in [-1.2,1.2]:
					part(lamps,p,h,Vector3(face,1.4,z),Vector3(0.05,0.8,0.9),"ffd27a")
			var front := -1.0 if site.get("side",site["off"]) > 0 else 1.0
			part(boxes,p,h,Vector3(front*1.77,0.85,0),Vector3(0.08,1.75,0.85),"5b3b25")  # pintu
			for face in [-1.79,1.79]:
				for z in [-1.2,1.2]:
					part(boxes,p,h,Vector3(face,1.88,z),Vector3(0.12,0.1,1.1),"efe6d0")
					part(boxes,p,h,Vector3(face,0.93,z),Vector3(0.14,0.1,1.1),"efe6d0")
			part(boxes,p,h,Vector3(front*2.45,2.35,0),Vector3(1.5,0.1,5.2),"c9a15a" if warung else "7b6a58")  # teras
			for z in [-2.4,2.4]: part(boxes,p,h,Vector3(front*3.05,1.15,z),Vector3(0.1,2.3,0.1),"6b4a2f")
			part(lamps,p,h,Vector3(front*2.9,2.05,0),Vector3(0.22,0.3,0.22),"ffb050")
			if warung:
				sign_at(p+Vector3.UP*3.0+Basis(Vector3.UP,h).x*front*3.2,["Warung Bu Sri\nkopi panas","Tambal Ban\n24 jam","Warung Pulang\nmampir dulu"][(i/3)%3])
			elif i%2 == 0:  # jemuran di samping rumah
				part(boxes,p,h,Vector3(0,1.6,3.6),Vector3(3.0,0.03,0.03),"333333")
				for k in 4: part(boxes,p,h,Vector3(-1.1+k*0.72,1.25,3.6),Vector3(0.5,0.65,0.04),["c94f4f","e8e2d0","4f6fa8","d9a53f"][k])
			if warung:
				part(boxes,p,h,Vector3(2.3 if site["off"] < 0 else -2.3,0.45,0),Vector3(0.5,0.1,2.6),"6b4a2f")
		elif site["kind"] == "spbu":
			part(boxes,p,h,Vector3(0,0.05,0),Vector3(9,0.3,12),"8d8d88")
			for x in [-3.0,3.0]:
				for z in [-4.0,4.0]:
					part(boxes,p,h,Vector3(x,2.2,z),Vector3(0.3,4.4,0.3),"d8d8d4")
			part(boxes,p,h,Vector3(0,4.6,0),Vector3(8,0.45,10),"b23a2e")
			part(lamps,p,h,Vector3(0,4.33,0),Vector3(5,0.08,7),"fff0c0")
			for z in [-2.0,2.0]:
				part(boxes,p,h,Vector3(0,0.9,z),Vector3(0.6,1.5,0.9),"c84632")
	build_story(boxes,lamps)
	build_villages(boxes,lamps)
	build_lakeside(boxes)
	build_coast(boxes)
	build_clouds()
	build_bridge(boxes)
	build_wires(tops)
	var plain := StandardMaterial3D.new(); plain.vertex_color_use_as_albedo = true; plain.roughness = 0.95
	lamp_mat.vertex_color_use_as_albedo = true; lamp_mat.emission_enabled = true; lamp_mat.emission = Color("ffb347")
	var box := BoxMesh.new(); var prism := PrismMesh.new()
	batch(box,plain,boxes); batch(prism,plain,roofs); batch(box,lamp_mat,lamps)

func sign_at(at: Vector3, text: String) -> void:
	var l := Label3D.new(); l.text = text; l.position = at; l.pixel_size = 0.008; l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; l.modulate = Color("fff0c8"); l.visibility_range_end = 70
	add_child(l)

func build_story(boxes: Array, lamps: Array) -> void:
	# patok kilometer menuju rumah
	for i in 12:
		var a := i*TAU/12+0.12
		if absf(wrapf(a-RIVER_A,-PI,PI))*rr(a) < 50: continue
		var p := road_point(a,6.0)
		part(boxes,p,-a,Vector3(0,0.35,0),Vector3(0.35,0.7,0.2),"eee8d8")
		part(boxes,p,-a,Vector3(0,0.78,0),Vector3(0.37,0.18,0.22),"d9a53f")
		sign_at(p+Vector3.UP*1.25,"KM %d" % (12-i))
	var story := [[0.35,"Pelan-pelan.\nAda yang menunggu di rumah."],[1.45,"Dulu di sini\nBapak mengajariku naik motor"],[2.75,"Danau ← istirahat sebentar"],[4.4,"Sudah jauh.\nSudah hampir sampai."]]
	for s in story:
		var p := road_point(s[0],-6.8)
		part(boxes,p,-s[0],Vector3(0,0.8,0),Vector3(0.12,1.6,0.12),"6b4a2f")
		sign_at(p+Vector3.UP*2.0,s[1])
	# umbul-umbul desa dan lentera di tepi jalan
	for i in 48:
		var a := 0.07+i*TAU/48
		if absf(wrapf(a-RIVER_A,-PI,PI))*rr(a) < 50 or i%8 > 2: continue
		var p := road_point(a,-6.2)
		part(boxes,p,-a,Vector3(0,1.6,0),Vector3(0.07,3.2,0.07),"8a7a55")
		part(boxes,p,-a,Vector3(0.28,2.6,0),Vector3(0.5,1.1,0.03),["c8382e","e8e2d0","e0a82e"][i%3])
		part(lamps,p,-a,Vector3(0,3.25,0),Vector3(0.18,0.22,0.18),"ffc066")
	# batu dan semak supaya tepi jalan tidak kosong
	var rocks := []; var bushes := []
	for i in 900:
		var a := hash2(i,11)*TAU
		var off := (7.0+hash2(i,12)*9.0)*(1.0 if hash2(i,13) > 0.5 else -1.0)
		var p := road_point(a,off)
		if reserved(p.x,p.z,1.5) or lake_d(Vector2(p.x,p.z)) < 62: continue
		var k := 0.3+hash2(i,14)*0.7
		if i%3 == 0: part(rocks,p,a,Vector3(0,0.1,0),Vector3(k,k*0.6,k*0.8),"7d776c")
		else: part(bushes,p,a,Vector3(0,k*0.35,0),Vector3(k*1.3,k,k*1.3),["55702f","6c8236","8a8a3a"][i%3])
	var plain := StandardMaterial3D.new(); plain.vertex_color_use_as_albedo = true; plain.vertex_color_is_srgb = true; plain.roughness = 1.0
	var low := SphereMesh.new(); low.radius = 0.7; low.height = 1.4; low.radial_segments = 6; low.rings = 2
	batch(low,plain,rocks,"clutter"); batch(low,plain,bushes,"clutter")

func build_lakeside(boxes: Array) -> void:
	# pagar pengaman di sisi danau
	for i in 300:
		var t := i*TAU/300.0
		var p := lake_point(t,LAKE_ROAD-3.2); var q := lake_point(t+TAU/300.0,LAKE_ROAD-3.2)
		if Geometry2D.get_closest_point_to_segment(p,LINK_A,LINK_B).distance_to(p) < 9.0: continue
		var h := atan2(q.x-p.x,q.y-p.y)
		var base := Vector3(p.x,1.2,p.y)
		part(boxes,base,h,Vector3(0,0.4,0),Vector3(0.14,0.8,0.14),"8f9498")
		var mid := (p+q)*0.5
		part(boxes,Vector3(mid.x,1.2,mid.y),h,Vector3(0,0.68,0),Vector3(0.07,0.24,p.distance_to(q)),"c4c9cc")
	# cermin tikungan
	for t in [0.5,2.0,3.6,5.2]:
		var p := lake_point(t,LAKE_ROAD-3.6)
		var at := Vector3(p.x,1.2,p.y)
		part(boxes,at,-t,Vector3(0,1.6,0),Vector3(0.09,3.2,0.09),"777c80")
		var disc := inst(cylinder(0.55,0.55,0.08,16),mat(Color("dfe8ee")))
		disc.position = at+Vector3.UP*3.3; disc.rotation = Vector3(PI/2,-t,0); disc.visibility_range_end = 200.0
	# beringin besar dengan akar gantung, menaungi jalan
	var trunk := mat(Color("4a3a2c")); var leaf := mat(Color("2f5c34")); var leaf2 := mat(Color("46763a"))
	var n := 0
	for t in [0.25,1.2,2.6,4.2,5.6]:
		var p := lake_point(t,LAKE_ROAD+4.0)
		if Geometry2D.get_closest_point_to_segment(p,LINK_A,LINK_B).distance_to(p) < 10.0: continue
		var inward := (LAKE-p).normalized()
		var at := Vector3(p.x,1.0,p.y); var over := Vector3(inward.x,0,inward.y)
		var stem := inst(cylinder(0.7,1.3,8.0,9),trunk)
		stem.position = at+Vector3.UP*4.0; stem.visibility_range_end = 450.0
		for k in 11:
			n += 1
			var c := at+over*(hash2(n,1)*9.0)+Vector3((hash2(n,2)-0.5)*9.0,7.5+hash2(n,3)*4.0,(hash2(n,4)-0.5)*9.0)
			var crown := inst(ball(2.4+hash2(n,5),3.4),leaf if k%2 == 0 else leaf2)
			crown.position = c; crown.visibility_range_end = 450.0
			if k%2 == 0: part(boxes,c,0.0,Vector3(0,-3.0,0),Vector3(0.06,3.6,0.06),"6b5a40")
	sign_at(Vector3(LINK_A.x+12.0,4.5,LINK_A.y+6.0),"Danau Ranau")

func build_coast(boxes: Array) -> void:
	var rock := mat(Color("8d8778")); var green := mat(Color("3f6b32"))
	var palm := tree_palm()
	for i in 150:
		var a := SEA_A-0.34+i*0.68/150.0
		var h := -a
		# tembok batu dan patok belang di sisi laut
		var wall := road_point(a,r2(a)+7.2-rr(a))
		part(boxes,wall,h,Vector3(0,0.35,0),Vector3(0.6,0.7,r2(a)*0.68/150.0+0.3),"9a9384")
		if i%3 == 0:
			var post := road_point(a,r2(a)+6.3-rr(a))
			part(boxes,post,h,Vector3(0,0.45,0),Vector3(0.28,0.9,0.28),"f2c029")
			part(boxes,post,h,Vector3(0,0.55,0),Vector3(0.3,0.18,0.3),"c8382e")
			part(boxes,post,h,Vector3(0,0.96,0),Vector3(0.3,0.14,0.3),"f4f4ee")
		# tebing batu di sisi darat
		if i%2 == 0 and absf(wrapf(a-SEA_A,-PI,PI))*r2(a) > 16.0:
			var high := 7.0+hash2(i,21)*9.0
			var cliff := road_point(a,r2(a)-11.5-rr(a))
			var block := inst(ball(3.6,high*2.0),rock)
			block.position = cliff; block.visibility_range_end = 500.0
			var bush := inst(ball(2.6,3.4),green)
			bush.position = cliff+Vector3.UP*high; bush.visibility_range_end = 400.0
		if i%7 == 0:
			var shore := road_point(a,r2(a)+52.0+hash2(i,22)*16.0-rr(a))
			var tree := inst(palm,null)
			tree.position = shore; tree.rotation.y = hash2(i,23)*TAU; tree.visibility_range_end = 600.0
	sign_at(road_point(SEA_A-0.33,r2(SEA_A-0.33)-7.0-rr(SEA_A-0.33))+Vector3.UP*3.0,"Pantai Senja")
	build_sea()

func build_sea() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var rings := [50.0,75.0,95.0,120.0,180.0,320.0,700.0,1700.0]  # meter dari jalan
	for i in 60:
		for j in rings.size()-1:
			for corner in [[0,0],[1,0],[0,1],[1,0],[1,1],[0,1]]:
				var a: float = SEA_A-0.52+(i+corner[0])*1.04/60.0
				var out: float = rings[j+corner[1]]
				st.set_uv(Vector2(out,a*920.0))
				st.add_vertex(Vector3(cos(a)*(r2(a)+out),SEA_Y,sin(a)*(r2(a)+out)))
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode cull_disabled; void fragment(){ float d = UV.x; vec3 c = mix(vec3(0.12,0.62,0.6),vec3(0.015,0.17,0.36),smoothstep(75.0,300.0,d)); float wave = sin(d*0.16+TIME*1.6+sin(UV.y*0.05)*2.0+sin(UV.y*0.13)); float foam = smoothstep(0.93,1.0,wave)*(1.0-smoothstep(100.0,210.0,d)); ALBEDO = mix(c,vec3(0.95),foam); ROUGHNESS = 0.2; METALLIC = 0.15; }"
	var m := ShaderMaterial.new(); m.shader = sh
	inst(st.commit(),m)

func build_clouds() -> void:
	var noise_src := FastNoiseLite.new(); noise_src.frequency = 0.012; noise_src.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.45,0.75]); ramp.colors = PackedColorArray([Color(1,1,1,0),Color(1,1,1,0.75)])
	var tex := NoiseTexture2D.new()
	tex.width = 512; tex.height = 256; tex.seamless = true; tex.noise = noise_src; tex.color_ramp = ramp
	sky.sky_cover = tex

func build_villages(boxes: Array, lamps: Array) -> void:
	var people := []
	build_extras(boxes,lamps,people)
	var n := 0
	for v in VILLAGES:
		var mid: float = v[0]
		var half: int = v[1]
		var town := half == 4
		fountain(road_point(mid,r2(mid)+14.0-rr(mid)))
		sign_at(road_point(mid-0.05,r2(mid)-7.0-rr(mid))+Vector3.UP*3.0,"Kota" if town else "Desa")
		for k in 30 if town else 14:
			n += 1
			var a := mid+(hash2(n,1)-0.5)*half*18.0/r2(mid)
			var p := road_point(a,r2(a)+(7.0 if n%2 == 0 else -7.0)-rr(a))
			var shirt: String = ["c94f4f","4f6fa8","d9a53f","5a8a5a","e8e2d0"][n%5]
			for x in [-0.11,0.11]:
				part(people,p,a,Vector3(x,0.4,0),Vector3(0.16,0.8,0.18),"33333a")
				part(people,p,a,Vector3(x*2.8,1.08,0),Vector3(0.11,0.6,0.14),shirt)
			part(people,p,a,Vector3(0,1.8,-0.02),Vector3(0.31,0.1,0.31),"241a14")
			part(people,p,a,Vector3(0,1.1,0),Vector3(0.45,0.65,0.28),shirt)
			part(people,p,a,Vector3(0,1.62,0),Vector3(0.28,0.3,0.28),"c99a76")
		if town:  # deretan ruko bertingkat di belakang rumah
			for k in range(-4,5):
				var a := mid+k*10.0/r2(mid)
				var off := r2(a)+33.0-rr(a)
				if on_spoke(a,rr(a)+off,9.0): continue
				var p := road_point(a,off)
				var high := 6.0+hash2(k,half+n)*5.0
				part(boxes,p,-a,Vector3(0,high*0.5,0),Vector3(6,high,7),["d8cdb4","b9794a","8fa9b5","c9a39a"][posmod(k,4)])
				part(boxes,p,-a,Vector3(0,high+0.2,0),Vector3(6.6,0.4,7.6),"6b3a2c")
				for y in range(2,int(high),3): part(boxes,p,-a,Vector3(-3.05,y,0),Vector3(0.1,1.2,5),"2c3e50")
		# air mancur di tengah jalan antar desa
		var between := mid+0.3
		fountain(road_point(between,r2(between)+13.0-rr(between)))
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	batch(BoxMesh.new(),m,people,"clutter")

func build_extras(boxes: Array, lamps: Array, small: Array) -> void:
	# lampu jalan di lingkar luar
	for i in 96:
		var a := i*TAU/96.0
		var p := road_point(a,r2(a)+6.4-rr(a))
		part(boxes,p,-a,Vector3(0,2.1,0),Vector3(0.14,4.2,0.14),"3d3a36")
		part(boxes,p,-a,Vector3(-0.5,4.15,0),Vector3(1.1,0.1,0.1),"3d3a36")
		part(lamps,p,-a,Vector3(-1.0,4.0,0),Vector3(0.35,0.2,0.3),"ffd27a")
	for v in VILLAGES:
		var mid: float = v[0]
		var half: int = v[1]
		# pagar bambu di tepi jalan
		for k in range(-half*5,half*5+1):
			var a := mid+k*1.8/r2(mid)
			for side in [-8.0,8.0]:
				if absi(k) < 4 or on_spoke(a,r2(a)+side,7.0): continue
				var p := road_point(a,r2(a)+side-rr(a))
				part(small,p,-a,Vector3(0,0.45,0),Vector3(0.1,0.9,0.1),"b49a62")
				part(small,p,-a,Vector3(0,0.65,0),Vector3(0.06,0.08,1.8),"c8ad72")
		# sawah di belakang desa
		for i in range(-3,4):
			for j in 3:
				var a := mid+i*9.0/r2(mid)
				var off := r2(a)-36.0-j*9.0
				if on_spoke(a,off,10.0): continue
				var p := road_point(a,off-rr(a))
				part(small,p,-a,Vector3(0,0.0,0),Vector3(8.4,0.3,8.4),"6b5a3a")
				for x in range(-3,4):
					for z in range(-3,4):
						part(small,p,-a,Vector3(x*1.1,0.4,z*1.1),Vector3(0.22,0.5,0.22),"b7c24a" if j == 1 else "6f9a3c")
	# perahu di danau
	for i in 7:
		var at := Vector3(LAKE.x+(hash2(i,3)-0.5)*100.0,-1.9,LAKE.y+(hash2(i,4)-0.5)*230.0)
		var h := hash2(i,5)*TAU
		part(boxes,at,h,Vector3(0,0.15,0),Vector3(1.3,0.45,4.2),"7a4a2c")
		part(boxes,at,h,Vector3(0,0.45,0),Vector3(1.45,0.12,4.4),["c8382e","e0a82e","4f6fa8"][i%3])

func fountain(at: Vector3) -> void:
	var stone := mat(Color("b8b0a0"))
	for d in [[4.0,0.7,0.35],[0.5,2.4,1.2],[1.4,0.3,2.3]]:  # radius, tinggi, posisi y
		var o := inst(cylinder(d[0],d[0],d[1],12),stone)
		o.position = at+Vector3.UP*d[2]; o.visibility_range_end = 250.0
	var pool := inst(cylinder(3.6,3.6,0.1,12),mat(Color("4fa8c8")))
	pool.position = at+Vector3.UP*0.72; pool.visibility_range_end = 250.0
	var jet := CPUParticles3D.new()
	var drop := BoxMesh.new(); drop.size = Vector3.ONE*0.12; drop.material = mat(Color("d8f2ff"))
	jet.mesh = drop; jet.amount = 60; jet.lifetime = 1.1
	jet.direction = Vector3.UP; jet.spread = 18.0
	jet.initial_velocity_min = 4.0; jet.initial_velocity_max = 5.5
	jet.position = at+Vector3.UP*2.5; jet.visibility_range_end = 150.0
	add_child(jet)

func build_bridge(boxes: Array) -> void:
	var step := 3.0/rr(RIVER_A)
	for k in range(-8,8):
		var a := RIVER_A+k*step
		for side in [-5.6,5.6]:
			var p := Vector3(cos(a)*(rr(a)+side),ry(a),sin(a)*(rr(a)+side))
			var q := Vector3(cos(a+step)*(rr(a+step)+side),ry(a+step),sin(a+step)*(rr(a+step)+side))
			var h := atan2(q.x-p.x,q.z-p.z); var mid := (p+q)*0.5; var span := p.distance_to(q)+0.1
			part(boxes,mid,h,Vector3(0,1.0,0),Vector3(0.18,0.16,span),"d8d2c0")
			part(boxes,p,h,Vector3(0,0.55,0),Vector3(0.22,1.1,0.22),"d8d2c0")
			part(boxes,mid,h,Vector3(0,-0.35,0),Vector3(0.7,0.7,span),"77736b")
			if k%4 == 0: part(boxes,p,h,Vector3(0,-3.0,0),Vector3(1.0,5.4,1.0),"77736b")
	var water := PlaneMesh.new(); water.size = Vector2(30,130)
	var wm: ShaderMaterial = water_mat.duplicate(); wm.set_shader_parameter("disc",0.0)
	var w := inst(water,wm); w.add_to_group("river")
	w.position = Vector3(cos(RIVER_A)*rr(RIVER_A),ry(RIVER_A)-3.6,sin(RIVER_A)*rr(RIVER_A))
	w.rotation.y = atan2(cos(RIVER_A),sin(RIVER_A))

func build_wires(tops: Array) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_LINES)
	for i in tops.size():
		var a: Array = tops[i]; var b: Array = tops[(i+1)%tops.size()]
		for side in [-1.0,1.0]:
			var from: Vector3 = a[0]+a[1]*side; var to: Vector3 = b[0]+b[1]*side
			for k in 4:
				for t in [k/4.0,(k+1)/4.0]:
					st.add_vertex(from.lerp(to,t)+Vector3.DOWN*sin(t*PI)*0.5)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("26221d")
	inst(st.commit(),m)

func rain_sound_start() -> void:
	var gen := AudioStreamGenerator.new(); gen.mix_rate = 22050; gen.buffer_length = 0.15
	var p := AudioStreamPlayer.new(); p.stream = gen; p.volume_db = -14; add_child(p); p.play()
	rain_audio = p.get_stream_playback()

func silence(out: AudioStreamGeneratorPlayback) -> void:  # hemat CPU saat tidak ada suara
	var quiet := PackedVector2Array(); quiet.resize(out.get_frames_available()); out.push_buffer(quiet)

func rain_sound() -> void:
	var target := 1.0 if weather == 2 else 0.0
	if target == 0.0 and rain_gain <= 0.0:
		silence(rain_audio); return
	for i in rain_audio.get_frames_available():
		rain_gain = move_toward(rain_gain,target,0.00005)
		rain_low += (randf_range(-1.0,1.0)-rain_low)*0.35
		var drop_tick := randf_range(-0.6,0.6) if randf() < 0.002 else 0.0
		var v := (rain_low*0.6+drop_tick)*rain_gain
		rain_audio.push_frame(Vector2(v,v))

func scenery_start() -> void:
	build_roadside()
	rain_sound_start()
	headlight.spot_range = 35; headlight.spot_angle = 32; headlight.light_color = Color("fff1cf")
	headlight.position = Vector3(0,1.0,0.8); headlight.rotation = Vector3(-0.08,PI,0); bike.add_child(headlight)
	var drop := BoxMesh.new(); drop.size = Vector3(0.012,0.5,0.012)
	var dm := StandardMaterial3D.new(); dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; dm.albedo_color = Color(0.75,0.82,0.9,0.45)
	drop.material = dm
	rain.mesh = drop; rain.amount = 450; rain.lifetime = 0.7; rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; rain.emission_box_extents = Vector3(14,1,14)
	rain.direction = Vector3.DOWN; rain.spread = 2; rain.initial_velocity_min = 16; rain.initial_velocity_max = 20
	rain.emitting = false; add_child(rain)
	fireflies.amount = 24; fireflies.lifetime = 4.0; fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fireflies.emission_box_extents = Vector3(9,1.2,9); fireflies.gravity = Vector3.ZERO; fireflies.spread = 180
	fireflies.initial_velocity_min = 0.2; fireflies.initial_velocity_max = 0.6
	var fm := BoxMesh.new(); fm.size = Vector3.ONE*0.05
	var glow_m := StandardMaterial3D.new(); glow_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glow_m.albedo_color = Color("e8ff7a")
	fm.material = glow_m; fireflies.mesh = fm; fireflies.emitting = false; add_child(fireflies)
	var d := (Vector2(602,0)-LAKE).normalized(); var c := LAKE+d*150
	fireflies.position = Vector3(c.x,hgt(c.x,c.y)+1.3,c.y)
	scenery(0)

func scenery(dt: float) -> void:
	day_t = fmod(day_t+dt,DAY_STEP*TIMES.size())
	# langit dan lampu cukup 5x per detik; mengubah langit tiap frame itu mahal
	sky_t += dt
	if sky_t < 0.2: return
	sky_t = 0.0
	var i := int(day_t/DAY_STEP)
	var a: Array = TIMES[i]; var b: Array = TIMES[(i+1)%TIMES.size()]
	# tahan dulu suasananya, lalu berubah pelan di 40% terakhir
	var w := smoothstep(0.6,1.0,fmod(day_t,DAY_STEP)/DAY_STEP)
	var grey := 0.0 if weather == 0 else 0.35 if weather == 1 else 0.6
	sun.rotation_degrees = Vector3(lerpf(a[0],b[0],w),lerpf(a[1],b[1],w),0)
	sun.light_color = Color(a[2]).lerp(Color(b[2]),w)
	sun.light_energy = lerpf(a[3],b[3],w)*(1.0-grey*0.6)
	var top := Color(a[4]).lerp(Color(b[4]),w); var horizon := Color(a[5]).lerp(Color(b[5]),w)
	var cloud := horizon.v*0.75
	var mist := Color(cloud,cloud,cloud*1.06)
	top = top.lerp(mist,grey); horizon = horizon.lerp(mist,grey)
	sky.sky_top_color = top; sky.sky_horizon_color = horizon
	sky.ground_horizon_color = horizon; env.fog_light_color = horizon
	env.fog_density = lerpf(a[6],b[6],w)+(0.0 if weather == 0 else 0.004)+fog_extra
	env.ambient_light_energy = lerpf(a[7],b[7],w)
	var night := clampf((0.55-lerpf(a[3],b[3],w))/0.3,0.0,1.0)
	lamp_mat.emission_energy_multiplier = night*2.0
	headlight.light_energy = night*4.0; headlight.visible = night > 0.05
	rain.emitting = weather == 2
	road_mat.roughness = 0.22 if wet else 0.95
	road_mat.metallic = 0.3 if wet else 0.0
	road_mat.albedo_color = Color(0.65,0.65,0.7) if wet else Color.WHITE
	water_mat.set_shader_parameter("sky_color",horizon)
	for r in get_tree().get_nodes_in_group("river"): r.material_override.set_shader_parameter("sky_color",horizon)
	fireflies.emitting = night > 0.4 and weather != 2
	rain_sound()
	rain.position = cam.position+Vector3.UP*7
