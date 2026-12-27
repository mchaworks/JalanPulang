extends "res://scripts/terrain_math.gd"

const Angin := preload("res://scripts/env/angin.gd")
const LowPoly := preload("res://scripts/env/lowpoly.gd")
const Merge := preload("res://scripts/perf/mesh_merge.gd")
const WarnaMedan := preload("res://scripts/env/warna_medan.gd")

# Material dibagi bersama, bukan dibuat baru tiap benda: 1 material = 1 state GPU,
# dan material baru memaksa shader dikompilasi ulang di HP.
var _mat_cache := {}
func mat(c: Color, vc := false) -> StandardMaterial3D:
	var key := "%s|%s" % [c.to_html(),vc]
	var m: StandardMaterial3D = _mat_cache.get(key)
	if m: return m
	m = StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.95
	m.vertex_color_use_as_albedo = vc; m.vertex_color_is_srgb = vc; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache[key] = m
	return m

func inst(mesh: Mesh, m: Material, shadow := false) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = m
	o.cast_shadow = 1 if shadow else 0
	add_child(o); return o

func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v in [a,b,c,b,d,c]:
		st.set_color(col); st.add_vertex(v)

# Data chunk dihitung murni (tanpa node) supaya aman dikerjakan di thread lain.
func chunk_data(cx: int, cz: int) -> Dictionary:
	var h := PackedFloat32Array(); h.resize(33*33)
	var x0 := -1350.0+cx*225; var z0 := -1350.0+cz*225
	if native != null and cz < 10:
		h = native.chunk_heights(x0,z0)
		for i in 33:
			for j in 33: h[i*33+j] += erosi_delta(x0+(i-1)*7.5,z0+(j-1)*7.5)
	else:
		for i in 33:
			for j in 33: h[i*33+j] = hgt_raw(x0+(i-1)*7.5,z0+(j-1)*7.5)
	var near := chunk_arrays(h,x0,z0,1,6.0)
	if LowPoly.AKTIF: WarnaMedan.warnai(near,31,6.0)
	if not KLIPMAP:
		var far := chunk_arrays(h,x0,z0,2,10.0)
		if LowPoly.AKTIF: WarnaMedan.warnai(far,16,10.0)
		return {"near":near,"far":far,"occ":penghalang(h,x0,z0)}
	return {"cx":cx,"cz":cz,"tinggi":tinggi_klipmap(h,near,x0,z0),"warna":near[Mesh.ARRAY_COLOR],"occ":penghalang(h,x0,z0)}

# Tiga tinggi per titik: R = sama dengan tabrakan; G dan B diturunkan di dekat jalan supaya
# petak besar di kejauhan tidak menembus aspal.
func tinggi_klipmap(h: PackedFloat32Array, near: Array, x0: float, z0: float) -> PackedFloat32Array:
	var v: PackedVector3Array = near[Mesh.ARRAY_VERTEX]
	var out := PackedFloat32Array(); out.resize(31*31*3)
	for i in 31:
		for j in 31:
			var k := i*31+j
			var y := h[(i+1)*33+j+1]
			var d := road_dist(x0+i*7.5,z0+j*7.5)
			var rendah := y
			if d < 50.0:
				for a in 3:
					for b in 3: rendah = minf(rendah,h[(i+a)*33+j+b])
				rendah -= 1.0
			out[k*3] = v[k].y; out[k*3+1] = y-1.0 if d < 22.0 else y; out[k*3+2] = rendah
	return out

# Penghalang untuk occlusion culling: medan kasar (22,5 m) yang selalu di BAWAH tanah asli
# (tinggi terendah di sekitarnya dikurangi 0,6 m), supaya tidak ada yang hilang padahal terlihat.
const OKLUSI := true  # false = matikan, untuk membandingkan
func penghalang(h: PackedFloat32Array, x0: float, z0: float) -> Array:
	var v := PackedVector3Array(); var idx := PackedInt32Array()
	for i in 11:
		for j in 11:
			var low := INF
			for a in range(maxi(0,i*3-2),mini(33,i*3+5)):
				for b in range(maxi(0,j*3-2),mini(33,j*3+5)): low = minf(low,h[a*33+b])
			v.append(Vector3(x0+i*22.5,low-0.6,z0+j*22.5))
	for i in 10:
		for j in 10:
			var a := i*11+j; var b := a+11
			idx.append_array(PackedInt32Array([a,b,a+1,b,b+1,a+1]))
	return [v,idx]

func chunk_arrays(h: PackedFloat32Array, x0: float, z0: float, s: int, drop: float) -> Array:
	if native != null and z0 < 900.0:
		var m: Array = native.chunk_arrays(h,x0,z0,s,drop)
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = m[0]; a[Mesh.ARRAY_NORMAL] = m[1]; a[Mesh.ARRAY_COLOR] = m[2]; a[Mesh.ARRAY_INDEX] = m[3]
		return a
	var n := 30/s+1
	var v := PackedVector3Array(); var nm := PackedVector3Array(); var col := PackedColorArray(); var idx := PackedInt32Array()
	for i in n:
		for j in n:
			var gi := i*s+1; var gj := j*s+1
			var x := x0+i*s*7.5; var z := z0+j*s*7.5; var y := h[gi*33+gj]
			var normal := Vector3(h[(gi-1)*33+gj]-h[(gi+1)*33+gj],15.0,h[gi*33+gj-1]-h[gi*33+gj+1]).normalized()
			var c := Color("5d7370") if y > 140 else Color("49664a") if y > 65 else Color("4c6136") if forest(x,z) else Color("71893c")
			if y < 65 and normal.y < 0.86: c = c.lerp(Color("72543d"),clampf((0.86-normal.y)*5.0,0.0,0.85))  # lereng bertanah
			elif y < 65 and noise(x/55+3,z/55) > 0.66: c = c.lerp(Color("b4a16b"),0.5)  # rumput kering
			if y < 65 and road_dist(x,z) < 11: c = c.lerp(Color("8a7350"),0.55)  # bahu jalan tanah
			elif y < 65 and Vector2(x,z).distance_to(ZONES[3][1]) < 140: c = Color("8ba63a")
			elif y < 65 and not forest(x,z) and noise(x/120+9,z/120+4) > 0.55: c = c.lerp(Color("7f9a3c"),0.7)
			if y < 2 and lake_d(Vector2(x,z)) < 80: c = Color("5f7a36") if y > -0.5 else Color("6e5638") if y > -1.2 else Color("b4a16b").lerp(Color("5f7a36"),smoothstep(0.55,0.35,noise(x/18,z/18))) if y > -1.8 else Color("7d6c48") if y > -2.4 else Color("514438")  # rumput, pasir, dasar
			if at_sea(x,z,20.0): c = Color("e8d5a4")  # pantai
			if s == 1 and road_dist(x,z) < 12: y -= 0.12  # tanah tidak menembus aspal (0.4 membuat benda terlihat melayang)
			# versi jauh diturunkan dekat jalan supaya tidak menembus aspal
			if s > 1 and road_dist(x,z) < 22: y -= 1.0
			if z > 1150.0 and absf(x) <= 450.0: c = Sumbar.color(self,x,z,y,1.0-normal.y)
			v.append(Vector3(x,y,z)); nm.append(normal); col.append(c.darkened(noise(x/11,z/11)*0.16))
	for i in n-1:
		for j in n-1:
			var a := i*n+j; var b := a+n
			idx.append_array(PackedInt32Array([a,b,a+1,b,b+1,a+1]))
	# rok tepi menutup celah antar tingkat detail
	for e in 4:
		for k in n-1:
			var p := k if e == 0 else (n-1)*n+k if e == 1 else k*n if e == 2 else k*n+n-1
			var q := p+(1 if e < 2 else n)
			var base := v.size()
			for o in [p,q]:
				v.append(v[o]+Vector3.DOWN*drop); nm.append(nm[o]); col.append(col[o])
			idx.append_array(PackedInt32Array([p,q,base,q,base+1,base]))
	var out := []; out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v; out[Mesh.ARRAY_NORMAL] = nm; out[Mesh.ARRAY_COLOR] = col; out[Mesh.ARRAY_INDEX] = idx
	return out

