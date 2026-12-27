extends "res://scripts/extras.gd"
# Phase H: warga dan tanda kehidupan. Orang diam = MultiMesh (napas di shader, tanpa beban CPU),
# hanya pejalan kaki yang digerakkan, itu pun cuma yang dekat kamera. Penempatan sama di semua HP.

const SKIN := ["c99a76","b5835e","a06f4e","d8ae8a"]
const SHIRT := ["c94f4f","4f6fa8","d9a53f","5a8a5a","e8e2d0","7a5a8a","327b91","b9623a"]
const PANTS := Color("33353f")

var folk := {}   # "pose/kelompok/petak" -> daftar [transform, warna baju]
var walkers := []  # [node, kaki_kiri, kaki_kanan, dari, ke, fase]
var day_folk: Array = []
var folk_n := 0
var bikes := []; var things := []

func scenery_start() -> void:
	await super()
	folk_village()
	folk_lake()
	folk_places()
	await get_tree().process_frame
	folk_commit()

# ---- bentuk orang ----
# alpha 0 = bagian berwarna baju/cat (dari instance); disimpan di UV.x
func mark(st: SurfaceTool, c: Color) -> void:
	st.set_color(Color(c,1.0)); st.set_uv(Vector2(c.a,0))

func blob(st: SurfaceTool, mesh: PrimitiveMesh, at: Vector3, c: Color, rot := Basis()) -> void:
	var a := mesh.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in a[Mesh.ARRAY_INDEX]:
		mark(st,c); st.set_normal(rot*nm[i]); st.add_vertex(rot*v[i]+at)

func tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float, c: Color) -> void:
	var m := CapsuleMesh.new(); m.radius = r; m.height = a.distance_to(b)+r*1.6; m.radial_segments = 6; m.rings = 1
	var d := (b-a).normalized()
	var rot := Basis(Quaternion(Vector3.UP,d)) if d.y > -0.999 else Basis(Vector3.RIGHT,PI)
	blob(st,m,(a+b)*0.5,c,rot)

func orb(st: SurfaceTool, at: Vector3, size: Vector3, c: Color) -> void:
	var m := SphereMesh.new(); m.radius = 0.5; m.height = 1.0; m.radial_segments = 8; m.rings = 4
	var a := m.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in a[Mesh.ARRAY_INDEX]:
		mark(st,c); st.set_normal((nm[i]/size).normalized()); st.add_vertex(v[i]*size+at)

# pose: 0 berdiri, 1 duduk, 2 ngobrol (tangan terangkat), 3 memotret/pegang gelas, 4 badan pejalan
func person(pose: int, skin: Color) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shirt := Color(1,1,1,0)
	var hip := 0.6 if pose == 1 else 0.86
	for s in [-1.0,1.0]:
		if pose == 1:
			tube(st,Vector3(s*0.1,hip,0),Vector3(s*0.12,hip-0.02,0.38),0.08,PANTS)
			tube(st,Vector3(s*0.12,hip-0.02,0.38),Vector3(s*0.12,0.1,0.42),0.065,PANTS)
			orb(st,Vector3(s*0.12,0.06,0.48),Vector3(0.14,0.1,0.26),Color("2a211c"))
		elif pose != 4:
			tube(st,Vector3(s*0.1,hip,0),Vector3(s*0.13,0.1,0.01),0.08,PANTS)
			orb(st,Vector3(s*0.13,0.06,0.05),Vector3(0.14,0.11,0.27),Color("2a211c"))
		var sh := Vector3(s*0.22,hip+0.48,0)
		var elbow := Vector3(s*0.27,hip+0.21,0.01); var hand := Vector3(s*0.28,hip-0.06,0.05)
		if pose == 1: elbow = Vector3(s*0.26,hip+0.2,0.1); hand = Vector3(s*0.13,hip+0.09,0.3)
		elif pose == 2 and s > 0: elbow = Vector3(0.31,hip+0.24,0.13); hand = Vector3(0.22,hip+0.43,0.33)
		elif pose == 3: elbow = Vector3(s*0.25,hip+0.3,0.2); hand = Vector3(s*0.07,hip+0.55,0.34)
		tube(st,sh,elbow,0.058,shirt); tube(st,elbow,hand,0.045,skin)
	orb(st,Vector3(0,hip+0.02,0),Vector3(0.34,0.22,0.24),PANTS)
	orb(st,Vector3(0,hip+0.3,0),Vector3(0.44,0.62,0.28),shirt)
	tube(st,Vector3(0,hip+0.56,0),Vector3(0,hip+0.66,0),0.055,skin)
	orb(st,Vector3(0,hip+0.79,0.01),Vector3(0.27,0.3,0.26),skin)
	orb(st,Vector3(0,hip+0.87,-0.025),Vector3(0.3,0.2,0.3),Color("241a14"))  # rambut
	for x in [-0.055,0.055]: orb(st,Vector3(x,hip+0.79,0.135),Vector3(0.035,0.04,0.02),Color("241a14"))
	return st.commit()

