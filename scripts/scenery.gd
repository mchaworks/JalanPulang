extends "res://scripts/controls.gd"

const DAY_STEP := 450.0  # detik per suasana
const HOUR_NAMES := ["pagi","siang","sore","golden hour","senja","malam"]
# [tinggi matahari, arah, warna, energi, langit atas, cakrawala, kabut, ambient, lampu, pekat bayangan, pendar daun]
const TIMES := [
	[-14.0,80.0,"ffd4a0",0.6,"5f9cb8","f2d3bc",0.0038,0.7,0.0,0.6,0.09,"fff0d4","f3b49a","9d8cb0"],
	[-55.0,35.0,"fff4e2",0.95,"2f7fc0","bfe0ea",0.0010,0.65,0.0,0.85,0.11,"fffaf0","e4dfe8","93a6cc"],
	[-30.0,-20.0,"ffdca8",0.95,"3d8fb5","ead9c4",0.0012,0.62,0.0,0.85,0.10,"fff0cc","efbd9e","9a8fb4"],
	[-13.0,-48.0,"ffb45a",1.1,"3f8fa8","f7b47a",0.0016,0.6,0.1,0.8,0.09,"ffe6b4","ee9a80","8d73a6"],
	[-5.0,-70.0,"ff7f5c",0.5,"3a4a7a","ee8578",0.0022,0.55,0.7,0.6,0.04,"ffc09a","d9707a","5e4a7e"],
	[-42.0,20.0,"9db4ff",0.2,"0b1230","26325a",0.0018,0.75,1.0,0.5,0.008,"7f90bc","46547f","232c54"]]

var day_t := 1.0*DAY_STEP  # mulai siang cerah
var light_t := 1.0*DAY_STEP  # jam yang sedang tampil; mengejar day_t bila melompat
const Fog := preload("res://scripts/env/fog_controller.gd")
var fog_ctl := Fog.new(env)
var sky_t := 1.0
var sun_t := 0.0
var fireflies := CPUParticles3D.new()
var lamp_mat := StandardMaterial3D.new()
var kaca_mat := StandardMaterial3D.new()
var headlight := SpotLight3D.new()
var rain := CPUParticles3D.new()
# campuran cuaca: bergeser pelan supaya tidak ada pergantian mendadak
var cover := 0.0; var rain_mix := 0.0; var fog_mix := 0.0
var sky_now: Array = []  # [atas, cakrawala] yang sedang tampil
var rain_audio: AudioStreamGeneratorPlayback; var rain_gain := 0.0; var rain_low := 0.0

func set_weather() -> void:
	wet = weather == 2
	sky_t = 1.0  # terapkan suasana di frame berikutnya

func snap_light() -> void:  # langsung ke suasana tujuan (awal game dan potret)
	cover = [0.0,0.6,1.0,0.55][weather]; rain_mix = float(weather == 2); fog_mix = float(weather == 3)
	light_t = day_t
	sky_now = []; sky_t = 1.0; scenery(0.0)

func road_point(a: float, off: float) -> Vector3:
	var p := Vector3(cos(a)*(rr(a)+off),0,sin(a)*(rr(a)+off))
	p.y = hgt(p.x,p.z)
	return p

func part(list: Array, origin: Vector3, heading: float, offset: Vector3, size: Vector3, color: String, grounded := true) -> void:
	var b := Basis(Vector3.UP,heading)
	# Benda yang alasnya menapak: kaki diteruskan sampai titik tanah terendah, lalu diberi tabrakan.
	# Benda di atas air, atap, dan lampu gantung tidak ikut (titik asalnya jauh dari tanah).
	if grounded and offset.y-size.y*0.5 <= 0.12 and absf(origin.y-hgt(origin.x,origin.z)) < 0.6:
		var mid := origin+b*offset
		var bottom := mid.y-size.y*0.5; var top := mid.y+size.y*0.5
		var here := hgt(mid.x,mid.z); var low := here
		for x: float in [-0.5,0.0,0.5]:
			for z: float in [-0.5,0.0,0.5]:
				if x == 0.0 and z == 0.0: continue
				var w := mid+b*Vector3(x*size.x,0,z*size.z)
				low = minf(low,hgt(w.x,w.z))
		# 0,6 m tertanam: menutup celah tanah versi jauh yang lebih kasar
		var new_bottom := maxf(minf(bottom,low-0.6),bottom-4.0)
		if top-here > 0.45 and bottom-here < 1.3 and (size.y >= 0.7 or maxf(size.x,size.z) >= 0.25):
			add_box(Vector2(mid.x,mid.z),heading,Vector2(size.x,size.z)*0.5,top-here)
		offset.y -= (bottom-new_bottom)*0.5
		size.y = top-new_bottom
	list.append([Transform3D(b*Basis.from_scale(size),origin+b*offset),Color(color)])

# petak grid, bukan irisan sudut: irisan sudut mencampur jalan dalam dan lingkar luar (ratusan meter)
# sehingga culling tidak bekerja dan benda dekat bisa hilang di kualitas rendah
const CELL := 128.0

func batch(mesh: Mesh, m: Material, list: Array, group := "detail", shadow := 0, far := 0.0) -> void:
	var cells := {}
	for e in list:
		var o: Vector3 = e[0].origin
		var uk: Vector3 = e[0].basis.get_scale().abs()
		var urut := [uk.x,uk.y,uk.z]; urut.sort()
		# mungil: sisi terpanjang < 1,2 m dan sisi tengah < 0,6 m (tiang listrik tidak ikut)
		var mungil := 1 if group == "detail" and far == 0.0 and urut[2] < 1.2 and urut[1] < 0.6 else 0
		var k := Vector3i(floori(o.x/CELL),floori(o.z/CELL),mungil)
		if not cells.has(k): cells[k] = []
		cells[k].append(e)
	for k in cells: batch_one(mesh,m,cells[k],"rinci" if k.z == 1 else group,shadow,far)

# jarak pandang diukur dari tengah petak: radius petak ikut ditambahkan supaya isi terjauh tidak hilang
func cell_radius(list: Array) -> float:
	var first: Vector3 = list[0][0].origin
	var lo := Vector2(first.x,first.z); var hi := lo
	for e in list:
		var o: Vector3 = e[0].origin
		lo = lo.min(Vector2(o.x,o.z)); hi = hi.max(Vector2(o.x,o.z))
	return lo.distance_to(hi)*0.5

# far > 0: jarak pandang tetap (tidak ikut preset kualitas)
func batch_one(mesh: Mesh, m: Material, list: Array, group: String, shadow := 0, far := 0.0) -> void:
	if list.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	mm.mesh = mesh; mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i,list[i][0]); mm.set_instance_color(i,list[i][1])
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.cast_shadow = shadow
	var r := cell_radius(list)
	o.set_meta("r",r)
	add_child(o)
	if far > 0.0: o.visibility_range_end = far+r
	else: o.add_to_group(group)

func build_roadside() -> void:
	var boxes := []; var roofs := []; var lamps := []; var tops := []; var homes := []
	var n := 0
	for site in sites():
		n += 1
		if work_full():
			await get_tree().process_frame
			work_begin()
		var p := road_point(site["a"],site["off"]); var h: float = site["h"]; var i: int = site["i"]
		if site["kind"] == "pole":
			part(boxes,p,h,Vector3(0,3,0),Vector3(0.18,6,0.18),"4a3b2c")
			part(boxes,p,h,Vector3(0,5.7,0),Vector3(1.3,0.1,0.12),"4a3b2c")
			tops.append([p+Vector3.UP*5.75,Basis(Vector3.UP,h).x*0.55])
			detail_tiang(p,h,i)
		elif site["kind"] == "house":
			var warung := i%3 == 0
			var front := -1.0 if site.get("side",site["off"]) > 0 else 1.0
			if not warung:
				call("house",boxes,roofs,lamps,p,h,front,i)
				continue
			call("plinth",boxes,p,h,front)
			var style := int(hash2(i,41)*3.0)%3
			if style > 0:
				call("warung",boxes,lamps,p,h,front,i,style)
				continue
			var wall: String = ["b9794a","8a6440","a9bdb0","d8cdb4"][int(hash2(i,8)*4.0)%4]
			part(boxes,p,h,Vector3(0,1.3,0),Vector3(3.5,2.8,5),wall)
			part(get("hips") if i%2 == 0 else roofs,p,h,Vector3(0,3.45,0),Vector3(4.6,1.5,5.8),["5c5f63","7a6a58","4f6f78","8a3f2c"][int(hash2(i,9)*4.0)%4])
			for face in [-1.78,1.78]:
				for z in [-1.2,1.2]:
					part(lamps,p,h,Vector3(face,1.4,z),Vector3(0.05,0.8,0.9),"ffd27a")
			part(boxes,p,h,Vector3(front*1.77,0.85,0),Vector3(0.08,1.75,0.85),"5b3b25")  # pintu
			for face in [-1.79,1.79]:
				for z in [-1.2,1.2]:
					part(boxes,p,h,Vector3(face,1.88,z),Vector3(0.12,0.1,1.1),"efe6d0")
					part(boxes,p,h,Vector3(face,0.93,z),Vector3(0.14,0.1,1.1),"efe6d0")
			part(boxes,p,h,Vector3(front*2.45,2.35,0),Vector3(1.5,0.1,5.2),"c9a15a" if warung else "7b6a58")  # teras
			for z in [-2.4,2.4]: part(boxes,p,h,Vector3(front*3.05,1.15,z),Vector3(0.1,2.3,0.1),"6b4a2f")
			part(lamps,p,h,Vector3(front*2.9,2.05,0),Vector3(0.22,0.3,0.22),"ffb050")
			if warung:
				part(boxes,p,h,Vector3(2.3 if site["off"] < 0 else -2.3,0.45,0),Vector3(0.5,0.1,2.6),"6b4a2f")
			house_detail(lamps,p,h,front,warung,i)
		elif site["kind"] == "spbu":
			spbu_detail(boxes,lamps,p,h)
			part(boxes,p,h,Vector3(0,0.05,0),Vector3(9,0.3,12),"8d8d88")
			for x in [-3.0,3.0]:
				for z in [-4.0,4.0]:
					part(boxes,p,h,Vector3(x,2.2,z),Vector3(0.3,4.4,0.3),"d8d8d4")
			part(boxes,p,h,Vector3(0,4.6,0),Vector3(8,0.45,10),"b23a2e")
			part(lamps,p,h,Vector3(0,4.33,0),Vector3(5,0.08,7),"fff0c0")
			for z in [-2.0,2.0]:
				part(boxes,p,h,Vector3(0,0.9,z),Vector3(0.6,1.5,0.9),"c84632")
	await get_tree().process_frame
	build_story(boxes,lamps)
	await get_tree().process_frame
	build_villages(boxes,lamps)
	await get_tree().process_frame
	build_lakeside(boxes)
	await get_tree().process_frame
	build_coast(boxes)
	await get_tree().process_frame
	await get_tree().process_frame
	build_bridge(boxes)
	build_wires(tops)
	await call("detail_dunia",boxes,roofs)
	var plain := StandardMaterial3D.new(); plain.vertex_color_use_as_albedo = true; plain.roughness = 0.95
	lamp_mat.vertex_color_use_as_albedo = true; lamp_mat.emission_enabled = true; lamp_mat.emission = Color("ffb347")
	var box := BoxMesh.new(); var prism := PrismMesh.new()
	batch(bulat(),bulat_mat(),boxes); batch(atap(0.5),atap_mat(),roofs); batch(miring(),atap_mat(),teras_list); call("batch_kaca",box,lamps)
	batch(call("hip_mesh"),plain,get("hips"))
	build_detail(plain)
	build_destinations(plain)