const KLIPMAP := true  # false = mesh per chunk seperti dulu
const Klipmap := preload("res://scripts/env/klipmap.gd")
var klipmap: Node3D

func commit_chunk(d: Dictionary) -> void:
	if OKLUSI:
		var oc := ArrayOccluder3D.new(); oc.set_arrays(d["occ"][0],d["occ"][1])
		var oi := OccluderInstance3D.new(); oi.occluder = oc; add_child(oi)
	if KLIPMAP:
		klipmap.isi(d["cx"],d["cz"],d["tinggi"],d["warna"])
		return
	for key in ["near","far"]:
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,d[key])
		var o := inst(m,ground_mat)
		if key == "near": o.visibility_range_end = terrain_lod
		else: o.visibility_range_begin = terrain_lod
		o.add_to_group("terrain_"+key)

func build_chunk(cx: int, cz: int) -> void:
	var c := Vector2i(cx,cz)
	if jadi.has(c): return
	_kunci.lock(); var d := chunk_data(cx,cz); _kunci.unlock()
	if d.is_empty():
		_catat_gagal(c); return
	commit_chunk(d); jadi[c] = true

const DARURAT := true  # petak di bawah pemain belum ada: bangun sekarang. false = tidak pernah menunggu
const THREAD_MEDAN := true  # false = medan dibuat di thread utama (tersendat); untuk memastikan crash karena thread
var _kunci := Mutex.new()  # job medan dan job rumput tidak memanggil fungsi medan bersamaan
var jadi := {}  # petak yang benar-benar sudah di-commit
var gagal := {}  # petak -> berapa kali gagal
var job_c := Vector2i(-99,-99)  # petak yang sedang dikerjakan thread
var job_us := 0  # ditulis thread, dibaca hanya setelah tugas selesai
var stat_job_ms := 0.0; var stat_job_total_ms := 0.0; var stat_commit_ms := 0.0; var stat_commit := 0; var stat_bawah := 0
var darurat_n := 0; var darurat_ms_max := 0.0; var darurat_ms_total := 0.0  # sejak game mulai

func _chunk_job(c: Vector2i) -> void:
	_kunci.lock()
	var mulai := Time.get_ticks_usec()
	terrain_data = chunk_data(c.x,c.y)
	job_us = Time.get_ticks_usec()-mulai
	_kunci.unlock()

func _petak_ada(c: Vector2i) -> bool:  # sama dengan daftar di build_terrain
	return (c.x >= 0 and c.x < 12 and c.y >= 0 and c.y < 12) or (c.x >= 4 and c.x < 8 and c.y >= 12 and c.y < 16)

func _catat_gagal(c: Vector2i) -> void:
	gagal[c] = int(gagal.get(c,0))+1
	if gagal[c] >= 2: push_error("Petak medan gagal dua kali: %s" % c)
	elif not chunk_queue.has(c): chunk_queue.append(c)

func terrain_step() -> void:
	if klipmap: klipmap.ikuti(cam.global_position,chunk_queue.is_empty() and terrain_task < 0)
	var at: Vector3 = ppos if foot else pos
	var kini := Vector2(at.x,at.z)
	var bawah := Vector2i(floori((at.x+1350.0)/225.0),floori((at.z+1350.0)/225.0))
	# diperiksa tiap frame, juga kalau antrean kosong (teleport, respawn, petak hilang dari antrean)
	if _petak_ada(bawah) and not jadi.has(bawah) and int(gagal.get(bawah,0)) < 2:
		stat_bawah += 1
		if DARURAT:
			_bangun_darurat(bawah); return
	if terrain_task >= 0:
		if not WorkerThreadPool.is_task_completed(terrain_task): return
		_terima_job()
	if chunk_queue.is_empty(): return
	# prioritas: petak yang diinjak, lalu yang dekat lintasan 6 detik ke depan
	var depan := kini+(Vector2.ZERO if foot else vel*6.0)
	var mata := Vector2(cam.global_position.x,cam.global_position.z)
	var best := 0; var skor := INF
	for i in chunk_queue.size():
		var c: Vector2i = chunk_queue[i]
		var tengah := Vector2(-1237.5+c.x*225,-1237.5+c.y*225)
		var nilai := tengah.distance_to(Geometry2D.get_closest_point_to_segment(tengah,kini,depan))
		nilai += 0.25*tengah.distance_to(kini)+0.1*tengah.distance_to(mata)
		if c == bawah: nilai = -1.0
		if nilai < skor: skor = nilai; best = i
	var next: Vector2i = chunk_queue[best]; chunk_queue.remove_at(best)
	if jadi.has(next): return
	if not THREAD_MEDAN:
		build_chunk(next.x,next.y); return
	job_c = next; terrain_data = {}
	terrain_task = WorkerThreadPool.add_task(_chunk_job.bind(next))

# hanya dipanggil bila thread sudah selesai atau boleh ditunggu
func _terima_job() -> void:
	WorkerThreadPool.wait_for_task_completion(terrain_task); terrain_task = -1
	if terrain_data.is_empty():
		_catat_gagal(job_c); return
	if jadi.has(job_c): return
	var mulai := Time.get_ticks_usec()
	commit_chunk(terrain_data); jadi[job_c] = true
	stat_commit_ms = maxf(stat_commit_ms,(Time.get_ticks_usec()-mulai)/1000.0)
	stat_job_ms = maxf(stat_job_ms,job_us/1000.0); stat_job_total_ms += job_us/1000.0; stat_commit += 1

# job yang sedang jalan diselesaikan dulu (mungkin petak itu sendiri), baru bangun bila masih perlu
func _bangun_darurat(c: Vector2i) -> void:
	var mulai := Time.get_ticks_usec()
	if terrain_task >= 0: _terima_job()
	if not jadi.has(c):
		chunk_queue.erase(c); build_chunk(c.x,c.y)
	if klipmap: klipmap.ikuti(cam.global_position,true)
	var ms := (Time.get_ticks_usec()-mulai)/1000.0
	darurat_n += 1; darurat_ms_total += ms; darurat_ms_max = maxf(darurat_ms_max,ms)
	print("PERF darurat petak=%s waktu=%.0fms ke=%d" % [c,ms,darurat_n])

func _exit_tree() -> void:
	if terrain_task >= 0: WorkerThreadPool.wait_for_task_completion(terrain_task)
	if grass_task >= 0: WorkerThreadPool.wait_for_task_completion(grass_task)

func chunk_dist(c: Vector2i) -> float:
	return Vector2(-1237.5+c.x*225,-1237.5+c.y*225).distance_to(Vector2(ppos.x,ppos.z))