var _folk_mat: ShaderMaterial
func folk_mat() -> ShaderMaterial:
	if _folk_mat: return _folk_mat
	var sh := Shader.new()
	sh.code = """shader_type spatial;
varying vec3 tint;
void vertex(){
	vec3 c = mix(INSTANCE_CUSTOM.rgb, COLOR.rgb, UV.x); tint = c;
	float seed = MODEL_MATRIX[3].x*3.1+MODEL_MATRIX[3].z*1.7+float(INSTANCE_ID)*2.3;
	float up = smoothstep(0.6,1.5,VERTEX.y);
	VERTEX.x += sin(TIME*0.9+seed)*0.022*up;
	VERTEX.z += sin(TIME*1.7+seed*2.0)*0.008*up;
}
void fragment(){ vec3 c = tint; if (!OUTPUT_IS_SRGB) c = pow(c,vec3(2.2)); ALBEDO = c; EMISSION = c*0.05; ROUGHNESS = 0.95; }"""
	_folk_mat = ShaderMaterial.new(); _folk_mat.shader = sh
	return _folk_mat

# day = hanya ada saat terang dan tidak hujan
func add_folk(at: Vector3, yaw_: float, pose: int, day := false, size := 1.0) -> void:
	folk_n += 1
	var skin := int(hash2(folk_n,301)*4.0)%4
	var key := [pose,skin,day,floori(at.x/120),floori(at.z/120)]
	if not folk.has(key): folk[key] = []
	var k := size*(0.93+hash2(folk_n,302)*0.12)
	if not day: add_box(Vector2(at.x,at.z),0.0,Vector2(0.2,0.2),1.7*k)  # warga yang selalu ada
	folk[key].append([Transform3D(Basis(Vector3.UP,yaw_).scaled(Vector3.ONE*k),at),Color(SHIRT[int(hash2(folk_n,303)*SHIRT.size())%SHIRT.size()])])

func group_talk(at: Vector3, count: int, day := true) -> void:
	for k in count:
		var a := k*TAU/count+hash2(at.x,k)*0.7
		var p := at+Vector3(sin(a),0,cos(a))*0.6
		p.y = ground(p.x,p.z)
		add_folk(p,a+PI,2 if k == 0 else 3 if k == 2 else 0,day)

# motor bebek parkir: roda, tangki, jok, setang (hadap +z)
func parked(at: Vector3, yaw_: float, i: int) -> void:
	bikes.append([Transform3D(Basis(Vector3.UP,yaw_),at),Color(["c8382e","2f5c8a","3a3a3e","d9a53f","3f7a5a"][i%5])])
	round_blocks.append([Vector2(at.x,at.z),0.55])

func bike_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := Color(1,1,1,0); var dark := Color("1b1b1d"); var steel := Color("a8adb2")
	var wheel := TorusMesh.new(); wheel.inner_radius = 0.19; wheel.outer_radius = 0.29; wheel.rings = 12; wheel.ring_segments = 6
	for z in [-0.6,0.6]:
		blob(st,wheel,Vector3(0,0.29,z),dark,Basis(Vector3.FORWARD,PI/2))
		orb(st,Vector3(0,0.29,z),Vector3(0.09,0.13,0.13),steel)
	orb(st,Vector3(0,0.66,0.18),Vector3(0.3,0.26,0.5),paint)
	orb(st,Vector3(0,0.55,-0.45),Vector3(0.26,0.2,0.55),paint)
	tube(st,Vector3(0,0.74,0.02),Vector3(0,0.72,-0.5),0.08,dark)  # jok
	tube(st,Vector3(0,0.3,0.6),Vector3(0,0.93,0.4),0.04,steel)
	tube(st,Vector3(-0.3,0.95,0.38),Vector3(0.3,0.95,0.38),0.025,dark)
	orb(st,Vector3(0,0.86,0.48),Vector3(0.2,0.17,0.14),Color("e8e2c0"))
	orb(st,Vector3(0,0.4,0.02),Vector3(0.24,0.28,0.36),Color("55585c"))  # mesin
	tube(st,Vector3(0.13,0.28,0.0),Vector3(0.14,0.34,-0.75),0.04,steel)  # knalpot
	return st.commit()