# Benda lebar atau panjang yang mengikuti lengkung tanah. Satu bentuk menyambung: tinggi tiap titik
# diambil dari tanah di bawahnya, jadi tidak ada celah atau undakan. offset.y diukur dari tanah.
var drape_tools := {}  # satu mesh per petak 128 m

func drape(_list: Array, origin: Vector3, heading: float, offset: Vector3, size: Vector3, color: String) -> void:
	var b := Basis(Vector3.UP,heading)
	var key := Vector2i(floori(origin.x/CELL),floori(origin.z/CELL))
	if not drape_tools.has(key):
		var fresh := SurfaceTool.new(); fresh.begin(Mesh.PRIMITIVE_TRIANGLES); drape_tools[key] = fresh
	var st: SurfaceTool = drape_tools[key]
	var flat := offset.y+size.y*0.5 <= 0.4  # lantai: tepinya ditanam supaya tidak bercelah
	var top := offset.y+size.y*0.5
	var bottom := offset.y-size.y*0.5-(0.25 if flat else 0.0)
	var nx := maxi(1,ceili(size.x)); var nz := maxi(1,ceili(size.z))
	var grid := []  # titik tanah
	var tegak := not flat and minf(size.x,size.z) > 0.3 and maxf(size.x,size.z) <= 4.0
	var level := hgt(origin.x,origin.z)
	if tegak and offset.y-size.y*0.5 <= 0.12:  # kaki diteruskan sampai tanah terendah
		for sx: float in [-0.5,0.5]:
			for sz: float in [-0.5,0.5]:
				var c := origin+b*Vector3(offset.x+size.x*sx,0,offset.z+size.z*sz)
				bottom = minf(bottom,hgt(c.x,c.z)-level-0.05)
	for i in nx+1:
		var column := []
		for j in nz+1:
			var w := origin+b*Vector3(offset.x-size.x*0.5+size.x*i/nx,0,offset.z-size.z*0.5+size.z*j/nz)
			column.append(Vector3(w.x,level if tegak else hgt(w.x,w.z),w.z))
		grid.append(column)
	var col := Color(color)
	var up := Vector3.UP*top; var down := Vector3.UP*bottom
	for i in nx:
		for j in nz:
			drape_quad(st,[grid[i][j]+up,grid[i+1][j]+up,grid[i+1][j+1]+up,grid[i][j+1]+up],Vector3.UP,col)
	for i in nx:  # sisi panjang searah x
		for e in [[0,-1.0],[nz,1.0]]:
			var p: Vector3 = grid[i][e[0]]; var q: Vector3 = grid[i+1][e[0]]
			drape_quad(st,[p+up,q+up,q+down,p+down],b.z*e[1],col)
	for j in nz:  # sisi searah z
		for e in [[0,-1.0],[nx,1.0]]:
			var p: Vector3 = grid[e[0]][j]; var q: Vector3 = grid[e[0]][j+1]
			drape_quad(st,[p+up,q+up,q+down,p+down],b.x*e[1],col)
	if not flat and offset.y-size.y*0.5 < 1.3:
		var mid := origin+b*offset
		add_box(Vector2(mid.x,mid.z),heading,Vector2(size.x,size.z)*0.5,top)

# Godot menganggap sisi depan yang searah jarum jam: urutan dibalik bila perlu
func drape_quad(st: SurfaceTool, v: Array, normal: Vector3, col: Color) -> void:
	for t in [[0,1,2],[0,2,3]]:
		var a: Vector3 = v[t[0]]; var b: Vector3 = v[t[1]]; var c: Vector3 = v[t[2]]
		if (b-a).cross(c-a).dot(normal) > 0.0:
			var swap := b; b = c; c = swap
		for p in [a,b,c]:
			st.set_color(col); st.set_normal(normal); st.add_vertex(p)