# chunk dekat spawn dibuat langsung, sisanya dicicil dari yang terdekat
func build_terrain() -> void:
	for cx in 12:
		for cz in 12:
			chunk_queue.append(Vector2i(cx,cz))
	for cx in range(4,8):  # perluasan utara
		for cz in range(12,16): chunk_queue.append(Vector2i(cx,cz))
	chunk_queue.sort_custom(func(a, b): return chunk_dist(a) < chunk_dist(b))
	while not chunk_queue.is_empty() and chunk_dist(chunk_queue[0]) < 230:
		var c: Vector2i = chunk_queue.pop_front()
		build_chunk(c.x,c.y)

func solid_mesh(parts: Array) -> ArrayMesh:  # banyak bentuk -> 1 surface, 1 draw call
	var b := Merge.bucket()
	for p in parts: Merge.append(b,p[0].get_mesh_arrays(),Transform3D(Basis(),p[1]),Color(p[2]))
	return Merge.commit([b])

func cylinder(top: float, bottom: float, height: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = top; c.bottom_radius = bottom; c.height = height
	c.radial_segments = seg; c.rings = 1
	return c

func ball(r: float, h: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = h; s.radial_segments = 10; s.rings = 5
	return s

func tree_cone() -> ArrayMesh:
	return solid_mesh([[cylinder(0.2,0.3,3.4,5),Vector3(0,1.7,0),"4f3a2a"],[cylinder(0,2.5,3.6),Vector3(0,4.4,0),"233f2d"],
		[cylinder(0,2.0,3.2),Vector3(0,6.2,0),"2d5038"],[cylinder(0,1.4,2.8),Vector3(0,7.8,0),"3a6142"],[cylinder(0,0.8,1.8),Vector3(0,9.2,0),"477048"]])

func tree_round() -> ArrayMesh:
	return solid_mesh([[cylinder(0.2,0.35,3.4,5),Vector3(0,1.7,0),"5a4330"],[ball(2.1,3.4),Vector3(0,4.6,0),"44602d"],
		[ball(1.4,2.4),Vector3(1.2,5.6,0.4),"5a7a36"],[ball(1.2,2.0),Vector3(-1.2,5.1,-0.6),"4d6b32"],[ball(1.1,1.8),Vector3(0.2,6.4,-0.8),"688a3c"],[ball(1.0,1.6),Vector3(-0.3,5.0,1.4),"55743a"]])

func tree_palm() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		var d := Vector3(cos(k*TAU/7),0,sin(k*TAU/7)); var side := Vector3(-d.z,0,d.x)*0.55
		for v in [Vector3(0,6,0),d*1.5+side+Vector3(0,6.3,0),d*3.2+Vector3(0,5.0,0),Vector3(0,6,0),d*3.2+Vector3(0,5.0,0),d*1.5-side+Vector3(0,6.3,0)]:
			st.set_normal(Vector3.UP); st.add_vertex(v)
	var b := Merge.bucket()
	Merge.append(b,cylinder(0.14,0.28,6,5).get_mesh_arrays(),Transform3D(Basis(),Vector3(0,3,0)),Color("7a6247"))
	Merge.append(b,st.commit_to_arrays(),Transform3D(),Color("3f7a34"))
	for k in 3: Merge.append(b,ball(0.24,0.45).get_mesh_arrays(),Transform3D(Basis(),Vector3(cos(k*2.1)*0.28,5.75,sin(k*2.1)*0.28)),Color("6b4a22"))
	return Merge.commit([b])

var kinds: Array = []

func build_world() -> void:
	get_viewport().use_occlusion_culling = OKLUSI
	work_begin()
	build_branches()
	ground_mat = preload("res://scripts/env/tanah.gd").material()
	if erosi.size() != EROSI_NX*EROSI_NZ*2: push_error("data/erosi.bin hilang atau rusak")
	road_mat = mat(Color.WHITE,true)
	grain(road_mat,0.35,0.8)
	build_road()
	preload("res://scripts/world/nostalgia.gd").build(self)
	build_lake()
	if KLIPMAP:
		klipmap = Klipmap.new(); add_child(klipmap); klipmap.pasang(ground_mat)
	build_terrain()
	if klipmap: klipmap.ikuti(Vector3(ppos.x,0,ppos.z),true)
	build_grass()
	build_vegetation()

# semua jalan sebagai garis tengah 2D: dipakai untuk mesh jalan dan minimap
func road_net() -> Array:
	if not road_paths.is_empty(): return road_paths
	var inner := PackedVector2Array(); var outer := PackedVector2Array()
	for i in 961:
		var a := (i%960)*TAU/960.0
		inner.append(Vector2(cos(a),sin(a))*rr(a))
		outer.append(Vector2(cos(a),sin(a))*r2(a))
	road_paths.append(inner); road_paths.append(outer)
	for s in SPOKES:
		var line := PackedVector2Array()
		for i in 41: line.append(Vector2(cos(s),sin(s))*lerpf(rr(s),r2(s),i/40.0))
		road_paths.append(line)
	var shore := PackedVector2Array()
	for i in 241: shore.append(lake_point((i%240)*TAU/240.0,LAKE_ROAD))
	road_paths.append(shore)
	build_branches()
	road_paths.append_array(branches)
	return road_paths

var road_y := {}  # tinggi titik aspal yang sudah dihitung (satu titik dipakai banyak segitiga)

func road_v(q: Vector2, lift := 0.0) -> Vector3:
	var key := Vector2i(roundi(q.x*50.0),roundi(q.y*50.0))
	var y: Variant = road_y.get(key)
	if y == null:
		y = road_info(q.x,q.y).y
		road_y[key] = y
	return Vector3(q.x,float(y)+0.14+lift,q.y)

# arah samping rata-rata dua ruas, supaya tikungan tidak bercelah
func side_at(p: PackedVector2Array, i: int) -> Vector2:
	var last := p.size()-1
	var closed := p[0].distance_to(p[last]) < 0.1
	var a := p[i-1] if i > 0 else p[last-1] if closed else p[0]
	var b := p[i+1] if i < last else p[1] if closed else p[last]
	var d := (b-a).normalized()
	return Vector2(-d.y,d.x)

# 0 aspal baru, 1 aspal lama, 2 tambalan, 3 retak, 4 beton, 5 tanah, 6 jalan desa (basah diatur cuaca)
const HALF := [5.6,5.4,5.2,5.0,4.6,3.4,4.8]
const SURFACE := ["45474f","68665f","57574f","5e5d59","9a968c","8a6a48","62605a"]

func road_type(id: int, p: Vector2) -> int:
	var branch := id-7
	if branch == 3: return 5  # Padang Ilalang: jalan tanah
	if branch == 1 and p.distance_to(ZONES[1][1]) < 110.0: return 4  # tanjakan atas beton
	if branch == 2: return 3  # hutan: aspal retak, sempit
	if branch == 0: return 1
	if id >= 7 or id == 6: return 0  # jalan danau dan jalan masuknya mulus
	if id == 1 and VILLAGES.any(func(v): return absf(wrapf(p.angle()-v[0],-PI,PI))*p.length() < v[1]*9.0+14.0): return 6
	var n := noise(p.x/110.0+31.0,p.y/110.0)
	return 0 if n < 0.45 else 1 if n < 0.6 else 2 if n < 0.75 else 3

# Potong-memotong jalan: tiap titik tanah cuma dimiliki satu permukaan, jadi tidak ada yang tumpang tindih.
# ruas = [id, a, b, samping a, samping b, setengah lebar, prioritas, jenis]
const LAPIS_ASPAL := 0  # dipotong aspal yang prioritasnya lebih tinggi
const LAPIS_BAHU := 1   # dipotong semua aspal lain, dan bahu yang lebih tinggi
const LAPIS_LERENG := 2 # dipotong aspal+bahu lain, dan lereng yang lebih tinggi
const LAPIS_MARKA := 3  # hilang di setiap persimpangan

func road_quad(r: Array, e0: float, e1: float) -> PackedVector2Array:
	return PackedVector2Array([r[1]+r[3]*e0,r[2]+r[4]*e0,r[2]+r[4]*e1,r[1]+r[3]*e1])

func road_cutters(r: Array, near: Array, lapis: int) -> Array:
	var out := []
	for o in near:
		var atas: bool = o[6] > r[6]
		var half: float = -1.0
		if lapis == LAPIS_ASPAL:
			if atas: half = o[5]
		elif lapis == LAPIS_MARKA: half = o[5]
		elif lapis == LAPIS_BAHU: half = o[5]+1.1 if atas else o[5]
		else: half = o[5]+2.2 if atas else o[5]+1.1
		if half > 0.0: out.append(road_quad(o,-half,half))
	return out

# buang titik kembar dan duri setipis rambut hasil clip_polygons
func tanpa_duri(poly: PackedVector2Array) -> PackedVector2Array:
	var i := 0
	while poly.size() > 3 and i < poly.size():
		var a := poly[(i-1+poly.size())%poly.size()]; var b := poly[i]; var c := poly[(i+1)%poly.size()]
		if a.distance_to(b) < 0.01 or a.distance_to(c) < 0.01: poly.remove_at(i); i = maxi(0,i-1)
		else: i += 1
	return poly

# strip dari geser e0 ke e1 (meter dari as jalan), tinggi turun dari lift0 ke lift1
func road_piece(st: SurfaceTool, r: Array, e0: float, e1: float, lift0: float, lift1: float, col: Color, cutters: Array) -> void:
	var pieces: Array = [road_quad(r,e0,e1)]
	for c: PackedVector2Array in cutters:
		var next: Array = []
		for poly: PackedVector2Array in pieces:
			for q: PackedVector2Array in Geometry2D.clip_polygons(poly,c):
				if not Geometry2D.is_polygon_clockwise(q): next.append(q)
		pieces = next
		if pieces.is_empty(): return
	var a: Vector2 = r[1]
	var across: Vector2 = (r[2]-a).normalized().orthogonal()
	for poly: PackedVector2Array in pieces:
		var idx := Geometry2D.triangulate_polygon(poly)
		if idx.is_empty():  # sisa potongan berduri membuat aspalnya hilang: bersihkan dulu
			poly = tanpa_duri(poly)
			idx = Geometry2D.triangulate_polygon(poly)
		for t in range(0,idx.size(),3):
			var tri := [poly[idx[t]],poly[idx[t+1]],poly[idx[t+2]]]
			if (tri[1]-tri[0]).cross(tri[2]-tri[0]) < 0.0: tri = [tri[0],tri[2],tri[1]]  # menghadap ke atas
			var n := clampi(ceili(maxf(tri[0].distance_to(tri[1]),maxf(tri[1].distance_to(tri[2]),tri[2].distance_to(tri[0])))/2.0),1,6)
			var at := func(i: int, j: int) -> Vector2: return tri[0]+(tri[1]-tri[0])*(float(i)/n)+(tri[2]-tri[0])*(float(j)/n)
			var pts := []
			for i in n:
				for j in n-i:
					pts.append_array([at.call(i,j),at.call(i+1,j),at.call(i,j+1)])
					if i+j < n-1: pts.append_array([at.call(i+1,j),at.call(i+1,j+1),at.call(i,j+1)])
			for q: Vector2 in pts:
				var lift := lift0
				if lift1 != lift0:
					var jauh := absf((q-a).dot(across))
					lift = lerpf(lift0,lift1,clampf((jauh-absf(e0))/maxf(0.01,absf(e1)-absf(e0)),0.0,1.0))
				st.set_color(col); st.add_vertex(road_v(q,lift))

func warna_tepi(c: Color, p: Vector2) -> Color:  # bahu menyatu bertahap dengan rumput
	if not LowPoly.AKTIF: return c
	return c.lerp(Color("6d7440"),smoothstep(0.42,0.68,WarnaMedan.acak(p.x/23.0,p.y/23.0))*0.55)

func build_road() -> void:
	var paths := road_net()
	var grid := {}
	var all := []
	for id in paths.size():
		var p: PackedVector2Array = paths[id]
		var s0 := side_at(p,0)
		for i in p.size()-1:
			var s1 := side_at(p,i+1)
			var type := road_type(id,p[i])
			# tanah selalu kalah dari aspal; sisanya jalan dengan id kecil yang menang
			var r := [id,p[i],p[i+1],s0,s1,HALF[type],(0 if type == 5 else 100)-id,type,i]
			all.append(r)
			var cell := Vector2i(floori(p[i].x/16),floori(p[i].y/16))
			if not grid.has(cell): grid[cell] = []
			grid[cell].append(r)
			s0 = s1
	var tools := {}  # satu mesh per petak 225 m supaya bisa di-cull
	for r: Array in all:
		var id: int = r[0]; var i: int = r[8]; var type: int = r[7]; var w: float = r[5]
		var a: Vector2 = r[1]; var b: Vector2 = r[2]
		var key := Vector2i(floori(a.x/225),floori(a.y/225))
		if not tools.has(key):
			var fresh := SurfaceTool.new(); fresh.begin(Mesh.PRIMITIVE_TRIANGLES); fresh.set_normal(Vector3.UP); tools[key] = fresh
		var st: SurfaceTool = tools[key]
		var near := []
		var cell := Vector2i(floori(a.x/16),floori(a.y/16))
		for x in range(-2,3):
			for z in range(-2,3):
				for o: Array in grid.get(cell+Vector2i(x,z),[]):
					if (o[0] != id or absi(o[8]-i) > 8) and Geometry2D.get_closest_point_to_segment(a,o[1],o[2]).distance_to(a) < 24.0: near.append(o)
		var aspal := road_cutters(r,near,LAPIS_ASPAL)
		var bahu := road_cutters(r,near,LAPIS_BAHU)
		var lereng := road_cutters(r,near,LAPIS_LERENG)
		var marka := road_cutters(r,near,LAPIS_MARKA)
		var base := Color(SURFACE[type]).darkened(hash2(i,id)*0.015)  # beda antar potongan nyaris tak terlihat
		if LowPoly.AKTIF: base = base.darkened(WarnaMedan.acak(a.x/40.0,a.y/40.0)*0.06)  # aspal tua/baru
		road_piece(st,r,-w,w,0.0,0.0,base,aspal)
		for side: float in [-1.0,1.0]:  # bahu kerikil, dan selokan di desa
			road_piece(st,r,side*w,side*(w+1.1),-0.04,-0.04,warna_tepi(Color("8a7b62"),a),bahu)
			if type == 6:
				road_piece(st,r,side*(w+1.1),side*(w+1.35),0.02,0.02,Color("b4b0a6"),lereng)
				road_piece(st,r,side*(w+1.35),side*(w+1.85),-0.09,-0.09,Color("3c4038"),lereng)
				road_piece(st,r,side*(w+1.85),side*(w+2.1),0.02,0.02,Color("b4b0a6"),lereng)
			else:  # lereng kerikil, supaya pinggir jalan tidak terlihat melayang
				road_piece(st,r,side*(w+1.1),side*(w+2.2),-0.04,-0.65,warna_tepi(Color("77694f"),a),lereng)
		var h := hash2(a.x,a.y)
		if type == 2 and h > 0.55:  # tambalan
			var u := -w+0.6+hash2(a.y,a.x)*w
			road_piece(st,r,u,u+2.2,0.012,0.012,Color("37383d"),marka)
		if type == 3 and h > 0.4 and marka.is_empty():  # retakan
			var u := (hash2(a.y,i)-0.5)*w*1.5
			quad(st,road_v(a+r[3]*(u+0.07),0.014),road_v(a+r[3]*u,0.014),road_v(b+r[4]*(u+h*2.0-1.33),0.014),road_v(b+r[4]*(u+h*2.0-1.4),0.014),Color("2b2b2e"))
		if type == 4 and i%2 == 0 and marka.is_empty():  # sambungan pelat beton
			quad(st,road_v(a+r[3]*w,0.012),road_v(a-r[3]*w,0.012),road_v(a.lerp(b,0.03)+r[3]*w,0.012),road_v(a.lerp(b,0.03)-r[3]*w,0.012),Color("5f5c55"))
		if type == 5:  # dua jalur bekas roda
			for u: float in [-1.4,1.4]: road_piece(st,r,u-0.45,u+0.45,0.012,0.012,Color("6f5238"),aspal)
		else:
			var marks := []
			if type == 0 or type == 1:
				marks = [[-(w-0.7),0.12,"e8e8e2"],[w-0.7,0.12,"e8e8e2"]]
			if type != 4 and i%2 == 0: marks.append([0.0,0.1,"d9c27a"])
			for mk in marks:
				var e: float = mk[0]
				road_piece(st,r,e-mk[1],e+mk[1],0.03,0.03,Color(mk[2]),marka)
	for key in tools: inst(tools[key].commit(),road_mat)
	var cap := SurfaceTool.new(); cap.begin(Mesh.PRIMITIVE_TRIANGLES); cap.set_normal(Vector3.UP)
	for n in 4:
		var line: PackedVector2Array = branches[n]
		var end := line[line.size()-1]; var from := (end-line[line.size()-2]).angle()-PI/2.0
		var type := road_type(7+n,end); var w: float = HALF[type]
		# lapisan sama dengan sisi jalan: aspal, bahu kerikil, lereng turun, lalu garis tepi melengkung
		var edge := w+1.1  # sama persis dengan bahu sisi jalan
		var bands := [[0.0,w,0.0,0.0,Color(SURFACE[type])],[w,edge,-0.04,-0.04,warna_tepi(Color("8a7b62"),end)],[edge,edge+1.1,-0.04,-0.65,warna_tepi(Color("77694f"),end)]]
		if type == 0 or type == 1: bands.append([w-0.82,w-0.58,0.03,0.03,Color("e8e8e2")])
		for i in 24:
			var u := Vector2.from_angle(from+i*PI/24.0); var v := Vector2.from_angle(from+(i+1)*PI/24.0)
			for band in bands:
				var a := road_v(end+u*band[0],band[2]); var b := road_v(end+u*band[1],band[3])
				var c := road_v(end+v*band[1],band[3]); var d := road_v(end+v*band[0],band[2])
				for p in ([a,b,c] if band[0] == 0.0 else [a,b,c,a,c,d]):
					cap.set_color(band[4]); cap.add_vertex(p)
	inst(cap.commit(),road_mat)
	road_y.clear()

func build_lake() -> void:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 sky_color : source_color = vec3(0.6,0.7,0.8);
uniform vec3 deep : source_color; uniform vec3 mid : source_color; uniform vec3 shallow : source_color;
uniform float disc = 1.0; uniform float rain = 0.0;
uniform vec3 sun_dir = vec3(0.0,1.0,0.0); uniform vec3 sun_color : source_color = vec3(0.0);
uniform sampler2D depth_map : filter_linear, repeat_disable; uniform float has_depth = 0.0; uniform float murk = 0.0;
uniform sampler2D acak : filter_linear, repeat_enable;
varying vec3 w;
vec2 vn(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f); return textureLod(acak,(i+f+0.5)/256.0,0.0).rg; }
void vertex(){ w = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; VERTEX.y += sin(w.x*0.35+TIME*1.1)*0.035+sin(w.z*0.55-TIME*0.8)*0.025; }
void fragment(){
	if (disc > 0.5 && distance(UV,vec2(0.5)) > 0.5) discard;
	vec2 q = (w.xz-vec2(-170.0,90.0))/vec2(2.2,3.6);
	float t = atan(q.y,q.x);
	float warp = mix(6.0*sin(3.0*t)+4.0*sin(7.0*t+1.0)+2.5*sin(13.0*t+2.0),-4.0,1.0-smoothstep(0.15,0.4,abs(t)));
	float e = (length(q)+warp)*step(0.5,disc);
	vec3 c = mix(mix(deep,mid,smoothstep(20.0,42.0,e)),shallow,smoothstep(42.0,52.0,e));
	float f = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	float depth = 1.0;  // 0 = garis air, 1 = dalam; dari peta kedalaman tanah asli
	if (has_depth*disc > 0.5) depth = texture(depth_map,(w.xz-vec2(-320.0,-155.0))/vec2(300.0,490.0)).r;
	c = mix(vec3(0.19,0.2,0.11),c,smoothstep(0.0,0.45,depth));  // dasar berpasir kelihatan di tepi
	c *= 0.9+0.2*vn(w.xz*0.007).r;  // rona air bervariasi lembut
	c = mix(c,shallow,smoothstep(0.1,0.45,depth)*(1.0-smoothstep(0.45,0.9,depth))*0.35*has_depth);  // pita dangkal
	ALBEDO = mix(c,sky_color,0.06+f*0.52);
	if (rain > 0.01) {
		vec2 cell = floor(w.xz*1.4); vec2 local = fract(w.xz*1.4)-0.5;
		float phase = fract(TIME*1.3+fract(sin(dot(cell,vec2(12.9,78.2)))*43758.5));
		ALBEDO += vec3(0.18)*rain*(1.0-smoothstep(0.0,0.06,abs(length(local)-phase*0.5)))*(1.0-phase);
	}
	// riak dari noise: tidak berulang, dengan petak air tenang dan petak berangin
	float angin = mix(0.35,1.25,smoothstep(0.35,0.65,vn(w.xz*0.018+vec2(TIME*0.02,-TIME*0.013)).r));
	vec2 a1 = w.xz*0.55+vec2(TIME*0.35,TIME*0.22); vec2 a2 = w.xz*1.9-vec2(TIME*0.5,-TIME*0.4);
	float dekat = 1.0-smoothstep(25.0,90.0,distance(w,CAMERA_POSITION_WORLD));
	vec2 n = (vn(a1)-0.5)*0.075;
	if (dekat > 0.0) n += (vn(a2)-0.5)*0.022*dekat;
	n *= angin;
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(n.x,0.0,n.y,0.0)).xyz);
	if (disc > 0.5) {
		// pantulan Gunung Seminung: profil gunung dihitung langsung, tanpa render kedua
		vec3 eye = normalize(w-CAMERA_POSITION_WORLD);
		vec3 r = vec3(eye.x+n.x,-eye.y,eye.z+n.y);
		float level = max(length(r.xz),0.001);
		vec2 toward = vec2(-1490.0,130.0)-w.xz; float span = length(toward); toward /= span;
		float ahead = dot(r.xz/level,toward);
		if (ahead > 0.5) {
			float side = abs(r.x*toward.y-r.z*toward.x)/level/ahead*span;
			float ridge = 500.0*pow(1.0-clamp((side-100.0)/750.0,0.0,1.0),1.6)/span;
			float m = 1.0-smoothstep(ridge*0.92,ridge*1.05+0.001,r.y/level);
			ALBEDO = mix(ALBEDO,mix(vec3(0.02,0.06,0.045),sky_color,0.3),m*step(side,850.0)*(0.45+f*0.45)*(1.0-murk));
		}
		// riak buih tipis yang maju mundur di garis air
		float lap = 0.09+0.045*sin(TIME*1.4+w.x*0.31+w.z*0.23);
		ALBEDO = mix(ALBEDO,vec3(0.7,0.74,0.72),(1.0-smoothstep(lap*0.4,lap,depth))*has_depth*0.6);
	}
	vec3 wn = normalize(vec3(n.x*2.0,1.0,n.y*2.0));
	float kena = max(dot(reflect(-normalize(CAMERA_POSITION_WORLD-w),wn),normalize(sun_dir)),0.0);
	float glint = pow(kena,220.0);
	float path = pow(kena,40.0);  // jalur cahaya matahari
	EMISSION = sun_color*(glint*1.2+path*0.07)*(1.0-rain)*(1.0-murk);
	ROUGHNESS = 0.3; SPECULAR = 0.12; ALBEDO *= 0.7;
}"""
	water_mat.shader = sh
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var bytes := PackedByteArray(); bytes.resize(256*256*2)
	for i in bytes.size(): bytes[i] = rng.randi() & 255
	water_mat.set_shader_parameter("acak",ImageTexture.create_from_image(Image.create_from_data(256,256,false,Image.FORMAT_RG8,bytes)))
	water_mat.set_shader_parameter("disc",1.0)
	for k in [["deep","0e3d5e"],["mid","1d718c"],["shallow","58b3a4"]]: water_mat.set_shader_parameter(k[0],Color(k[1]))
	var plane := PlaneMesh.new(); plane.size = Vector2(300,490); plane.subdivide_width = 48; plane.subdivide_depth = 72
	inst(plane,water_mat).position = Vector3(LAKE.x,-2.0,LAKE.y)

func build_grass() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:  # rumpun bersegi: bilah lebih lebar, lebih sedikit segitiga
		var arah := Vector3(cos(k*TAU/5.0),0,sin(k*TAU/5.0)); var samping := Vector3(-arah.z,0,arah.x)*0.07
		for v in [arah*0.12-samping,arah*0.12+samping,arah*0.34+Vector3.UP*(0.3+(k%3)*0.09)]:
			st.set_normal(Vector3.UP); st.add_vertex(v)
	grass_mesh = st.commit()
	sites()  # harus sudah jadi sebelum dibaca thread
	var gsh := Shader.new(); gsh.code = "shader_type spatial;render_mode cull_disabled;"+Angin.KODE+"uniform float fade = 48.0;uniform float glow = 0.08;varying float h;varying float ragam;void vertex(){ragam=0.5+0.5*sin(MODEL_MATRIX[3].x*.07)*sin(MODEL_MATRIX[3].z*.053);h=clamp(VERTEX.y/0.7,0.0,1.0);VERTEX.y *= 0.65;VERTEX *= 1.0-smoothstep(fade*.65,fade,distance((MODEL_MATRIX*vec4(VERTEX,1.)).xyz,CAMERA_POSITION_WORLD));VERTEX.xz+=angin(MODEL_MATRIX,TIME,.12,.14,2.)*VERTEX.y*VERTEX.y;}void fragment(){ALBEDO=mix(mix(vec3(.22,.32,.11),vec3(.3,.36,.1),ragam),mix(vec3(.5,.58,.24),vec3(.68,.62,.28),ragam),h);if(!OUTPUT_IS_SRGB)ALBEDO=pow(ALBEDO,vec3(2.2));EMISSION=ALBEDO*glow;NORMAL=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;}"
	grass_mat.shader = gsh
	Angin.pasang(grass_mat)

var roadside_done := false

func build_vegetation() -> void:
	await get_tree().process_frame
	work_begin()
	for i in 900:  # lahan bangunan tepi jalan harus sudah tercatat sebelum tanaman ditanam
		if roadside_done: break
		await get_tree().process_frame
	kinds = [call("pine",0),call("pine",1),call("pine",2),call("broad",0),call("broad",1),call("broad",2),call("pine",3),call("broad",3),call("broad",4)]
	var cells := {}
	preload("res://scripts/world/pemandangan.gd").lahan(self)
	for ix in range(-82,83):
		gen_veg = (ix+82)/165.0
		if work_full():  # dicicil sesuai jatah frame, bukan tiap 6 kolom
			await get_tree().process_frame
			work_begin()
		for iz in range(-82,83):
			var x := ix*14.0+hash2(ix,iz)*10.0-5.0
			var z := iz*14.0+hash2(iz,ix+7)*10.0-5.0
			if Vector2(x,z).length() > 1150 or road_dist(x,z) < 11: continue
			var shore := lake_d(Vector2(x,z))
			if shore < 92 or at_sea(x,z,6.0): continue
			# hutan punya rongga terbuka; di luar hutan pohon mengelompok jadi rumpun
			var rapat := 0.35+0.35*smoothstep(0.3,0.7,WarnaMedan.acak(x/80.0,z/80.0)) if forest(x,z) else 0.02+0.12*smoothstep(0.62,0.8,WarnaMedan.acak(x/90.0+21.0,z/90.0))
			if hash2(ix+31,iz+17) > rapat: continue
			if reserved(x,z,3.0) or cleared(Vector2(x,z),1.5) or Rect2(-48,48,64,80).has_point(Vector2(x,z)) or call("slope",x,z) > 0.75: continue
			if ZONES.any(func(q): return q[1].distance_to(Vector2(x,z)) < q[3]+4.0): continue
			var y := hgt(x,z)
			if y > 135: continue
			var kind := (0 if forest(x,z) or y > 45 else 3)+int(noise(x/45,z/45)*2.4+hash2(ix,iz+9)*0.9)%3
			if y > 95: kind = 6  # pegunungan tinggi: cemara pendek dan jarang
			elif shore < 140: kind = 8  # tepi danau: tajuk lebar menjuntai
			elif road_dist(x,z) < 18 and not forest(x,z): kind = 7  # peneduh pendek tepi jalan
			var key := Vector3i(floori(x/150),floori(z/150),kind)
			if not cells.has(key): cells[key] = []
			var size := 0.8+hash2(ix,iz+3)*0.6
			var basis_t := Basis(Vector3.UP,hash2(ix+5,iz)*TAU).scaled(Vector3(size,size*(0.85+hash2(ix+9,iz+2)*0.35),size))
			cells[key].append(Transform3D(basis_t,Vector3(x,footing(x,z,0.4*size)-0.15,z)))
			trees[Vector2i(floori(x/4),floori(z/4))] = Vector2(x,z)
			add_box(Vector2(x,z),0.0,Vector2(0.3,0.3)*size,5.0)
	tree_cells(cells,func(key): return kinds[key.z],"trees_near")
	# batang pohon jauh diteruskan ke bawah: tanah versi jauh lebih kasar, dan cemara tidak boleh melayang
	var cheap := [solid_mesh([[cylinder(0.3,0.35,4.5,3),Vector3(0,0.0,0),"4f3a2a"],[cylinder(0,2.3,6.5,4),Vector3(0,5.0,0),"2d4a33"]]),
		solid_mesh([[cylinder(0.3,0.35,5.6,3),Vector3(0,0.6,0),"5a4330"],[ball(2.5,3.8),Vector3(0,4.8,0),"4d6b32"]]),
		solid_mesh([[cylinder(0.2,0.3,8.2,3),Vector3(0,1.9,0),"7a6247"],[cylinder(0.3,2.8,0.9,5),Vector3(0,6,0),"3f7a34"]])]
	tree_cells(cells,func(key): return cheap[[0,0,0,1,1,1,0,1,1][key.z]],"trees_far")
	await call("build_undergrowth")
	if get("stats") != null: call("apply_quality",get("level"))
	preload("res://scripts/world/sumbar_props.gd").build(self)
	var wisata := preload("res://scripts/world/ranah_wisata.gd").new(); wisata.game = self; add_child(wisata)
	Sumbar.build(self)  # paling akhir: kebun teh dan pohon menghindari warung dan vila
	gen_veg = 1.0

# Satu MultiMesh per petak 225 m: batch kecil (banyak node) membebani CPU tiap frame,
# batch besar (sedikit node) membuat culling tidak berguna. 225 m pas untuk keduanya.
const TREE_CELL := 150.0
# Pohon dekat dipetak lebih kecil: lebih sedikit vertex yang dikirim di sekitar batas LOD
const TREE_CELL_DEKAT := 100.0

func tree_cells(cells: Dictionary, mesh_for: Callable, group: String) -> void:
	var packed := {}
	var petak := TREE_CELL_DEKAT if group == "trees_near" else TREE_CELL
	for key in cells:
		for t: Transform3D in cells[key]:
			var k := Vector3i(floori(t.origin.x/petak),floori(t.origin.z/petak),key.z)
			if not packed.has(k): packed[k] = []
			packed[k].append(t)
	var meshes := {}
	for key in packed:
		if not meshes.has(key.z): meshes[key.z] = mesh_for.call(key)
		var list: Array = packed[key]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true; mm.mesh = meshes[key.z]; mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i,list[i])
			var v := hash2(list[i].origin.x,list[i].origin.z)
			mm.set_instance_color(i,Color(0.85+v*0.3,0.9+v*0.15,0.85))
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.cast_shadow = 0; o.material_override = tree_mats()[4]
		var lo := Vector2(list[0].origin.x,list[0].origin.z); var hi := lo
		for t in list:
			lo = lo.min(Vector2(t.origin.x,t.origin.z)); hi = hi.max(Vector2(t.origin.x,t.origin.z))
		o.set_meta("r",lo.distance_to(hi)*0.5); o.set_meta("mid",(lo+hi)*0.5)
		if group == "trees_far": o.material_override = tree_mats()[2]
		add_child(o); o.add_to_group(group)

func grass_list(k: Vector2i, count: int) -> Array:
	var list := []
	var mid := Vector2(k.x*16+8,k.y*16+8)
	var near := near_sites(mid.x,mid.y)
	var river := river_dist(mid.x,mid.y) < 40
	var gap := 16.0/count
	# jangan buang rumput di dekat benda: sisir sekali per titik, bukan sekali per benda
	var keep := []
	for s in near:
		var r: float = 0.0 if s["kind"] == "pole" else 9.5 if s["kind"] == "spbu" else 4.0
		if r > 0.0: keep.append([s["p"],r])
	for a in count:
		for b in count:
			var gx := k.x*16+a*gap+hash2(k.x*20+a,k.y*20+b)*gap; var gz := k.y*16+b*gap+hash2(k.y*20+b,k.x*20+a)*gap
			var p := Vector2(gx,gz)
			if road_dist(gx,gz) <= 6.5 or Sumbar.water(gx,gz) > -900.0 or lake_d(p) <= 62 or ranau_paved(p) or paved(p) or cleared(p,0.0,true) or (river and on_river(gx,gz)) or at_sea(gx,gz,12.0) or (absf(gx-105.0) < 10.0 and absf(gz-1899.0) < 10.0): continue
			var drop := false
			for n in keep:
				if p.distance_to(n[0]) < n[1]: drop = true; break
			if drop: continue
			list.append(Transform3D(Basis(Vector3.UP,hash2(a,b)*6).scaled(Vector3.ONE*(0.75+hash2(gx,gz)*0.55)),Vector3(gx,hgt(gx,gz),gz)))
	return list

# Rumput di thread lain: daftar titik, buffer MultiMesh siap pakai, dan kotak batas petaknya.
func _grass_job(job: Dictionary) -> void:
	_kunci.lock(); var list := grass_list(job["k"],job["n"]); _kunci.unlock()
	var buf := PackedFloat32Array(); buf.resize(job["n"]*job["n"]*12)  # sisanya nol, tidak digambar
	var lo := INF; var hi := -INF
	for i in list.size():
		var t: Transform3D = list[i]
		for r in 3:
			var o := i*12+r*4
			buf[o] = t.basis.x[r]; buf[o+1] = t.basis.y[r]; buf[o+2] = t.basis.z[r]; buf[o+3] = t.origin[r]
		lo = minf(lo,t.origin.y); hi = maxf(hi,t.origin.y)
	if list.is_empty(): lo = 0.0; hi = 0.0
	var k: Vector2i = job["k"]
	job["buf"] = buf; job["jumlah"] = list.size()
	job["kotak"] = AABB(Vector3(k.x*16-1,lo-1.0,k.y*16-1),Vector3(18,hi-lo+3.0,18))

# Node dan MultiMesh dipakai ulang: saat melaju tidak ada yang dibuat atau dibuang.
var grass_pool: Array[MultiMeshInstance3D] = []
var grass_queue: Array[Vector2i] = []
var grass_at := Vector2i(1 << 30,1 << 30)  # petak yang sedang dipakai

func commit_grass(c: Vector2i) -> void:
	var k: Vector2i = grass_job["k"]
	if grass_job["n"] != grass_n or grass.has(k) or maxi(absi(k.x-c.x),absi(k.y-c.y)) > grass_r: return
	var g: MultiMeshInstance3D = grass_pool.pop_back()
	if g == null:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = grass_mesh
		g = MultiMeshInstance3D.new(); g.multimesh = mm; g.cast_shadow = 0; g.material_override = grass_mat
		add_child(g)
	var cap: int = grass_job["n"]*grass_job["n"]
	if g.multimesh.instance_count != cap: g.multimesh.instance_count = cap
	g.multimesh.buffer = grass_job["buf"]
	g.multimesh.visible_instance_count = grass_job["jumlah"]
	g.custom_aabb = grass_job["kotak"]
	g.visible = grass_job["jumlah"] > 0
	grass[k] = g

# dipanggil saat preset kualitas berubah: jumlah helai per petak ikut berubah
func grass_reset() -> void:
	for g in grass.values()+grass_pool: g.queue_free()
	grass.clear(); grass_pool.clear(); grass_queue.clear()
	grass_at = Vector2i(1 << 30,1 << 30)

func update_grass(at: Vector3) -> void:
	var c := Vector2i(floori(at.x/16),floori(at.z/16))
	# daftar petak hanya disusun ulang saat pemain pindah petak
	if c != grass_at:
		grass_at = c
		for k in grass.keys():
			if maxi(absi(k.x-c.x),absi(k.y-c.y)) > grass_r:
				grass[k].visible = false; grass_pool.append(grass[k]); grass.erase(k)
		grass_queue.clear()
		for i in range(-grass_r,grass_r+1):
			for j in range(-grass_r,grass_r+1):
				if not grass.has(c+Vector2i(i,j)): grass_queue.append(c+Vector2i(i,j))
		# yang dekat pemain dan yang di arah laju (1,2 detik ke depan) lebih dulu
		var kini := Vector2(at.x,at.z); var depan := kini+(Vector2.ZERO if foot else vel*1.2)
		var nilai := func(k: Vector2i) -> float:
			var m := Vector2(k.x*16+8,k.y*16+8)
			return minf(m.distance_squared_to(kini),m.distance_squared_to(depan))
		grass_queue.sort_custom(func(a, b): return nilai.call(a) < nilai.call(b))
	if grass_task >= 0:
		if not WorkerThreadPool.is_task_completed(grass_task): return
		WorkerThreadPool.wait_for_task_completion(grass_task); grass_task = -1
		commit_grass(c)
	while not grass_queue.is_empty():
		var k: Vector2i = grass_queue.pop_front()
		if grass.has(k): continue
		grass_job = {"k":k,"n":grass_n}
		grass_task = WorkerThreadPool.add_task(_grass_job.bind(grass_job))
		return

var _tree_mats: Array = []  # [dekat kamera, utuh, jauh]
const TREE_CUT := "if (length(VERTEX) < 2.2) discard; "

# discard bisa mematikan early-Z di GPU HP, jadi hanya petak dekat kamera yang memakainya
func tree_mats() -> Array:
	if not _tree_mats.is_empty(): return _tree_mats
	var code := "shader_type spatial; render_mode cull_disabled; "+Angin.KODE+"uniform float glow = 0.12; uniform float lod_sisi = 0.0; uniform float lod_r = 100000.0; uniform vec2 mata; varying float ty; varying vec3 lp; void vertex(){ ty = VERTEX.y; lp = VERTEX; float k = max(VERTEX.y-1.5,0.0); VERTEX.xz += angin(MODEL_MATRIX,TIME,0.006,0.01,1.4)*k; if (lod_sisi != 0.0) { vec2 p = MODEL_MATRIX[3].xz; float d = distance(p,mata) + fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453)*24.0 - 12.0; if ((d-lod_r)*lod_sisi > 0.0) VERTEX = vec3(0.0); } } void fragment(){ if (length(VERTEX) < 2.2) discard; vec3 c = COLOR.rgb * mix(vec3(0.86,0.9,0.92),vec3(1.14,1.11,0.96),clamp((ty-2.0)/7.0,0.0,1.0)); c *= 1.0-0.16*step(c.g*1.08,c.r)*step(0.5,fract((lp.x*1.7+lp.z*2.3)*5.0+sin(lp.y*3.0)))*(1.0-smoothstep(12.0,30.0,length(VERTEX))); if (!OUTPUT_IS_SRGB) c = pow(c,vec3(2.2)); ALBEDO = c; EMISSION = c*glow; ROUGHNESS = 0.95; }"
	var solid := code.replace(TREE_CUT,"")
	# pohon jauh bentuknya tertutup: sisi belakang tidak perlu digambar
	if LowPoly.AKTIF:  # bidang datar bersegi pada daun dan batang
		var faset := "vec3 f = normalize(cross(dFdx(VERTEX),dFdy(VERTEX))); NORMAL = dot(f,VIEW) < 0.0 ? -f : f; ROUGHNESS = 0.95;"
		code = code.replace("ROUGHNESS = 0.95;",faset); solid = solid.replace("ROUGHNESS = 0.95;",faset)
	for c in [code,solid,solid.replace("render_mode cull_disabled;","render_mode cull_back;")]:
		var sh := Shader.new(); sh.code = c
		var m := ShaderMaterial.new(); m.shader = sh; _tree_mats.append(m)
	# 3 dan 4 = pohon dekat (ber-LOD). 0 dan 1 tetap untuk palem dan pohon destinasi.
	for i in 2:
		var m := ShaderMaterial.new(); m.shader = _tree_mats[i].shader
		m.set_shader_parameter("lod_sisi",1.0); _tree_mats.append(m)
	_tree_mats[2].set_shader_parameter("lod_sisi",-1.0)
	for m in _tree_mats: Angin.pasang(m)
	return _tree_mats

func tree_mat() -> ShaderMaterial: return tree_mats()[0]

var tree_tick := 0
var tree_eye := Vector2(INF,INF); var tree_jumlah := -1
func tree_step(eye: Vector3) -> void:
	tree_tick = (tree_tick+1)%4
	if tree_tick != 0: return
	for i in [2,3,4]: tree_mats()[i].set_shader_parameter("mata",Vector2(eye.x,eye.z))
	# hanya berubah kalau kamera sudah bergeser 4 m atau ada petak pohon baru
	var di := Vector2(eye.x,eye.z); var jumlah := get_tree().get_node_count_in_group("trees_near")
	if jumlah == tree_jumlah and di.distance_squared_to(tree_eye) < 16.0: return
	tree_eye = di; tree_jumlah = jumlah
	for o: MultiMeshInstance3D in get_tree().get_nodes_in_group("trees_near"):
		var mid: Vector2 = o.get_meta("mid")
		var near := mid.distance_to(di) < float(o.get_meta("r"))+20.0
		var m: ShaderMaterial = tree_mats()[3 if near else 4]
		if o.material_override != m: o.material_override = m

# peta roughness: tambalan basah (licin) di antara permukaan kering
var _peta_basah := {}
func basah(m: StandardMaterial3D, licin: float) -> void:
	if LowPoly.RATA: return  # basah rata lewat roughness, tanpa peta tambalan
	if not _peta_basah.has(licin):
		var n := FastNoiseLite.new(); n.seed = 7; n.frequency = 0.012; n.fractal_octaves = 3
		var g := Gradient.new(); g.set_color(0,Color(licin,licin,licin)); g.set_color(1,Color.WHITE)
		g.set_offset(0,0.34); g.set_offset(1,0.52)
		var t := NoiseTexture2D.new(); t.width = 256; t.height = 256; t.seamless = true; t.noise = n; t.color_ramp = g
		_peta_basah[licin] = t
	m.roughness_texture = _peta_basah[licin]

func grain(m: StandardMaterial3D, scale: float, dark: float) -> void:  # tekstur butiran
	if LowPoly.RATA:  # cukup warna rata segelap rata-rata teksturnya
		if not m.has_meta("rata"):
			m.set_meta("rata",true); var k := (1.0+dark)*0.5
			m.albedo_color = Color(m.albedo_color.r*k,m.albedo_color.g*k,m.albedo_color.b*k)
		return
	var n := FastNoiseLite.new(); n.frequency = 0.04; n.fractal_octaves = 4
	var g := Gradient.new(); g.set_color(0,Color(dark,dark,dark)); g.set_color(1,Color.WHITE)
	var t := NoiseTexture2D.new(); t.width = 256; t.height = 256; t.seamless = true; t.noise = n; t.color_ramp = g
	m.albedo_texture = t; m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE*scale