# ---- penempatan ----
func folk_village() -> void:
	for site in sites():
		if site["kind"] != "house" or not site.has("side"): continue
		var p := road_point(site["a"],site["off"]); var h: float = site["h"]; var i: int = site["i"]
		var side: float = site["side"]
		var front := -1.0 if side > 0 else 1.0
		var b := Basis(Vector3.UP,h)
		var face := h+front*PI/2.0
		if i%3 == 0:  # warung: pembeli duduk di bangku, penjual di belakang
			var style := int(hash2(i,41)*3.0)%3
			if style == 0:
				var bx: float = 2.3 if site["off"] < 0 else -2.3
				for z in [-0.7,0.6]: add_folk(p+b*Vector3(bx,0.0,z),h+signf(bx)*PI/2.0,1)
			else:
				var oz: float = 0.0 if style == 1 else 1.3
				add_folk(p+b*Vector3(front*2.35,0.0,oz-0.6),face+PI,1)
				if i%2 == 0: add_folk(p+b*Vector3(front*2.35,0.0,oz+0.6),face+PI-0.3,1)
				add_folk(p+b*Vector3(front*0.8,0.18,oz),face,0)
				for z in [-0.6,0.6]: things.append([p+b*Vector3(front*1.6,1.18,oz+z*0.5),"f4f4ee",Vector3(0.1,0.13,0.1),h])
			parked(p+b*Vector3(front*3.6,0.0,-2.4),h+0.25,i)
		else:
			if i%4 == 1:  # duduk santai di depan rumah
				var at := p+b*Vector3(front*3.0,0.0,1.6)
				things.append([at+Vector3.UP*0.43,"6b4a2f",Vector3(0.6,0.09,0.45),face])
				things.append([at+Vector3.UP*0.2,"4a3320",Vector3(0.45,0.4,0.1),face])
				add_folk(at,face,1,true)
			elif i%5 == 2:  # berdiri di halaman, kadang anak kecil
				add_folk(p+b*Vector3(front*3.3,0.0,-0.9),face+0.6,0,true)
				if i%2 == 0: add_folk(p+b*Vector3(front*3.5,0.0,0.1),face-1.8,2,true,0.68)
			if i%3 == 1: parked(p+b*Vector3(front*3.7,0.0,-1.7),h+PI*(i%2),i)
	for v in VILLAGES:  # obrolan di bahu jalan dan pejalan kaki
		var mid: float = v[0]; var half: int = v[1]
		for k in (4 if half == 4 else 2):
			var a: float = mid+(k-1.2)*half*6.0/r2(mid)+0.006
			if on_spoke(a,r2(a),12.0): continue
			group_talk(road_point(a,r2(a)+(7.6 if k%2 == 0 else -7.6)-rr(a)),2+k%2)
		for k in (3 if half == 4 else 2):
			var side := 7.5 if k%2 == 0 else -7.5
			var a0: float = mid-half*7.0/r2(mid)+k*0.008
			var a1: float = mid+half*7.0/r2(mid)-k*0.006
			walker(road_point(a0,r2(a0)+side-rr(a0)),road_point(a1,r2(a1)+side-rr(a1)),k*7.3+mid*11.0)

func seat(x: float, z: float, yaw_: float, day := false) -> void:
	add_folk(Vector3(x,PAD_Y,z),yaw_,1,day)