# jalan setapak: satu pita menyambung mengikuti titik-titiknya, termasuk di belokan
func ribbon(points: Array, width: float, top: float, color: String) -> void:
	var line: Array = [points[0]]
	for i in points.size()-1:
		var a: Vector2 = points[i]; var b: Vector2 = points[i+1]
		var steps := maxi(1,ceili(a.distance_to(b)))
		for s in range(1,steps+1): line.append(a.lerp(b,float(s)/steps))
	var key := Vector2i(floori(line[0].x/CELL),floori(line[0].y/CELL))
	if not drape_tools.has(key):
		var fresh := SurfaceTool.new(); fresh.begin(Mesh.PRIMITIVE_TRIANGLES); drape_tools[key] = fresh
	var st: SurfaceTool = drape_tools[key]
	var edges := []
	for i in line.size():
		var p: Vector2 = line[i]
		var d: Vector2 = (line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
		var pair := []
		for side: float in [-0.5,0.5]:
			var q := p+d.orthogonal()*width*side
			pair.append(Vector3(q.x,hgt(q.x,q.y),q.y))
		edges.append(pair)
	var up := Vector3.UP*top; var down := Vector3.DOWN*0.2; var col := Color(color)
	for i in line.size()-1:
		var l0: Vector3 = edges[i][0]; var r0: Vector3 = edges[i][1]; var l1: Vector3 = edges[i+1][0]; var r1: Vector3 = edges[i+1][1]
		drape_quad(st,[l0+up,r0+up,r1+up,l1+up],Vector3.UP,col)
		drape_quad(st,[l0+up,l1+up,l1+down,l0+down],(l0-r0).normalized(),col)
		drape_quad(st,[r0+up,r1+up,r1+down,r0+down],(r0-l0).normalized(),col)
		var seg := [line[i],line[i+1],width*0.5+0.4]
		for x in range(-1,2):
			for z in range(-1,2):
				var cell := Vector2i(floori(line[i].x/8)+x,floori(line[i].y/8)+z)
				if not paved_cells.has(cell): paved_cells[cell] = []
				paved_cells[cell].append(seg)

func drape_commit() -> void:
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.roughness = 0.95; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for key in drape_tools: inst(drape_tools[key].commit(),m)
	drape_tools.clear()

func sign_post(at: Vector3) -> void:
	var low := hgt(at.x,at.z)
	if at.y-low < 0.8 or at.y-low > 7.0: return
	var m := BoxMesh.new(); m.size = Vector3(0.12,at.y-low+0.3,0.12)
	var o := inst(m,mat(Color("6b4a2f")))
	o.position = Vector3(at.x,(at.y+low-0.9)*0.5,at.z); o.visibility_range_end = 70.0
	add_box(Vector2(at.x,at.z),0.0,Vector2(0.06,0.06),at.y-low)

func sign_at(at: Vector3, text: String, post := false) -> void:
	if post and road_dist(at.x,at.z) < 6.4:
		var p := Vector2(at.x,at.z)
		var g := Vector2(road_dist(p.x+1,p.y)-road_dist(p.x-1,p.y),road_dist(p.x,p.y+1)-road_dist(p.x,p.y-1))
		g = g.normalized() if g.length() > 0.05 else Vector2.RIGHT
		for i in 12:
			if road_dist(p.x,p.y) >= 6.6: break
			p += g
		at = Vector3(p.x,at.y,p.y)
	if post: sign_post(at)
	var l := Label3D.new(); l.text = text; l.position = at; l.pixel_size = 0.008; l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; l.modulate = Color("fff0c8"); l.visibility_range_end = 70; l.visibility_range_begin = 3.0
	add_child(l)

func build_story(boxes: Array, lamps: Array) -> void:
	# patok kilometer menuju rumah
	for i in 12:
		var a := i*TAU/12+0.12
		if absf(wrapf(a-RIVER_A,-PI,PI))*rr(a) < 50: continue
		var p := road_point(a,6.0)
		if road_dist(p.x,p.z) < 5.6: continue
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
		if road_dist(p.x,p.z) < 5.8: continue
		part(boxes,p,-a,Vector3(0,1.6,0),Vector3(0.07,3.2,0.07),"8a7a55")
		part(boxes,p,-a,Vector3(0.28,2.6,0),Vector3(0.5,1.1,0.03),["c8382e","e8e2d0","e0a82e"][i%3])
		part(lamps,p,-a,Vector3(0,3.25,0),Vector3(0.18,0.22,0.18),"ffc066")
	# batu dan semak supaya tepi jalan tidak kosong
	var rocks := []; var bushes := []
	for i in 900:
		var a := hash2(i,11)*TAU
		var off := (7.0+hash2(i,12)*9.0)*(1.0 if hash2(i,13) > 0.5 else -1.0)
		var p := road_point(a,off)
		if not call("can_place",p.x,p.z,1.0): continue
		var k := 0.3+hash2(i,14)*0.7
		if i%3 == 0: part(rocks,p,a,Vector3(0,0.1,0),Vector3(k,k*0.6,k*0.8),"7d776c")
		else: part(bushes,p,a,Vector3.ZERO,Vector3.ONE*(k+0.3),["ffffff","e6e6c8","d8f0d0"][i%3],false)
	var plain := StandardMaterial3D.new(); plain.vertex_color_use_as_albedo = true; plain.vertex_color_is_srgb = true; plain.roughness = 1.0
	var low := SphereMesh.new(); low.radius = 0.7; low.height = 1.4; low.radial_segments = 6; low.rings = 2
	batch(call("stone",10,0.7,0.8),plain,rocks,"clutter")
	batch(call("bush",0),plain,bushes,"clutter")

func build_lakeside(boxes: Array) -> void:
	# pagar pengaman di sisi danau
	for i in 300:
		var t := i*TAU/300.0
		var p := lake_point(t,LAKE_ROAD-3.2); var q := lake_point(t+TAU/300.0,LAKE_ROAD-3.2)
		if absf(wrapf(t,-PI,PI)) < 0.2 or branch_dist(p) < 9.0: continue
		var h := atan2(q.x-p.x,q.y-p.y)
		var base := Vector3(p.x,1.2,p.y)
		part(boxes,base,h,Vector3(0,0.4,0),Vector3(0.14,0.8,0.14),"8f9498")
		var mid := (p+q)*0.5
		drape(boxes,Vector3(mid.x,1.2,mid.y),h,Vector3(0,0.68,0),Vector3(0.07,0.24,p.distance_to(q)),"c4c9cc")
	# semak rimbun di antara jalan dan air
	var shrubs := []
	for i in 520:
		var p := lake_point(i*TAU/520.0+hash2(i,51)*0.01,75.0+hash2(i,52)*3.0)
		if absf(shore_angle(p.x,p.y)) < 0.2 or branch_dist(p) < 9.0: continue
		var k := 0.7+hash2(i,53)*1.3
		part(shrubs,Vector3(p.x,hgt(p.x,p.y),p.y),hash2(i,54)*TAU,Vector3.ZERO,Vector3.ONE*k,["ffffff","dcecc8","f0f0d0"][i%3],false)
	var sm := StandardMaterial3D.new(); sm.vertex_color_use_as_albedo = true; sm.vertex_color_is_srgb = true; sm.roughness = 1.0
	batch(call("bush",1),sm,shrubs,"clutter")
	# cermin tikungan
	for t in [0.5,2.0,3.6,5.2]:
		var p := lake_point(t,LAKE_ROAD-3.6)
		var at := Vector3(p.x,1.2,p.y)
		part(boxes,at,-t,Vector3(0,1.6,0),Vector3(0.09,3.2,0.09),"777c80")
		var disc := inst(cylinder(0.55,0.55,0.08,16),mat(Color("dfe8ee")))
		disc.position = at+Vector3.UP*3.3; disc.rotation = Vector3(PI/2,-t,0); disc.visibility_range_end = 200.0
	# beringin besar dengan akar gantung, menaungi jalan
	var n := 0
	for t in [0.25,1.2,2.6,4.2,5.6]:
		var p := lake_point(t,LAKE_ROAD+4.0)
		if Geometry2D.get_closest_point_to_segment(p,LINK_A,LINK_B).distance_to(p) < 10.0: continue
		var inward := (LAKE-p).normalized()
		var at := Vector3(p.x,1.0,p.y); var over := Vector3(inward.x,0,inward.y)
		var daun := []
		round_blocks.append([p,1.2])
		for k in 11:
			n += 1
			var c := at+over*(hash2(n,1)*9.0)+Vector3((hash2(n,2)-0.5)*9.0,7.5+hash2(n,3)*4.0,(hash2(n,4)-0.5)*9.0)
			daun.append([c-at,2.4+hash2(n,5),"2f5c34" if k%2 == 0 else "46763a"])
			if k%2 == 0: part(boxes,c,0.0,Vector3(0,-3.0,0),Vector3(0.06,3.6,0.06),"6b5a40")
		var big := inst(call("beringin",daun),null); big.position = at; big.visibility_range_end = 450.0
	sign_at(Vector3(LINK_A.x+12.0,4.5,LINK_A.y+6.0),"Danau Ranau",true)

func build_coast(boxes: Array) -> void:
	var tinted := mat(Color.WHITE,true)
	var cliffs := []; var crowns := []; var shore := [[],[]]
	for i in 150:
		var a := SEA_A-0.34+i*0.68/150.0
		var h := -a
		# tembok batu dan patok belang di sisi laut
		if absf(a-(SEA_A-0.06))*r2(a) < 5.0: continue  # celah jalan turun ke pantai
		var wall := road_point(a,r2(a)+7.2-rr(a))
		drape(boxes,wall,h,Vector3(0,0.35,0),Vector3(0.6,0.7,r2(a)*0.68/150.0+0.3),"9a9384")
		if i%3 == 0:
			var post := road_point(a,r2(a)+6.3-rr(a))
			part(boxes,post,h,Vector3(0,0.45,0),Vector3(0.28,0.9,0.28),"f2c029")
			part(boxes,post,h,Vector3(0,0.55,0),Vector3(0.3,0.18,0.3),"c8382e")
			part(boxes,post,h,Vector3(0,0.96,0),Vector3(0.3,0.14,0.3),"f4f4ee")
		# tebing batu di sisi darat
		if i%2 == 0 and absf(wrapf(a-SEA_A,-PI,PI))*r2(a) > 16.0:
			var high := 7.0+hash2(i,21)*9.0
			var cliff := road_point(a,r2(a)-11.5-rr(a))
			cliffs.append([Transform3D(Basis(Vector3.UP,hash2(i,25)*TAU)*Basis.from_scale(Vector3(3.6,high,3.6)),cliff),Color("8d8778")])
			crowns.append([Transform3D(Basis(Vector3.UP,hash2(i,26)*TAU)*Basis.from_scale(Vector3(2.6,1.7,2.6)),cliff+Vector3.UP*high),Color("3f6b32")])
		if i%7 == 0:
			var at := road_point(a,r2(a)+52.0+hash2(i,22)*16.0-rr(a))
			add_box(Vector2(at.x,at.z),0.0,Vector2(0.3,0.3),5.0)
			shore[int(hash2(i,24)*2.0)%2].append([Transform3D(Basis(Vector3.UP,hash2(i,23)*TAU),at),Color.WHITE])
	sign_at(road_point(SEA_A-0.33,r2(SEA_A-0.33)-7.0-rr(SEA_A-0.33))+Vector3.UP*3.0,"Pantai Senja",true)
	batch(call("mesh_tebing"),tinted,cliffs,"",0,500.0)
	batch(call("mesh_tajuk"),tinted,crowns,"",0,400.0)
	for v in 2: batch(call("palm",v),tree_mat(),shore[v],"",0,600.0)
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
	sh.code = "shader_type spatial; render_mode cull_disabled; void fragment(){ float d = UV.x; vec3 c = mix(vec3(0.12,0.62,0.6),vec3(0.015,0.17,0.36),smoothstep(75.0,300.0,d)); float wave = sin(d*0.16+TIME*1.6+sin(UV.y*0.05)*2.0+sin(UV.y*0.13)); float foam = smoothstep(0.93,1.0,wave)*(1.0-smoothstep(100.0,210.0,d)); ALBEDO = mix(c,vec3(0.95),foam); if (!OUTPUT_IS_SRGB) ALBEDO = pow(ALBEDO,vec3(2.2)); vec2 n = vec2(sin(d*0.9+TIME*2.1)+sin(UV.y*0.7-TIME*1.3), sin(UV.y*1.1+TIME*1.7)+sin(d*0.37-TIME))*0.05; NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(n.x,0.0,n.y,0.0)).xyz); ROUGHNESS = 0.16; METALLIC = 0.15; }"
	var m := ShaderMaterial.new(); m.shader = sh
	inst(st.commit(),m)

func build_villages(boxes: Array, lamps: Array) -> void:
	var people := []
	build_extras(boxes,lamps,people)
	var n := 0
	for v in VILLAGES:
		var mid: float = v[0]
		var half: int = v[1]
		var town := half == 4
		fountain(road_point(mid,r2(mid)+14.0-rr(mid)))
		sign_at(road_point(mid-0.05,r2(mid-0.05)-7.5-rr(mid-0.05))+Vector3.UP*3.0,"Kota" if town else "Desa",true)
		n += 30 if town else 14  # warga ada di warga.gd; n dijaga supaya tinggi ruko tetap
		if town:  # deretan ruko bertingkat di belakang rumah
			for k in range(-4,5):
				var a := mid+k*10.0/r2(mid)
				var off := r2(a)+41.0-rr(a)
				if on_spoke(a,rr(a)+off,9.0): continue
				var p := road_point(a,off)
				var high := 6.0+hash2(k,half+n)*5.0
				ruko(boxes,lamps,p,-a,high,posmod(k,4))
				round_blocks.append([Vector2(p.x,p.z),3.6])
				part(boxes,p,-a,Vector3(-4.6,0.06,0),Vector3(2.2,0.16,9.8),"a49c8d")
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
		if road_dist(p.x,p.z) < 5.8: continue  # pertigaan: tiang tidak boleh di tengah aspal
		part(boxes,p,-a,Vector3(0,2.1,0),Vector3(0.14,4.2,0.14),"3d3a36")
		round_blocks.append([Vector2(p.x,p.z),0.35])
		part(boxes,p,-a,Vector3(-0.5,4.15,0),Vector3(1.1,0.1,0.1),"3d3a36")
		part(lamps,p,-a,Vector3(-1.0,4.0,0),Vector3(0.35,0.2,0.3),"ffd27a")
		detail_lampu(p,-a)
		lampu_jalan.append([p+Basis(Vector3.UP,-a)*Vector3(-1.0,3.85,0),a])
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
				drape(small,p,-a,Vector3(0,0.65,0),Vector3(0.06,0.08,1.8),"c8ad72")
				drape(small,p,-a,Vector3(0,0.32,0),Vector3(0.05,0.07,1.8),"bda167")
				for y: float in [0.2,0.55,0.9]: kayu(p,-a,Vector3(0,y,0),Vector3(0.125,0.025,0.125),"7d6a3e")  # ruas bambu
				for y: float in [0.32,0.65]: kayu(p,-a,Vector3(0,y,0),Vector3(0.14,0.1,0.14),"262422")  # ikatan ijuk
		# sawah di belakang desa
		for i in range(-3,4):
			for j in 3:
				var a := mid+i*9.0/r2(mid)
				var off := r2(a)-36.0-j*9.0
				if on_spoke(a,off,10.0): continue
				var p := road_point(a,off-rr(a))
				drape(small,p,-a,Vector3(0,0.0,0),Vector3(8.4,0.3,8.4),"6b5a3a")
				for x in range(-3,4):
					for z in range(-3,4):
						var w := p+Basis(Vector3.UP,-a)*Vector3(x*1.1,0,z*1.1)
						part(small,Vector3(w.x,hgt(w.x,w.z),w.z),-a,Vector3(0,0.4,0),Vector3(0.22,0.5,0.22),"b7c24a" if j == 1 else "6f9a3c",false)

func fountain(at: Vector3) -> void:
	var shape := []
	for d in [[4.0,0.7,0.35],[0.5,2.4,1.2],[1.4,0.3,2.3]]:  # radius, tinggi, posisi y
		shape.append([cylinder(d[0],d[0],d[1],12),Vector3.UP*d[2],"b8b0a0"])
	shape.append([cylinder(3.6,3.6,0.1,12),Vector3.UP*0.72,"4fa8c8"])  # air kolam
	shape.append([cylinder(4.0,4.0,1.6,12),Vector3.DOWN*0.79,"b8b0a0"])  # pondasi di lereng
	var base := inst(call("compose",shape),null); base.position = at; base.visibility_range_end = 250.0
	add_box(Vector2(at.x,at.z),0.0,Vector2(3.6,3.6),1.0)
	var rinci := inst(compose(rincian_air_mancur()),null); rinci.position = at; rinci.visibility_range_end = 120.0
	var jet := CPUParticles3D.new()
	var drop := BoxMesh.new(); drop.size = Vector3.ONE*0.12; drop.material = mat(Color("d8f2ff"))
	jet.mesh = drop; jet.amount = 60; jet.lifetime = 1.1
	jet.direction = Vector3.UP; jet.spread = 18.0
	jet.initial_velocity_min = 4.0; jet.initial_velocity_max = 5.5
	jet.position = at+Vector3.UP*2.5; jet.visibility_range_end = 150.0
	jet.visible = false; add_child(jet); jets.append(jet)

var jets: Array = []

# bagian untuk compose(): [mesh, posisi, warna, basis]
func _kotak(a: Array, size: Vector3, at: Vector3, c: String, basis := Basis()) -> void:
	var m := BoxMesh.new(); m.size = size
	a.append([m,at,c,basis])

func _tabung(a: Array, r: float, h: float, at: Vector3, c: String, basis := Basis(), seg := 8) -> void:
	a.append([cylinder(r,r,h,seg),at,c,basis])

func rincian_air_mancur() -> Array:
	var a := []
	for n in 28:  # batu bibir kolam, sela sebagai nat
		var b := Basis(Vector3.UP,n*TAU/28.0)
		_kotak(a,Vector3(0.82,0.24,0.5),b*Vector3(0,0.82,3.82),"cfc8b6" if n%2 == 0 else "bfb7a4",b)
		_kotak(a,Vector3(0.6,0.28,0.06),b*Vector3(0,0.35,4.02),"a49d8c",b)  # panel relief
		_kotak(a,Vector3(0.09,0.09,0.04),b*Vector3(0,0.35,4.06),"d8d2c0",b*Basis(Vector3.BACK,PI/4))
	for d: Array in [[0.82,0.16,0.86],[0.62,0.14,1.82],[1.56,0.1,2.48]]:  # gelang pilar dan bibir mangkuk
		_tabung(a,d[0],d[1],Vector3(0,d[2],0),"cfc8b6",Basis(),16)
	_tabung(a,1.34,0.06,Vector3(0,2.52,0),"4fa8c8",Basis(),16)
	_tabung(a,0.2,0.3,Vector3(0,2.6,0),"a49d8c",Basis(),10)
	_tabung(a,0.09,0.14,Vector3(0,2.8,0),"b08d4a",Basis(),8)
	for n in 8:
		var b := Basis(Vector3.UP,n*TAU/8.0)
		_kotak(a,Vector3(0.12,0.1,0.22),b*Vector3(0,2.45,1.58),"b08d4a",b)  # pancuran
		_kotak(a,Vector3(0.1,1.5,0.1),b*Vector3(0,1.3,0.52),"cfc8b6",b)  # alur pilar
	return a

# tiang listrik: palang, penyangga miring, isolator, baut, nomor, dan trafo tiap beberapa tiang
func detail_tiang(p: Vector3, h: float, i: int) -> void:
	var q := func(o: Vector3, s: Vector3, c: String): part(fine,p,h,o,s,c,false)
	for x: float in [-0.55,-0.3,0.3,0.55]:
		q.call(Vector3(x,5.79,0),Vector3(0.05,0.08,0.05),"55585c")
		kayu(p,h,Vector3(x,5.85,0),Vector3(0.11,0.05,0.11),"e8e4d8")  # isolator
		kayu(p,h,Vector3(x,5.7,0.07),Vector3(0.03,0.03,0.03),"2a2a2c")
	for s_: float in [-1.0,1.0]:
		for n in 6: q.call(Vector3(s_*(0.1+n*0.07),5.25+n*0.075,0.07),Vector3(0.09,0.09,0.04),"55585c")
	for y: float in [0.5,5.22,5.7]: q.call(Vector3(0,y,0),Vector3(0.22,0.07,0.22),"55585c")  # klem
	q.call(Vector3(0,1.7,0.1),Vector3(0.14,0.22,0.02),"f0d24a")  # pelat nomor
	for n in 8: kayu(p,h,Vector3(0.12 if n%2 == 0 else -0.12,2.4+n*0.3,0),Vector3(0.1,0.03,0.03),"3a3a3c")  # pijakan
	if i%9 == 4:
		q.call(Vector3(0,4.5,0.3),Vector3(0.5,0.62,0.42),"8a9296")
		for n in 4: q.call(Vector3(-0.18+n*0.12,4.5,0.52),Vector3(0.04,0.5,0.04),"6f777b")
		for x: float in [-0.14,0.14]: q.call(Vector3(x,4.9,0.3),Vector3(0.07,0.18,0.07),"e8e4d8")
		q.call(Vector3(0,4.15,0.2),Vector3(0.6,0.07,0.4),"55585c")

# lampu jalan: dudukan berbaut, cincin, penyangga lengan, dan kap
func detail_lampu(p: Vector3, h: float) -> void:
	var q := func(o: Vector3, s: Vector3, c: String): part(fine,p,h,o,s,c,false)
	q.call(Vector3(0,0.1,0),Vector3(0.44,0.2,0.44),"8d887c")
	q.call(Vector3(0,0.55,0),Vector3(0.22,0.7,0.22),"4a4742")
	for y: float in [0.92,2.6,3.9]: q.call(Vector3(0,y,0),Vector3(0.21,0.06,0.21),"26241f")
	q.call(Vector3(0,4.27,0),Vector3(0.18,0.14,0.18),"26241f")
	q.call(Vector3(-1.0,4.14,0),Vector3(0.46,0.09,0.4),"2a2825")  # kap
	q.call(Vector3(-1.0,3.88,0),Vector3(0.25,0.04,0.22),"f4f0e0")
	for n in 6: q.call(Vector3(-0.1-n*0.08,3.65+n*0.085,0),Vector3(0.1,0.1,0.05),"3d3a36")
	q.call(Vector3(0,1.25,0.08),Vector3(0.12,0.26,0.02),"6f747a")  # pintu panel
	for x: float in [-0.17,0.17]:
		for z: float in [-0.17,0.17]: kayu(p,h,Vector3(x,0.215,z),Vector3(0.05,0.035,0.05),"c4c9cc")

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
			part(fine,mid,h,Vector3(0,0.55,0),Vector3(0.09,0.09,span),"b9b3a2",false)  # palang tengah
			for n in 4: part(fine,p.lerp(q,(n+0.5)/4.0),h,Vector3(0,0.52,0),Vector3(0.08,0.92,0.08),"cbc5b4",false)  # jeruji
			part(fine,p,h,Vector3(0,1.14,0),Vector3(0.32,0.1,0.32),"a8a292",false)  # kepala tiang
			part(fine,mid,h,Vector3(0,0.03,0),Vector3(0.46,0.14,span),"8d887c",false)  # bibir lantai
			for y: float in [0.08,1.0]:
				for s_: float in [-1.0,1.0]: kayu(p,h,Vector3(s_*0.125,y,0),Vector3(0.03,0.05,0.05),"3a3a3c")  # baut
			if k%4 == 0: part(fine,p,h,Vector3(0,-0.78,0),Vector3(1.3,0.22,1.3),"8d887c",false)  # kepala pilar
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
	var gen := AudioStreamGenerator.new(); gen.mix_rate = RATE; gen.buffer_length = 0.15
	var p := AudioStreamPlayer.new(); p.stream = gen; p.volume_db = -14; add_child(p); p.play()
	rain_audio = p.get_stream_playback()

var _quiet := PackedVector2Array()  # dipakai ulang: tidak perlu alokasi baru tiap frame
func silence(out: AudioStreamGeneratorPlayback) -> void:  # hemat CPU saat tidak ada suara
	if out == null: return
	var n := out.get_frames_available()
	if n <= 0: return
	if _quiet.size() != n: _quiet.resize(n)  # membesar mengisi nol, mengecil memotong
	out.push_buffer(_quiet)

func rain_sound() -> void:
	var target := 1.0 if weather == 2 else 0.0
	if target == 0.0 and rain_gain <= 0.0:
		silence(rain_audio); return
	var frames := rain_audio.get_frames_available()
	if frames <= 0: return
	var buf := PackedVector2Array(); buf.resize(frames)
	# satu penyaring rendah + sesekali tetes; ditulis ke satu buffer sekaligus,
	# bukan satu panggilan per sampel (ribuan panggilan per frame di HP)
	for i in frames:
		rain_gain = move_toward(rain_gain,target,0.00005)
		rain_low += (randf_range(-1.0,1.0)-rain_low)*0.35
		var v := rain_low*0.6*rain_gain
		if randf() < 0.0006: v += randf_range(-0.6,0.6)*rain_gain
		buf[i] = Vector2(v,v)
	rain_audio.push_buffer(buf)

func scenery_start() -> void:
	await build_roadside()
	set("roadside_done",true)
	siapkan_lampu_jalan()
	rain_sound_start()
	headlight.spot_range = 45; headlight.spot_angle = 34; headlight.light_color = Color("fff1cf")
	headlight.position = Vector3(0,1.0,0.8); headlight.rotation = Vector3(-0.14,PI,0); bike.add_child(headlight)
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
	for boat in boats:  # perahu mengikuti ombak
		var p: Vector3 = boat.position
		boat.position.y = -1.97+wave(p.x,p.z)
		boat.rotation.z = (wave(p.x+1.0,p.z)-wave(p.x-1.0,p.z))*0.5
		boat.rotation.x = (wave(p.x,p.z-2.0)-wave(p.x,p.z+2.0))*0.25
	# suara dan posisi hujan tiap frame
	if rain_audio: rain_sound()
	rain.position = cam.position+Vector3.UP*7
	# partikel CPU: hanya yang dekat yang dihitung; jaraknya diperiksa tiap 0,5 detik,
	# bukan tiap frame (perahu air mancur tidak bergerak)
	jet_t -= dt
	if jet_t <= 0.0:
		jet_t = 0.5
		for jet in jets:
			jet.visible = jet.position.distance_squared_to(cam.position) < 160.0*160.0
	cover = move_toward(cover,[0.0,0.6,1.0,0.55][weather],dt*0.14)
	rain_mix = move_toward(rain_mix,float(weather == 2),dt*0.18)
	fog_mix = move_toward(fog_mix,float(weather == 3),dt*0.12)
	apply_light(dt)

var jet_t := 0.0

# istirahat atau jam dari tuan rumah melompat: cahaya menyusul beberapa detik, bukan langsung ganti
func follow_clock(dt: float) -> float:
	var total := DAY_STEP*TIMES.size()
	var gap := fposmod(day_t-light_t+total*0.5,total)-total*0.5
	var step := dt*DAY_STEP/4.0
	light_t = fposmod(light_t+clampf(gap,-step,step),total) if absf(gap) > step else day_t
	return absf(gap)

# lampu jalan: cahaya asli hanya untuk yang terdekat (HP tidak kuat 96 sekaligus),
# sisanya diwakili bercak terang di aspal yang hampir gratis
const LAMPU_ASLI := 5
var lampu_jalan: Array = []  # [posisi kepala lampu, sudut]
var sorot: Array[SpotLight3D] = []
var bercak_mat: StandardMaterial3D
var bercak_nyala := false
var sorot_pusat := Vector3.INF

func siapkan_lampu_jalan() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0,0.55,1.0])
	grad.colors = PackedColorArray([Color(1,1,1,1),Color(1,1,1,0.45),Color(1,1,1,0)])
	var tex := GradientTexture2D.new(); tex.gradient = grad; tex.width = 64; tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL; tex.fill_from = Vector2(0.5,0.5); tex.fill_to = Vector2(1.0,0.5)
	bercak_mat = StandardMaterial3D.new()
	bercak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bercak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bercak_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bercak_mat.albedo_texture = tex
	var bidang := PlaneMesh.new(); bidang.size = Vector2(12,12)
	for l in lampu_jalan:
		var a: float = l[1]
		var at := Vector2(cos(a),sin(a))*(r2(a)+2.5)
		var o := inst(bidang,bercak_mat)
		o.position = Vector3(at.x,road_info(at.x,at.y).y+0.2,at.y)
		o.visibility_range_end = 420.0; o.add_to_group("bercak")
	for n in LAMPU_ASLI:
		var s := SpotLight3D.new(); s.light_color = Color("ffd08a")
		s.spot_range = 15.0; s.spot_angle = 68.0; s.spot_attenuation = 0.8
		s.visible = false; add_child(s); sorot.append(s)

func atur_lampu_jalan(terang: float) -> void:
	if bercak_mat == null: return
	var nyala := terang > 0.05
	bercak_mat.albedo_color = Color(1.0,0.72,0.38,0.32*terang)
	if nyala != bercak_nyala:  # 96 node: jangan disetel ulang tiap frame
		bercak_nyala = nyala
		for o in get_tree().get_nodes_in_group("bercak"): o.visible = nyala
		for s in sorot: s.visible = nyala
	for s in sorot: s.light_energy = terang*4.5
	if not nyala or cam.position.distance_squared_to(sorot_pusat) < 64.0: return
	sorot_pusat = cam.position
	var urut := lampu_jalan.duplicate()
	urut.sort_custom(func(x,y): return x[0].distance_squared_to(sorot_pusat) < y[0].distance_squared_to(sorot_pusat))
	for n in mini(LAMPU_ASLI,urut.size()):
		var kepala: Vector3 = urut[n][0]; var a: float = urut[n][1]
		sorot[n].look_at_from_position(kepala,kepala+Vector3(-cos(a)*2.2,-3.85,-sin(a)*2.2))

func apply_light(dt: float) -> void:
	var lag := follow_clock(dt)
	var i := int(light_t/DAY_STEP)%TIMES.size()
	var a: Array = TIMES[i]; var b: Array = TIMES[(i+1)%TIMES.size()]
	# tahan dulu suasananya, lalu berubah pelan di 40% terakhir
	var w := smoothstep(0.6,1.0,fmod(light_t,DAY_STEP)/DAY_STEP)
	var grey := cover*0.65
	sun_t += dt
	if sun_t >= 0.2 or sky_now.is_empty():
		sun_t = 0.0
		sun.rotation_degrees = Vector3(lerpf(a[0],b[0],w),lerp_angle(deg_to_rad(a[1]),deg_to_rad(b[1]),w)*180.0/PI,0)
		sun.light_color = Color(a[2]).lerp(Color(b[2]),w).lerp(Color("cfd8e4"),cover*0.6)
		sun.light_energy = lerpf(a[3],b[3],w)*(1.0-cover*0.6)
		sun.shadow_opacity = minf(lerpf(a[9],b[9],w)*1.2,1.0)*(1.0-cover*0.7)
	# kabut: kabut pagi di danau, hutan, dan lembah, ditambah cuaca
	var mist := 0.0
	var morning := 1.0-w if i == 0 else w if i == TIMES.size()-1 else 0.0
	if morning > 0.0:
		var p := Vector2(cam.position.x,cam.position.z)
		for spot in [[LAKE,260.0],[ZONES[2][1],120.0],[ZONES[0][1],160.0]]:
			mist = maxf(mist,1.0-smoothstep(spot[1]*0.5,spot[1],p.distance_to(spot[0])))
	fog_ctl.density(lerpf(a[6],b[6],w)*0.55,mist*morning,cover,rain_mix,fog_mix,fog_extra)
	env.ambient_light_energy = lerpf(a[7],b[7],w)
	# hamburan atmosfer: warna ikut langit dan matahari, menipis saat kabut atau hujan
	fog_ctl.matahari(0.18*(1.0-cover)*(1.0-fog_mix))
	if udara:
		var cakrawala: Color = sky.sky_horizon_color
		udara.set_shader_parameter("udara",cakrawala.lerp(sky.sky_top_color,0.45))
		udara.set_shader_parameter("surya",cakrawala.lerp(sun.light_color,0.6*clampf(sun.light_energy,0.0,1.0)))
		udara.set_shader_parameter("arah_surya",sun.global_transform.basis.z)
		udara.set_shader_parameter("tebal",0.4*(1.0-fog_mix)*(1.0-rain_mix*0.7)*(1.0-cover*0.4))
		# god ray: paling kuat saat matahari rendah, hilang saat malam, mendung, hujan, kabut
		var naik_surya: float = sun.global_transform.basis.z.y
		var rendah_surya := smoothstep(0.0,0.08,naik_surya)*lerpf(1.0,0.7,smoothstep(0.25,0.7,naik_surya))
		udara.set_shader_parameter("sinar",0.55*rendah_surya*clampf(sun.light_energy,0.0,1.0)*(1.0-cover)*(1.0-fog_mix)*(1.0-rain_mix)
			*(1.0-smoothstep(0.5,0.95,lerpf(a[8],b[8],w)))*(1.0-0.5*mist*morning))  # malam (bulan) dan kabut pagi
	var night := lerpf(a[8],b[8],w)
	var lamps := maxf(night,maxf(rain_mix*0.35,fog_mix*0.5))
	lamp_mat.emission_energy_multiplier = night*2.0+(lamps-night)
	kaca_mat.emission_energy_multiplier = lamp_mat.emission_energy_multiplier
	headlight.light_energy = lamps*7.0; headlight.visible = mesin and lamps > 0.05
	atur_lampu_jalan(lamps)
	var glow := lerpf(a[10],b[10],w)*(1.0-cover*0.4)
	for m in tree_mats(): m.set_shader_parameter("glow",glow)
	grass_mat.set_shader_parameter("glow",glow*0.7)
	rain.emitting = rain_mix > 0.25
	rain.visible = rain.emitting  # Vulkan: sisa tetesan bisa tertinggal di layar
	# tambalan basah hanya saat hujan, dan hanya di aspal dan tanah
	if rain_mix > 0.05 and road_mat.roughness_texture == null:
		basah(road_mat,0.22)
	elif rain_mix <= 0.05 and road_mat.roughness_texture != null:
		road_mat.roughness_texture = null
	road_mat.roughness = lerpf(0.95,0.45 if LowPoly.RATA else 0.22,rain_mix); road_mat.metallic = 0.3*rain_mix
	if _bulat_mat: _bulat_mat.set_shader_parameter("hujan",rain_mix)
	if _bulat_srgb: _bulat_srgb.set_shader_parameter("hujan",rain_mix)
	road_mat.albedo_color = (Color(0.9,0.9,0.9) if LowPoly.RATA else Color.WHITE).lerp(Color(0.65,0.65,0.7),rain_mix)
	ground_mat.set_shader_parameter("basah",rain_mix)
	fireflies.emitting = night > 0.6 and weather != 2
	# mengubah langit memicu hitung ulang pantulan: jangan tiap frame
	sky_t += dt
	var blending := not is_equal_approx(cover,[0.0,0.6,1.0,0.55][weather]) or not is_equal_approx(fog_mix,float(weather == 3)) or not is_equal_approx(rain_mix,float(weather == 2))
	var every := 0.1 if lag > 0.5 else 0.25 if blending else 2.0
	if sky_t < every and not sky_now.is_empty():
		fog_ctl.tint(sky_now[1])
		return
	sky_t = 0.0
	var top := Color(a[4]).lerp(Color(b[4]),w); var horizon := Color(a[5]).lerp(Color(b[5]),w)
	var cloud := horizon.v*0.75
	var overcast := Color(cloud,cloud,cloud*1.06)
	top = top.lerp(overcast,grey); horizon = horizon.lerp(overcast,maxf(grey,fog_mix*0.6))
	sky_now = [top,horizon]
	sky.sky_top_color = top; sky.sky_horizon_color = horizon
	fog_ctl.tint(horizon)
	# awan: tiga warna per jam, kelabu saat mendung, menipis saat berkabut
	var tones: Array[Color] = []
	for k in 3:
		tones.append(Color(a[11+k]).lerp(Color(b[11+k]),w).lerp(overcast*[1.15,0.95,0.75][k],grey))
	sky.paint_clouds(tones[0],tones[1],tones[2],1.0-fog_mix*0.8)
	water_mat.set_shader_parameter("sky_color",horizon)
	for r in get_tree().get_nodes_in_group("river"): r.material_override.set_shader_parameter("sky_color",horizon)