func folk_lake() -> void:
	seat(-17,102,0.0); seat(-17,104,PI); seat(-17,107,0.0,true)
	add_folk(Vector3(-9.6,PAD_Y,111.6),-PI/2.0,0)  # penjual
	add_folk(Vector3(-13.3,PAD_Y,114.6),PI/2.0,3,true)  # pembeli
	seat(-28,95.6,-PI/2.0,true); seat(-28,96.5,-PI/2.0,true); seat(-28,116,-PI/2.0)
	group_talk(Vector3(-30,PAD_Y+0.2,62),3)  # di gazebo
	add_folk(Vector3(-35.2,PAD_Y,79.6),-PI/2.0,0,true)  # difoto di bingkai
	add_folk(Vector3(-32.6,PAD_Y,80.6),-PI/2.0,3,true)
	add_folk(Vector3(-83.2,DECK_Y,90.6),-PI/2.0,3,true)  # pemancing
	things.append([Vector3(-84.2,DECK_Y+1.55,90.6),"3d3a36",Vector3(2.0,0.035,0.035),0.0])
	group_talk(Vector3(1.5,PAD_Y,68.5),2)  # parkiran
	walker(Vector3(-25,PAD_Y+0.1,68),Vector3(-25,PAD_Y+0.1,86),1.0)
	walker(Vector3(-34,PAD_Y+0.09,90.6),Vector3(-4,PAD_Y+0.09,90.6),19.0)
	walker(Vector3(-25.6,PAD_Y+0.1,117),Vector3(-25.6,PAD_Y+0.1,94),33.0)

func spot(fw: float, sd: float, pose: int, turn := 0.0, day := true) -> void:
	var p := pt(fw,sd)
	add_folk(Vector3(p.x,hgt(p.x,p.y),p.y),atan2(dir.x,dir.y)+turn,pose,day)

func place_bike(fw: float, sd: float, turn: float, i: int) -> void:
	var p := pt(fw,sd)
	parked(Vector3(p.x,hgt(p.x,p.y),p.y),atan2(dir.x,dir.y)+turn,i)

func folk_places() -> void:
	var keep_o := origin; var keep_d := dir
	for n in 4:
		var line: PackedVector2Array = branches[n]
		origin = ZONES[n][1]; dir = (origin-line[line.size()-5]).normalized()
		if n == 0:  # Bukit Bintang
			spot(15,-6.5,1,0.0,false); spot(15,-5.6,1,0.0,false); spot(17.6,2.5,3); spot(17.4,3.6,0,-0.5)
			place_bike(6,-5,0.6,1); place_bike(6.4,-6.2,0.5,3)
		elif n == 1:  # Puncak Angin
			spot(11,-1.4,1); spot(13.4,3.0,3); spot(13.6,4.0,2,-1.2)
			place_bike(2,-6.8,-0.7,0)
		elif n == 2:  # Hutan Pinus: berkemah
			var c := pt(9,-11.5)
			group_talk(Vector3(c.x,hgt(c.x,c.y),c.y),3,false)
			spot(8,-8.4,1,0.0,false); place_bike(4,-5.5,0.9,4)
		else:  # Padang Ilalang
			spot(35,2.6,1); spot(36,-8,3); place_bike(31,5.5,1.2,2)
	var a := SEA_A-0.06
	dir = Vector2(cos(a),sin(a)); origin = dir*r2(a)
	for k in [-11.0,11.0]:
		spot(58.6,k,0,PI,false); spot(55.9,k-0.9,0,0.0,false); spot(55.9,k+0.8,3,-0.3)
		place_bike(52,k+4.0,1.4,int(k)+12)
	spot(68,-13.2,1,0.0); spot(91,-16.8,3,-1.4); spot(74,4,2,0.8)
	origin = keep_o; dir = keep_d

# ---- pejalan kaki ----
func leg(skin: Color) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tube(st,Vector3.ZERO,Vector3(0,-0.76,0.01),0.08,PANTS)
	orb(st,Vector3(0,-0.8,0.05),Vector3(0.14,0.11,0.27),Color("2a211c"))
	return st.commit()