var boats: Array = []

func rock_mesh() -> ArrayMesh:  # batu bersudut
	var a := ball(0.7,1.3).get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in a[Mesh.ARRAY_INDEX]:
		var p := v[i]
		st.set_color(Color.WHITE); st.add_vertex(p*(0.7+hash2(snappedf(p.x,0.01)+p.y*3.0,snappedf(p.z,0.01))*0.6))
	st.generate_normals()
	return st.commit()

func build_detail(plain: Material) -> void:
	var box := BoxMesh.new()
	var flowers := []; var reeds := []; var pads := []
	for i in 1400:  # bunga liar di tepi jalan
		if i%50 == 0 and work_full():
			await get_tree().process_frame
			work_begin()
		var a := hash2(i,31)*TAU
		var p := road_point(a,(6.6+hash2(i,32)*5.0)*(1.0 if i%2 == 0 else -1.0))
		if reserved(p.x,p.z,1.0) or depth_at(p.x,p.z) > -0.3 or road_dist(p.x,p.z) < 6.2: continue
		part(flowers,p,a,Vector3(0,0.15,0),Vector3(0.03,0.3,0.03),"4f7a2c",false)
		part(flowers,p,a,Vector3(0,0.33,0),Vector3(0.14,0.08,0.14),["f4e04d","f08a9b","ffffff","e8622c"][i%4],false)
	for i in 900:  # alang-alang dan teratai di danau
		if i%50 == 0 and work_full():
			await get_tree().process_frame
			work_begin()
		var q := lake_point(hash2(i,41)*TAU,38.0+hash2(i,42)*28.0)
		var y := ground(q.x,q.y)
		if y < -2.1 and i%5 == 0:
			part(pads,Vector3(q.x,-1.94,q.y),i,Vector3.ZERO,Vector3(0.6,0.03,0.6),"4f8a3a",false)
			if i%3 == 0: part(pads,Vector3(q.x,-1.94,q.y),i*2,Vector3(0,0.06,0),Vector3(0.16,0.1,0.16),"f2a0b8",false)  # bunga teratai
		elif y > -2.5 and y < -1.2: part(reeds,Vector3(q.x,y,q.y),i,Vector3(0,0.7,0),Vector3(0.07,1.4+hash2(i,43),0.07),"7d8f3c",false)
	batch(bulat(),bulat_mat(),paku,"clutter",0,32.0)
	batch(bulat(),bulat_mat(),fine,"clutter")
	batch(box,plain,flowers+reeds+pads,"clutter")  # mesh dan material sama: 1 draw call per petak
	var hull := BoxMesh.new(); hull.size = Vector3(1.2,0.35,3.4)
	var bow := PrismMesh.new(); bow.size = Vector3(1.2,0.9,0.35)
	var rim := BoxMesh.new(); rim.size = Vector3(0.12,0.16,3.4)
	var seat := BoxMesh.new(); seat.size = Vector3(1.2,0.08,0.3)
	for i in 7:
		var parts_list := [[hull,Vector3(0,0.1,0),"7a4a2c"],[seat,Vector3(0,0.42,-0.7),"c9a15a"],[seat,Vector3(0,0.42,0.7),"c9a15a"]]
		var paint: String = ["c8382e","e0a82e","4f6fa8"][i%3]
		for x in [-0.6,0.6]: parts_list.append([rim,Vector3(x,0.34,0),paint])
		var mesh := solid_mesh(parts_list)
		var boat := Node3D.new()
		var body_mi := MeshInstance3D.new(); body_mi.mesh = mesh; boat.add_child(body_mi)
		for end in [-1.0,1.0]:
			var tip := MeshInstance3D.new(); tip.mesh = bow; tip.material_override = mat(Color(paint))
			tip.rotation = Vector3(end*PI/2,0,0); tip.position = Vector3(0,0.1,end*2.15); boat.add_child(tip)
		boat.position = Vector3(LAKE.x+(hash2(i,3)-0.5)*100.0,-1.9,LAKE.y+(hash2(i,4)-0.5)*230.0)
		boat.rotation.y = hash2(i,5)*TAU
		add_child(boat); boats.append(boat)

var fine: Array = []  # detail kecil bangunan (satu batch per sektor, hemat draw call)

func house_detail(lamps: Array, p: Vector3, h: float, front: float, warung: bool, i: int) -> void:
	var trim := "efe6d0"; var wood := "5b3b25"
	var q := func(o: Vector3, s: Vector3, c: String): part(fine,p,h,o,s,c)
	q.call(Vector3(0,0.05,0),Vector3(3.75,0.45,5.25),"77736b")  # pondasi
	q.call(Vector3(0,4.2,0),Vector3(0.22,0.14,5.95),"4a2a20")  # bubungan
	for x in [-2.28,2.28]: q.call(Vector3(x,2.72,0),Vector3(0.1,0.16,5.85),trim)  # lisplang
	for x in [-1.76,1.76]:
		for z in [-2.51,2.51]: q.call(Vector3(x,1.35,z),Vector3(0.16,2.7,0.16),wood)  # tiang sudut
		for z in [-1.2,1.2]:
			q.call(Vector3(x*1.025,1.4,z),Vector3(0.04,0.8,0.05),wood)  # kisi jendela
			q.call(Vector3(x*1.025,1.4,z),Vector3(0.04,0.05,0.9),wood)
			for side in [-0.62,0.62]: q.call(Vector3(x*1.02,1.4,z+side),Vector3(0.07,0.88,0.27),"3f6f68")  # daun jendela
	for z in [-2.53,2.53]:  # jendela samping
		q.call(Vector3(0,1.45,z),Vector3(1.15,1.0,0.05),trim)
		part(lamps,p,h,Vector3(0,1.45,z*1.006),Vector3(0.9,0.76,0.05),"ffd27a")
		q.call(Vector3(0,1.45,z*1.018),Vector3(0.05,0.76,0.03),wood)
		q.call(Vector3(0,1.45,z*1.018),Vector3(0.9,0.05,0.03),wood)
	for z in [-0.48,0.48]: q.call(Vector3(front*1.79,0.92,z),Vector3(0.1,1.9,0.1),trim)  # kusen pintu
	q.call(Vector3(front*1.79,1.85,0),Vector3(0.1,0.1,1.06),trim)
	q.call(Vector3(front*1.84,0.9,0.26),Vector3(0.06,0.07,0.12),"d9b24a")  # gagang
	q.call(Vector3(front*2.45,0.08,0),Vector3(1.5,0.2,5.2),"8a7a68")  # lantai teras
	q.call(Vector3(front*3.35,0.0,0),Vector3(0.35,0.16,1.3),"8a7a68")  # anak tangga
	q.call(Vector3(-front*0.8,3.9,1.6),Vector3(0.4,1.0,0.4),"7a4a3a")  # cerobong
	q.call(Vector3(0,4.8,-1.8),Vector3(0.04,1.2,0.04),"333333")  # antena
	for k in 3: q.call(Vector3(0,4.7+k*0.28,-1.8),Vector3(0.7-k*0.15,0.03,0.03),"333333")
	q.call(Vector3(0,0.9,-2.95),Vector3(0.8,1.3,0.7),"3d6fa0")  # tandon air
	if not warung:
		for z in [-1.65,1.65]:
			q.call(Vector3(front*3.0,0.9,z),Vector3(0.07,0.08,1.5),wood)  # pagar teras
			for k in 5: q.call(Vector3(front*3.0,0.55,z-0.7+k*0.35),Vector3(0.06,0.7,0.06),wood)
		for z in [-0.8,0.8]:  # pot tanaman
			q.call(Vector3(front*2.9,0.35,z),Vector3(0.3,0.34,0.3),"b5603a")
			q.call(Vector3(front*2.9,0.68,z),Vector3(0.45,0.38,0.45),"4f8a3a")
		return
	var cat: String = ["c8382e","2f5c8a","333333"][i%3]
	var m := func(y: float, z: float, s: Vector3, c: String): q.call(Vector3(front*1.0,y,z),s,c)
	for z: float in [3.25,4.45]:
		m.call(0.3,z,Vector3(0.14,0.6,0.36),"222222"); m.call(0.3,z,Vector3(0.14,0.36,0.6),"222222")
		m.call(0.3,z,Vector3(0.18,0.14,0.14),"b8bcc0")
		m.call(0.66,z,Vector3(0.2,0.07,0.5),cat)  # spakbor
	m.call(0.36,3.85,Vector3(0.24,0.26,0.5),"55585c")  # mesin
	m.call(0.48,3.85,Vector3(0.14,0.12,1.2),"333333")  # rangka
	m.call(0.65,3.65,Vector3(0.3,0.26,0.5),cat)  # tangki
	m.call(0.68,4.15,Vector3(0.28,0.14,0.62),"1a1a1a")  # jok
	m.call(0.55,4.45,Vector3(0.1,0.22,0.1),"333333")
	m.call(0.62,3.28,Vector3(0.22,0.7,0.09),"8a8e92")  # garpu
	m.call(0.9,3.33,Vector3(0.28,0.22,0.2),cat)
	m.call(1.02,3.33,Vector3(0.72,0.06,0.07),"333333")  # setang
	q.call(Vector3(front*2.95,0.62,-1.2),Vector3(0.45,0.9,2.1),"8a6038")  # meja warung
	for k in 6: q.call(Vector3(front*2.95,1.24,-2.0+k*0.32),Vector3(0.2,0.32,0.2),["d9433a","f0b429","5aa05a"][(i+k)%3])
	teras(p,h,front,2.65,2.42,0.0,5.4,1.9,"c8382e")
	for z in [0.9,1.8]:  # bangku
		q.call(Vector3(front*2.9,0.55,z),Vector3(0.4,0.08,0.4),"6b4a2f")
		q.call(Vector3(front*2.9,0.3,z),Vector3(0.1,0.45,0.1),"4a3320")
	q.call(Vector3(front*2.3,2.62,0),Vector3(0.1,0.45,2.8),"2f5c8a")  # papan nama
	papan(p,h,Vector3(front*2.36,2.62,0),front,2.6,0.4,["WARUNG BU SRI","WARUNG BAROKAH","WARUNG PULANG"][i%3],"2f5c8a","ffffff")
	papan(p,h,Vector3(front*3.19,0.72,-1.2),front,1.1,0.55,"MIE REBUS 8rb\nKOPI 4rb\nES TEH 3rb","2c3a30","f4f4e8")
	papan(p,h,Vector3(front*1.8,1.55,-0.95),front,0.6,0.22,"KASBON BESOK")
	for y: float in [0.3,0.6,0.95]: deret_paku(p,h,front*3.18,y,-2.1,-0.3,0.3)

func ruko(boxes: Array, lamps: Array, p: Vector3, h: float, high: float, k: int) -> void:
	var wall: String = ["d8cdb4","b9794a","8fa9b5","c9a39a"][k]
	var q := func(o: Vector3, s: Vector3, c: String): part(fine,p,h,o,s,c)
	part(boxes,p,h,Vector3(0,high*0.5,0),Vector3(6,high,7),wall)
	part(boxes,p,h,Vector3(0,high+0.2,0),Vector3(6.6,0.4,7.6),"6b3a2c")
	for z in [-3.75,3.75]: q.call(Vector3(0,high+0.65,z),Vector3(6.6,0.5,0.12),wall)  # parapet
	for x in [-3.25,3.25]: q.call(Vector3(x,high+0.65,0),Vector3(0.12,0.5,7.6),wall)
	q.call(Vector3(1.2,high+1.0,1.8),Vector3(1.1,1.2,1.1),"e08a2e")  # tandon
	for z in [-3.45,-1.15,1.15,3.45]: q.call(Vector3(-3.03,high*0.5,z),Vector3(0.14,high,0.18),"efe6d0")  # pilar
	q.call(Vector3(-3.04,1.15,0),Vector3(0.08,2.3,5.8),"6f747a")  # pintu gulung
	for n in 7: q.call(Vector3(-3.1,0.3+n*0.3,0),Vector3(0.04,0.05,5.8),"50555a")
	teras(p,h,-1.0,3.6,2.6,0.0,6.6,1.25,"c8382e")
	q.call(Vector3(-3.12,3.0,0),Vector3(0.12,0.6,5.6),["2f5c8a","8a2f3c","2f6b45","c98a22"][k])  # papan toko
	papan(p,h,Vector3(-3.19,3.0,0),-1.0,4.8,0.5,["TOKO MAJU JAYA","APOTEK SEHAT","TOKO BANGUNAN SUBUR","FOTOKOPI LANCAR"][k],["2f5c8a","8a2f3c","2f6b45","c98a22"][k],"ffffff")
	papan(p,h,Vector3(-3.13,1.45,1.9),-1.0,0.9,0.4,"BUKA\n07.00 - 21.00")
	papan(p,h,Vector3(-3.13,1.45,-1.9),-1.0,1.0,0.3,"DILARANG PARKIR","f0b429")
	for z: float in [-2.85,2.85]:
		for n in 7: kayu(p,h,Vector3(-3.13,0.3+n*0.3,z),Vector3(0.025,0.04,0.04),"cfd3d6")
	for y in range(4,int(high),3):
		for z in [-2.3,0.0,2.3]:
			q.call(Vector3(-3.04,y,z),Vector3(0.08,1.45,1.5),"efe6d0")
			part(lamps,p,h,Vector3(-3.07,y,z),Vector3(0.08,1.25,1.3),"9fc4d8")
			q.call(Vector3(-3.13,y,z),Vector3(0.03,1.25,0.06),"4a3a2c")
			q.call(Vector3(-3.18,y-0.78,z),Vector3(0.28,0.1,1.7),"efe6d0")  # ambang
		q.call(Vector3(-3.7,y-0.85,0),Vector3(1.3,0.12,6.4),"8a8478")  # balkon
		q.call(Vector3(-4.3,y-0.3,0),Vector3(0.06,0.07,6.4),"333333")
		for n in 9: q.call(Vector3(-4.3,y-0.57,-3.1+n*0.77),Vector3(0.05,0.55,0.05),"333333")
		q.call(Vector3(3.2,y-0.3,1.6),Vector3(0.4,0.6,0.9),"d8d8d4")  # AC