func solo(mesh: Mesh, shirt: Color, parent: Node3D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true
	mm.mesh = mesh; mm.instance_count = 1
	mm.set_instance_transform(0,Transform3D()); mm.set_instance_custom_data(0,shirt); mm.set_instance_color(0,Color.WHITE)
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = folk_mat(); o.cast_shadow = 0
	o.visibility_range_end = 110.0; parent.add_child(o); return o

func walker(from: Vector3, to: Vector3, phase: float) -> void:
	var i := walkers.size()
	var skin := Color(SKIN[i%4])
	var node := Node3D.new(); add_child(node)
	solo(person(4,skin),Color(SHIRT[(i*3)%SHIRT.size()]),node)
	var legs := []
	for x in [-0.1,0.1]:
		var o := solo(leg(skin),Color.WHITE,node); o.position = Vector3(x,0.86,0); legs.append(o)
	node.position = from
	# kotak batas rute + 110 m, dan sisa waktu jeda gerak (lihat scenery)
	walkers.append([node,legs[0],legs[1],from,to,phase,
		minf(from.x,to.x)-110.0,maxf(from.x,to.x)+110.0,minf(from.z,to.z)-110.0,maxf(from.z,to.z)+110.0,-1.0])

func folk_commit() -> void:
	var meshes := {}
	for key in folk:
		var id := [key[0],key[1]]
		if not meshes.has(id): meshes[id] = person(key[0],Color(SKIN[key[1]]))
		var o := folk_batch(meshes[id],folk[key],150.0)
		if key[2]: day_folk.append(o)
	var bm := bike_mesh(); var sectors := {}
	for e in bikes:
		var k := Vector2i(floori(e[0].origin.x/120),floori(e[0].origin.z/120))
		if not sectors.has(k): sectors[k] = []
		sectors[k].append(e)
	for k in sectors: folk_batch(bm,sectors[k],180.0)
	var list := []
	for t in things: part(list,t[0],t[3],Vector3.ZERO,t[2],t[1])
	var plain := StandardMaterial3D.new(); plain.vertex_color_use_as_albedo = true; plain.vertex_color_is_srgb = true; plain.roughness = 0.95
	batch(BoxMesh.new(),plain,list,"clutter")
	if get("stats") != null: call("apply_quality",get("level"))
	folk.clear(); bikes.clear(); things.clear()

# tiap petak punya pusat sendiri supaya jarak pandang dan culling bekerja
func folk_batch(mesh: Mesh, list: Array, far: float) -> MultiMeshInstance3D:
	var mid := Vector3.ZERO
	for e in list: mid += e[0].origin
	mid /= list.size()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true
	mm.mesh = mesh; mm.instance_count = list.size()
	for i in list.size():
		var t: Transform3D = list[i][0]; t.origin -= mid
		mm.set_instance_transform(i,t); mm.set_instance_custom_data(i,list[i][1]); mm.set_instance_color(i,Color.WHITE)
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = folk_mat(); o.cast_shadow = 0
	o.position = mid; o.visibility_range_end = far; add_child(o)
	return o

func scenery(dt: float) -> void:
	super(dt)
	var out := int(day_t/DAY_STEP) < 5 and weather != 2
	for o in day_folk: o.visible = out
	var now := fmod(Time.get_unix_time_from_system(),100000.0)
	var at := cam.position
	for w in walkers:
		var node: Node3D = w[0]
		var from: Vector3 = w[3]; var to: Vector3 = w[4]
		# kotak batas rute + 110 m: membuang pejalan kaki yang jauh tanpa hitung ruas garis
		# GDScript tidak punya sambungan baris; semua syarat ditulis dalam satu ekspresi
		var near: bool = out and at.x > w[6] and at.x < w[7] and at.z > w[8] and at.z < w[9] and Geometry2D.get_closest_point_to_segment(Vector2(at.x,at.z),Vector2(from.x,from.z),Vector2(to.x,to.z)).distance_to(Vector2(at.x,at.z)) < 110.0
		if node.visible != near: node.visible = near
		if not near: continue
		# badan berayun dari waktu, bukan dari delta: cukup 12 Hz, mata tidak melihat bedanya
		w[10] = 1.0 if w[10] < 0.0 else w[10]-dt
		if w[10] > 0.0: continue
		w[10] = 1.0/12.0
		var span := maxf(from.distance_to(to),1.0)
		var s := fposmod((now+w[5])*1.1,span*2.0)
		var back := s > span
		var p := from.lerp(to,(span*2.0-s if back else s)/span)
		p.y = ground(p.x,p.z) if absf(ground(p.x,p.z)-p.y) < 1.5 else p.y
		var d := from-to if back else to-from
		var swing := sin((now+w[5])*6.0)*0.5
		node.position = p+Vector3.UP*absf(cos((now+w[5])*6.0))*0.03
		node.rotation.y = atan2(d.x,d.z)
		w[1].rotation.x = swing; w[2].rotation.x = -swing