func spbu_detail(boxes: Array, lamps: Array, p: Vector3, h: float) -> void:
	var q := func(o: Vector3, s: Vector3, c: String): part(fine,p,h,o,s,c)
	for y in [4.45,4.75]: q.call(Vector3(0,y,0),Vector3(8.12,0.08,10.12),"f4f4ee")
	for z in [-2.0,2.0]:
		q.call(Vector3(0,0.28,z),Vector3(1.4,0.18,1.9),"d8d2c0")
		for x in [-0.32,0.32]:
			part(lamps,p,h,Vector3(x,1.3,z),Vector3(0.04,0.35,0.55),"9fe0c0")
	part(boxes,p,h,Vector3(0,1.5,8.0),Vector3(5,3.0,3.5),"e8e2d0")  # kantor
	part(boxes,p,h,Vector3(0,3.15,8.0),Vector3(5.5,0.3,4.0),"b23a2e")
	q.call(Vector3(0,0.95,6.22),Vector3(0.9,1.9,0.08),"5b3b25")
	for x in [-1.6,1.6]: part(lamps,p,h,Vector3(x,1.6,6.22),Vector3(1.3,1.1,0.08),"9fc4d8")
	q.call(Vector3(3.5,1.8,-7.0),Vector3(0.25,3.6,0.25),"777c80")  # papan harga
	q.call(Vector3(3.5,3.6,-7.0),Vector3(1.8,1.6,0.25),"b23a2e")
	for n in 3: part(lamps,p,h,Vector3(3.5,4.05-n*0.45,-7.0),Vector3(1.4,0.28,0.3),"fff0c0")
	for n in 3: papan(p,h,Vector3(3.5,4.05-n*0.45,-7.17),-1.0,1.35,0.26,["PERTALITE 10.000","PERTAMAX 12.500","SOLAR 6.800"][n],"ffffff")
	for z: float in [-2.0,2.0]:
		for s: float in [-1.0,1.0]:
			papan(p,h,Vector3(s*0.36,1.68,z),s,0.5,0.2,"POMPA %d" % (1 if z < 0 else 2),"b23a2e","ffffff")
			papan(p,h,Vector3(s*0.36,0.36,z),s,0.62,0.22,"DILARANG MEROKOK","f4d64a")

func big_sign(at: Vector3, text: String) -> void:
	sign_at(at,text)
	var l: Label3D = get_child(get_child_count()-1)
	l.visibility_range_end = 220.0; l.pixel_size = 0.014

func build_destinations(plain: Material) -> void:
	var wood := []; var lamps := []; var atapsaung := []
	for n in ZONES.size():
		var zone: Array = ZONES[n]
		var c: Vector2 = zone[1]
		var c3 := Vector3(c.x+9.0,hgt(c.x+9.0,c.y),c.y)
		for x in ([-2.0,2.0] if n == 0 or n == 2 else []):  # gazebo
			for z in [-2.0,2.0]: part(wood,c3,0.0,Vector3(x,1.3,z),Vector3(0.22,2.8,0.22),"6b4a2f")
		if n == 0 or n == 2:
			part(wood,c3,0.0,Vector3(0,0.15,0),Vector3(4.6,0.3,4.6),"8a6038")
			part(wood,c3,0.0,Vector3(0,2.72,0),Vector3(5.0,0.16,5.0),"5b3b25")
			part(atapsaung,c3,0.0,Vector3(0,3.45,0),Vector3(5.6,1.3,5.6),"8a3f2c")
			for sx: float in [-1.0,1.0]: papan(c3,0.0,Vector3(sx*2.53,2.62,0),sx,2.6,0.34,zone[0])
			part(lamps,c3,0.0,Vector3(0,2.5,0),Vector3(0.3,0.35,0.3),"ffc066")
		if n != 0 and n != 2: big_sign(c3+Vector3.UP*4.6,zone[0])
		var line: PackedVector2Array = branches[n]
		var s := line[3]
		sign_at(Vector3(s.x+6.5,hgt(s.x+6.5,s.y)+2.6,s.y),"Ke "+zone[0],true)
	var box := BoxMesh.new()
	batch(bulat(),bulat_mat(),wood); batch(atap(0.22),atap_mat(),atapsaung)
	batch(box,lamp_mat,lamps)

# --- detail bangunan: paku, papan, tulisan. Hanya digambar dari dekat supaya tetap ringan ---
var paku: Array = []

func kayu(p: Vector3, h: float, o: Vector3, s: Vector3, c: String) -> void:
	part(paku,p,h,o,s,c,false)

# papan menghadap sumbu x lokal (sisi = arah hadap), dengan paku di empat sudut dan tulisan
func papan(p: Vector3, h: float, o: Vector3, sisi: float, lebar: float, tinggi: float, teks: String, cat := "e8dcc0", tinta := "2b1d12") -> void:
	kayu(p,h,o,Vector3(0.05,tinggi,lebar),cat)
	for y: float in [-1.0,1.0]:
		for z: float in [-1.0,1.0]:
			kayu(p,h,o+Vector3(sisi*0.032,y*(tinggi*0.5-0.035),z*(lebar*0.5-0.035)),Vector3(0.016,0.026,0.026),"3a3a3c")
	var l := Label3D.new(); l.text = teks; l.font_size = 48; l.outline_size = 0
	var baris := teks.split("\n")
	var panjang := 1
	for b in baris: panjang = maxi(panjang,b.length())
	l.pixel_size = minf(tinggi*0.8/(baris.size()*62.0),lebar*0.88/(panjang*27.0))
	l.modulate = Color(tinta); l.position = p+Basis(Vector3.UP,h)*(o+Vector3(sisi*0.034,0,0))
	l.rotation.y = h+sisi*PI/2.0; l.visibility_range_end = 30.0
	add_child(l)

func deret_paku(p: Vector3, h: float, x: float, y: float, z0: float, z1: float, jarak := 0.35) -> void:
	for n in int((z1-z0)/jarak)+1:
		kayu(p,h,Vector3(x,y,z0+n*jarak),Vector3(0.022,0.026,0.026),"2e2e30")

func detail_rumah(p: Vector3, h: float, front: float, i: int, base: float, top: float, door_z: float, cz: float, long: float) -> void:
	var x := front*1.775
	for y: float in [base+0.14,top-0.16]:  # balok dinding berpaku
		kayu(p,h,Vector3(front*1.77,y,cz),Vector3(0.05,0.11,long),"6b4a2f")
		deret_paku(p,h,front*1.805,y,cz-long*0.5+0.12,cz+long*0.5-0.12)
	for k in 3: kayu(p,h,Vector3(front*1.855,base+0.9,door_z-0.2+k*0.2),Vector3(0.012,1.7,0.014),"2a1a10")  # alur papan pintu
	for y: float in [0.25,0.9,1.55]:
		kayu(p,h,Vector3(front*1.86,base+y,door_z-0.34),Vector3(0.02,0.14,0.07),"7a7a7e")  # engsel
		deret_paku(p,h,front*1.866,base+y,door_z-0.2,door_z+0.3,0.2)
	kayu(p,h,Vector3(front*1.88,base+0.95,door_z+0.28),Vector3(0.05,0.05,0.11),"d9b24a")  # gagang
	papan(p,h,Vector3(x,base+1.62,door_z+0.66),front,0.34,0.2,"No. %d" % (i+1),"1f4f86","ffffff")
	papan(p,h,Vector3(x,base+1.36,door_z+0.66),front,0.42,0.16,["RT 02 / RW 05","ADA ANJING GALAK","TERIMA JAHITAN","JUAL ES BATU"][i%4])
	papan(p,h,Vector3(x,base+1.2,door_z-0.68),front,0.3,0.34,"PLN\n900 VA","d8d8d4")
	kayu(p,h,Vector3(x,base+1.9,door_z-0.68),Vector3(0.025,1.05,0.025),"222222")  # kabel
	kayu(p,h,Vector3(x+front*0.03,base+1.95,door_z+0.66),Vector3(0.12,0.2,0.3),"b23a2e")  # kotak surat
	kayu(p,h,Vector3(x+front*0.095,base+1.99,door_z+0.66),Vector3(0.012,0.02,0.2),"1a1a1a")
	for z: float in [cz-long*0.5+0.06,cz+long*0.5-0.06]:  # pipa talang dan klemnya
		kayu(p,h,Vector3(x,(base+top)*0.5,z),Vector3(0.07,top-base,0.07),"6f747a")
		for n in 3: kayu(p,h,Vector3(x,base+0.45+n*0.9,z),Vector3(0.09,0.04,0.1),"3a3a3c")

# rangka rumah: kasau, reng/genteng, kusen jendela, balok teras, umpak
func rangka(p: Vector3, h: float, front: float, base: float, top: float, rise: float, cz: float, long: float, layout: Array, pelana: bool, atap: String) -> void:
	var warna := Color(atap)
	for n in int((long+0.6)/0.45)+1:
		var z := cz-(long+0.6)*0.5+n*0.45
		for x: float in [-2.2,2.2]: kayu(p,h,Vector3(x*0.91,top-0.04,z),Vector3(0.6,0.09,0.07),"5b3b25")
	for z: float in layout:
		for x: float in [-1.8,1.8]:
			var o := Vector3(x,base+1.45,cz+z*long/5.0)
			for dy: float in [-0.5,0.5]: kayu(p,h,o+Vector3(0,dy,0),Vector3(0.09,0.08,0.96),"6b4a2f")
			for dz: float in [-0.44,0.44]: kayu(p,h,o+Vector3(0,0,dz),Vector3(0.09,0.96,0.08),"6b4a2f")
			for dz: float in [-0.16,0.16]: kayu(p,h,o+Vector3(0,0,dz),Vector3(0.05,0.8,0.025),"5b3b25")
	for z: float in [cz-long*0.5,cz+long*0.5]:
		for y: float in [base+0.06,top-0.06]: kayu(p,h,Vector3(0,y,z),Vector3(3.6,0.12,0.08),"6b4a2f")
		for x: float in [-1.75,-0.6,0.6,1.75]:
			kayu(p,h,Vector3(x,(base+top)*0.5,z),Vector3(0.09,top-base,0.06),"6b4a2f")
	for z: float in [-2.4,2.4]:
		kayu(p,h,Vector3(front*3.1,base+0.1,z),Vector3(0.22,0.16,0.22),"8a857c")
		for k in 4: kayu(p,h,Vector3(front*(3.02-k*0.07),base+1.9+k*0.08,z),Vector3(0.08,0.09,0.07),"6b4a2f")
	kayu(p,h,Vector3(front*3.1,base+2.2,0),Vector3(0.09,0.12,4.9),"5b3b25")

# kotak bersudut tumpul: radiusnya tetap dalam meter berapa pun ukuran bendanya,
# jadi tiang dan pipa tipis jadi bulat, dinding lebar cuma tepinya yang halus
var _bulat: ArrayMesh
var _bulat_mat: ShaderMaterial

func bulat() -> ArrayMesh:
	if _bulat: return _bulat
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(v: Array):  # v: [sudut, arah normal]
		var pos := []
		for e in v: pos.append(e[0]*0.25+e[1]*0.25)
		if (pos[1]-pos[0]).cross(pos[2]-pos[0]).dot(pos[0]+pos[1]+pos[2]) > 0.0:
			v = [v[0],v[2],v[1]]; pos = [pos[0],pos[2],pos[1]]
		for k in 3: st.set_normal(v[k][1]); st.add_vertex(pos[k])
	var quad4 := func(v: Array): tri.call([v[0],v[1],v[2]]); tri.call([v[0],v[2],v[3]])
	var sumbu := [Vector3.RIGHT,Vector3.UP,Vector3.BACK]
	for d in 3:
		var u: Vector3 = sumbu[(d+1)%3]; var w: Vector3 = sumbu[(d+2)%3]; var n: Vector3 = sumbu[d]
		for a: float in [-1.0,1.0]:
			var f := []  # sisi datar
			for c: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]: f.append([n*a+u*c.x+w*c.y,n*a])
			quad4.call(f)
			for b: float in [-1.0,1.0]:  # tepi yang sejajar sumbu w
				var c0: Vector3 = n*a+u*b-w; var c1: Vector3 = n*a+u*b+w
				quad4.call([[c0,n*a],[c1,n*a],[c1,u*b],[c0,u*b]])
	for x: float in [-1.0,1.0]:
		for y: float in [-1.0,1.0]:
			for z: float in [-1.0,1.0]:
				var c := Vector3(x,y,z)
				tri.call([[c,Vector3(x,0,0)],[c,Vector3(0,y,0)],[c,Vector3(0,0,z)]])
	_bulat = st.commit()
	return _bulat

var _bulat_srgb: ShaderMaterial
func bulat_mat(srgb := false) -> ShaderMaterial:
	if _bulat_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
uniform bool srgb; uniform float hujan = 0.0; varying vec3 lp; varying flat vec3 sz;
void vertex(){
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	float r = min(0.06,0.45*min(s.x,min(s.y,s.z)));
	vec3 c = sign(VERTEX-NORMAL*0.25);
	VERTEX = (c*(s*0.5-r)+NORMAL*r)/s;
	sz = s; lp = VERTEX*s + vec3(fract(dot(MODEL_MATRIX[3].xyz,vec3(0.37,0.71,0.53)))*17.0);
}
float h(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float vn(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	vec3 c = COLOR.rgb;
	vec3 ax = (sz.x >= sz.y && sz.x >= sz.z) ? vec3(1,0,0) : (sz.z >= sz.y ? vec3(0,0,1) : vec3(0,1,0));  // serat ikut sisi terpanjang
	float u = dot(lp,ax); float v = dot(lp,vec3(1.0)-ax);
	float t = (vn(vec2(u,v)*14.0)-0.5)*0.14;  // cat dan kain
	if (c.r > c.g*1.12 && c.g > c.b*1.1 && c.r < 0.75) {  // kayu: serat dan sambungan papan
		t = (vn(vec2(u*1.6,v*38.0))-0.5)*0.45+(vn(vec2(u*5.0,v*11.0))-0.5)*0.22-step(fract(v/0.2),0.05)*0.3;
	} else if (max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b)) < 0.08 && c.r < 0.75) {  // batu, semen, besi
		t = (vn(vec2(u,v)*23.0)-0.5)*0.32+(vn(vec2(u,v)*3.0)-0.5)*0.22;
	}
	c *= 1.0+t*0.2*(1.0-smoothstep(14.0,45.0,length(VERTEX)));
	vec2 b = lp.xz+lp.y*0.3;
	float lembap = 0.0;
	if (hujan > 0.01) lembap = hujan*smoothstep(0.56-0.3*hujan,0.72-0.3*hujan,vn(b*1.6)*0.7+vn(b*5.0)*0.3);  // basah hanya saat hujan
	c *= 1.0-0.2*lembap;
	if (srgb && !OUTPUT_IS_SRGB) c = pow(c,vec3(2.2));
	ALBEDO = c; ROUGHNESS = mix(0.92,0.18,lembap);
}"""
		_bulat_mat = ShaderMaterial.new(); _bulat_mat.shader = sh
	if not srgb: return _bulat_mat
	if _bulat_srgb == null:  # dulu satu salinan per pemanggilan: shader dikompilasi ulang tiap kali
		_bulat_srgb = _bulat_mat.duplicate(); _bulat_srgb.set_shader_parameter("srgb",true)
	return _bulat_srgb

# tabung halus mengikuti lengkung tiga titik (koordinat lokal bangunan)
func tabung(titik: Array, p: Vector3, h: float, jari: float, warna: String) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cincin := []
	for i in 21:
		var t := i/20.0
		var a: Vector3 = titik[0]; var b: Vector3 = titik[1]; var c: Vector3 = titik[2]
		var pos := a.lerp(b,t).lerp(b.lerp(c,t),t)
		var arah := (b-a).lerp(c-b,t).normalized()
		var u := arah.cross(Vector3.BACK).normalized(); var w := arah.cross(u)
		var ring := []
		for k in 9: ring.append([pos,u*cos(k*TAU/8.0)+w*sin(k*TAU/8.0)])
		cincin.append(ring)
	for i in 20:
		for k in 8:
			for e: Array in [cincin[i][k],cincin[i+1][k],cincin[i+1][k+1],cincin[i][k],cincin[i+1][k+1],cincin[i][k+1]]:
				st.set_normal(e[1]); st.add_vertex(e[0]+e[1]*jari)
	var m := StandardMaterial3D.new(); m.albedo_color = Color(warna); m.roughness = 0.5; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var o := MeshInstance3D.new(); o.mesh = st.commit(); o.material_override = m
	o.position = p; o.rotation.y = h; o.visibility_range_end = 35.0
	add_child(o)

var teras_list: Array = []

func teras(p: Vector3, h: float, front: float, x: float, y: float, z: float, lebar: float, dalam: float, warna: String) -> void:
	part(teras_list,p,h+(0.0 if front > 0 else PI),Vector3(x,y,z*front),Vector3(dalam,0.45,lebar),warna,false)

var _genteng: ImageTexture
# tekstur genteng dibuat di kode: baris bertumpuk, sambungan selang-seling
func genteng() -> ImageTexture:
	if _genteng == null:
		var img := Image.create(64,64,false,Image.FORMAT_RGB8)
		for y in 64:
			for x in 64:
				var baris := y/16
				var k := 0.82+0.18*float(y%16)/15.0+(hash2(x/8+baris*11,baris)-0.5)*0.16
				if y%16 < 2 or (x+(baris%2)*4)%8 == 0: k *= 0.68
				img.set_pixel(x,y,Color(k,k,k))
		img.generate_mipmaps()
		_genteng = ImageTexture.create_from_image(img)
	return _genteng

func atap_mat(srgb := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.9; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_is_srgb = srgb
	if LowPoly.RATA: m.albedo_color = Color(0.86,0.86,0.86)  # rata-rata terang tekstur genteng
	else:
		m.albedo_texture = genteng()
		m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE*1.1
	basah(m,0.35)
	return m

func segi(st: SurfaceTool, v: Array, terang: float) -> void:
	for k in [0,1,2,0,2,3]:
		st.set_color(Color(terang,terang,terang)); st.add_vertex(v[k])

# atap satu badan: baris genteng menyatu di permukaannya, plus bubungan dan alas.
# bubungan 0.5 = pelana, kurang dari itu = limasan
func atap(bubungan: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	var r := func(u: float, naik: float) -> Array:
		var x := 0.5*(1.0-u); var z := lerpf(0.5,bubungan,u); var y := u-0.5+naik
		return [Vector3(-x,y,-z),Vector3(x,y,-z),Vector3(x,y,z),Vector3(-x,y,z)]
	for k in 9:
		var bawah: Array = r.call(k/9.0,0.045); var atas: Array = r.call((k+1)/9.0,0.0); var dasar: Array = r.call(k/9.0,0.0)
		for s: int in ([1,3] if bubungan >= 0.5 else [0,1,2,3]):
			var j := (s+1)%4
			segi(st,[bawah[s],bawah[j],atas[j],atas[s]],1.0 if k%2 == 0 else 0.9)
			segi(st,[dasar[s],dasar[j],bawah[j],bawah[s]],0.6)
	segi(st,r.call(0.0,0.0),0.5)
	for x: float in [-0.035,0.035]:
		segi(st,[Vector3(x,0.47,-bubungan),Vector3(0,0.56,-bubungan),Vector3(0,0.56,bubungan),Vector3(x,0.47,bubungan)],0.7)
	st.generate_normals()
	return st.commit()

# atap teras: tinggi di dinding, turun ke tiang
func miring() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	var t := Vector3(0,0.24,0)
	for k in 6:
		var u := k/6.0; var v := (k+1)/6.0
		var a := Vector3(u-0.5,0.5-u,-0.5); var b := Vector3(v-0.5,0.5-v,-0.5); var w := Vector3(0,0,1)
		segi(st,[a,a+w,b+w,b],1.0 if k%2 == 0 else 0.88)
		segi(st,[a-t,a-t+w,b-t+w,b-t],0.6)
		for e: Vector3 in [Vector3.ZERO,w]: segi(st,[a+e,b+e,b+e-t,a+e-t],0.75)
	segi(st,[Vector3(0.5,-0.5,-0.5),Vector3(0.5,-0.5,0.5),Vector3(0.5,-0.74,0.5),Vector3(0.5,-0.74,-0.5)],0.7)
	st.generate_normals()
	return st.commit()
