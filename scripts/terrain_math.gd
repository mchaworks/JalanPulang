extends "res://scripts/game_state.gd"

const LAKE := Vector2(-170,90)  # pusat Danau Ranau, dipakai di mana-mana

func hash2(a: float, b: float) -> float:
	var v := sin(a*127.1+b*311.7)*43758.5453
	return v-floorf(v)

func noise(x: float, z: float) -> float:
	var i := floorf(x); var j := floorf(z)
	var u := smoothstep(0.0,1.0,x-i); var v := smoothstep(0.0,1.0,z-j)
	return lerpf(lerpf(hash2(i,j),hash2(i+1,j),u),lerpf(hash2(i,j+1),hash2(i+1,j+1),u),v)

func rr(a: float) -> float: return 600.0+140.0*sin(3*a)+60.0*sin(5*a)

func ry(a: float) -> float: return 4.0*sin(2*a)+3.0

const RIVER_A := 2.2
const HILLS := [[Vector2(-470,-120),60.0,150.0],[Vector2(-420,330),45.0,130.0],[Vector2(330,-330),35.0,120.0]]
const SPBU_A := 1.0
var site_list := []; var site_grid := {}

const SPOKES := [0.45,1.75,3.45,5.15]  # jalan penghubung ke lingkar luar
# [sudut, setengah jumlah kolom rumah]; 4 = kota, 2 = desa
const VILLAGES := [[0.15,2],[0.95,4],[1.5,2],[2.75,2],[3.15,2],[3.9,4],[4.55,2],[5.65,4]]

func r2(a: float) -> float: return 920.0+40.0*sin(4*a+1.0)

func lake_d(p: Vector2) -> float:  # danau memanjang
	var q := p-LAKE
	return Vector2(q.x/2.2,q.y/3.6).length()

# Danau Ranau: garis pantai berteluk, area wisata datar di t=0, dermaga
const PAD_Y := 1.2
const DECK_Y := -1.2
const DOCK := Rect2(-84,88.4,46,3.2)
const RANAU_PAVED := [Rect2(-7,58,10,16),Rect2(-40,88.4,46,3.2),Rect2(-15,108,7,9)]
# area yang tidak boleh ditimpa pelataran atau pohon acak: parkir, dua setapak, gazebo, warung, spot foto
const RANAU_BERSIH := [Rect2(-7,58,10,16),Rect2(-30,61.2,23.1,1.6),Rect2(-25.8,62,1.6,56),Rect2(-32.3,59.7,4.6,4.6),Rect2(-13.6,108,7,9),Rect2(-46,73,14,18)]
const RANAU_BLOCKS := [Rect2(-12,108.5,4,8),Rect2(-32.3,59.7,0.6,0.6),Rect2(-28.3,59.7,0.6,0.6),Rect2(-32.3,63.7,0.6,0.6),Rect2(-28.3,63.7,0.6,0.6)]

var paved_cells := {}  # petak 8 m -> [a, b, setengah lebar] jalan setapak

func paved(p: Vector2) -> bool:
	for s in paved_cells.get(Vector2i(floori(p.x/8),floori(p.y/8)),[]):
		if Geometry2D.get_closest_point_to_segment(p,s[0],s[1]).distance_to(p) < s[2]: return true
	return false

var round_blocks: Array = []  # [posisi, radius]
var decks: Array = []  # [ujung a, ujung b, setengah lebar, tinggi]

var bumps: Array = []  # polisi tidur: posisi di jalan

func bump_at(p: Vector2) -> float:
	for b in bumps:
		var d := p.distance_to(b[0])
		if d < 6.0 and absf((p-b[0]).dot(b[1])) < 0.5: return 0.07*(1.0-absf((p-b[0]).dot(b[1]))*2.0)
	return 0.0

func shore_angle(x: float, z: float) -> float:
	return atan2((z-LAKE.y)/3.6,(x-LAKE.x)/2.2)

func shore_warp(t: float) -> float:  # samakan dengan shader air
	var w := 6.0*sin(3.0*t)+4.0*sin(7.0*t+1.0)+2.5*sin(13.0*t+2.0)
	return lerpf(w,-4.0,1.0-smoothstep(0.15,0.4,absf(t)))

func ranau_paved(p: Vector2) -> bool:
	return RANAU_PAVED.any(func(r): return r.has_point(p))

func on_spoke(a: float, r: float, w: float) -> bool:
	for s in SPOKES:
		if absf(wrapf(a-s,-PI,PI))*r < w: return true
	return false

func river_dist(x: float, z: float) -> float:  # jarak menyamping dari garis sungai
	return absf(wrapf(atan2(z,x)-RIVER_A,-PI,PI))*Vector2(x,z).length()
func on_river(x: float, z: float) -> bool:
	return river_dist(x,z) < 22 and absf(Vector2(x,z).length()-rr(atan2(z,x))) < 95

# jarak diukur tegak lurus jalan: geser radial saja membuat bangunan mepet di ruas yang miring
const MUNDUR := 16.0  # pusat rumah ke as jalan, paling dekat

func add_site(a: float, off: float, kind: String, idx: int) -> void:
	var luar := off > 60.0 and kind != "spot"  # desa di lingkar luar
	if kind != "spot":
		var base := r2(a)-rr(a) if luar else 0.0
		var sisi := off-base
		if kind == "house" or kind == "spbu": sisi = signf(sisi)*maxf(absf(sisi),MUNDUR)
		var miring := (r2(a+0.001)-r2(a-0.001) if luar else rr(a+0.001)-rr(a-0.001))/0.002/(r2(a) if luar else rr(a))
		off = base+sisi*sqrt(1.0+miring*miring)
	if (kind == "house" or kind == "pole") and off > 0 and on_spoke(a,rr(a)+off,13.0): return
	var p := Vector2(cos(a),sin(a))*(rr(a)+off)
	if (kind == "house" or kind == "pole") and branch_dist(p) < 14.0: return
	if kind == "house" and road_dist(p.x,p.y) < 12.0: return
	var rq := r2(a+0.01)+off-(r2(a)-rr(a)) if luar else rr(a+0.01)+off
	var q := Vector2(cos(a+0.01),sin(a+0.01))*rq
	var s := {"p":p,"h":atan2(q.x-p.x,q.y-p.y),"a":a,"off":off,"kind":kind,"i":idx}
	site_list.append(s)
	var c := Vector2i(floori(p.x/16),floori(p.y/16))
	if not site_grid.has(c): site_grid[c] = []
	site_grid[c].append(s)

func sites() -> Array:
	if not site_list.is_empty(): return site_list
	build_branches()
	for i in 120:
		var a := i*TAU/120.0
		if absf(wrapf(a-RIVER_A,-PI,PI))*rr(a) > 24: add_site(a,7.5,"pole",i)
	for i in 36:
		var a := 0.03+i*TAU/36.0
		var off := -14.0 if i%2 == 0 else 14.0
		if absf(wrapf(a-RIVER_A,-PI,PI))*rr(a) < 60 or absf(wrapf(a-SPBU_A,-PI,PI))*rr(a) < 30: continue
		if lake_d((Vector2(cos(a),sin(a))*(rr(a)+off))) < 75: continue
		add_site(a,off,"house",i)
	add_site(SPBU_A,14.0,"spbu",0)
	var spots := [[0.6,60.0],[1.7,-80.0],[3.6,90.0],[5.1,-70.0]]
	for i in spots.size(): add_site(spots[i][0],spots[i][1],"spot",i)
	var n := 200
	for v in VILLAGES:
		var mid: float = v[0]
		var half: int = v[1]
		add_site(mid,r2(mid)+14.0-rr(mid),"air",n)
		for k in range(-half,half+1):
			if k == 0: continue
			var a := mid+k*9.0/r2(mid)
			for side in [-28.0,-15.0,15.0,28.0]:
				if half < 4 and absf(side) > 16: continue
				n += 1
				add_site(a,r2(a)+side-rr(a),"house",n)
				if site_list[-1]["i"] == n: site_list[-1]["side"] = side
	return site_list

func near_sites(x: float, z: float) -> Array:
	sites()
	var out := []; var c := Vector2i(floori(x/16),floori(z/16))
	for i in range(-1,2):
		for j in range(-1,2):
			out.append_array(site_grid.get(c+Vector2i(i,j),[]))
	return out

func local_of(s: Dictionary, p: Vector2) -> Vector2:
	var d: Vector2 = p-s["p"]; var h: float = s["h"]
	return Vector2(d.x*cos(h)-d.y*sin(h),d.x*sin(h)+d.y*cos(h))

func reserved(x: float, z: float, margin: float) -> bool:  # area tanpa pohon/rumput
	if on_river(x,z) or (absf(x-105.0) < 10.0 and absf(z-1899.0) < 10.0): return true  # lantai masjid bersih
	for s in near_sites(x,z):
		var r: float = 0.0 if s["kind"] == "pole" else 9.0 if s["kind"] == "spbu" else 3.5
		if r > 0 and s["p"].distance_to(Vector2(x,z)) < r+margin: return true
	return false

# Lahan bangunan: perdu teh, pohon, dan rumput tidak boleh tumbuh menembus warung atau lantai.
var clear_grid := {}  # petak 16 m -> [pusat, radius, berlantai]

func add_clearing(c: Vector2, r: float, floored := true) -> void:
	for i in range(floori((c.x-r-4.0)/16.0),floori((c.x+r+4.0)/16.0)+1):
		for j in range(floori((c.y-r-4.0)/16.0),floori((c.y+r+4.0)/16.0)+1):
			var key := Vector2i(i,j)
			if not clear_grid.has(key): clear_grid[key] = []
			clear_grid[key].append([c,r,floored])

func cleared(p: Vector2, margin := 0.0, floor_only := false) -> bool:  # margin paling besar 4 m
	for s in clear_grid.get(Vector2i(floori(p.x/16.0),floori(p.y/16.0)),[]):
		if (s[2] or not floor_only) and p.distance_to(s[0]) < s[1]+minf(margin,4.0): return true
	return false

# Tabrakan otomatis untuk semua benda kotak yang menapak tanah (diisi dari part()).
var box_grid := {}  # petak 8 m -> [pusat, arah, setengah ukuran, tinggi di atas tanah]

func add_box(c: Vector2, heading: float, half: Vector2, top: float) -> void:
	var box := [c,heading,half,top]
	var r := half.length()+0.3
	for i in range(floori((c.x-r)/8),floori((c.x+r)/8)+1):
		for j in range(floori((c.y-r)/8),floori((c.y+r)/8)+1):
			var k := Vector2i(i,j)
			if not box_grid.has(k): box_grid[k] = []
			box_grid[k].append(box)

# Dulu solid() menyisir semua round_blocks satu per satu (ratusan) tiap panggilan, dan
# blocked_at() memanggilnya berkali-kali tiap frame. Sekarang dikelompokkan per petak 16 m.
var rb_grid := {}
var rb_built := 0

func rb_rebuild() -> void:
	rb_grid.clear()
	for b in round_blocks:
		var c := Vector2i(floori(b[0].x/16),floori(b[0].y/16))
		if not rb_grid.has(c): rb_grid[c] = []
		rb_grid[c].append(b)
	rb_built = round_blocks.size()

# dipanggil tiap pemeriksaan: satu perbandingan bilangan, bukan menyisir ratusan benda
func rb_sync() -> void:
	if rb_built != round_blocks.size(): rb_rebuild()

# x = jarak ke jalan, y = tinggi permukaan, z = ada benda di titik ini
func solid_info(x: float, z: float) -> Vector3:
	rb_sync()
	var p := Vector2(x,z)
	if at_sea(x,z,130.0): return Vector3(999.0,0.0,1.0)
	var edge := absf(p.length()-rr(p.angle()))
	if river_dist(x,z) < 22 and edge > 5.2 and edge < 8: return Vector3(999.0,0.0,1.0)  # pagar jembatan
	var c := Vector2i(floori(x/16),floori(z/16))
	var tall := 0.0
	for i in range(-1,2):
		for j in range(-1,2):
			var key := c+Vector2i(i,j)
			for b in rb_grid.get(key,[]):
				if p.distance_to(b[0]) < b[1]: return Vector3(999.0,0.0,1.0)
			for s in site_grid.get(key,[]):
				var l := local_of(s,p)
				if s["kind"] == "pole":
					if l.length() < 0.45: return Vector3(999.0,0.0,1.0)
				elif s["kind"] == "house":
					if absf(l.x) < 2.0 and absf(l.y) < 2.7: return Vector3(999.0,0.0,1.0)
				elif s["kind"] == "spbu":  # tiang kanopi dan pompa SPBU
					if absf(absf(l.x)-3.0) < 0.5 and absf(absf(l.y)-4.0) < 0.5: return Vector3(999.0,0.0,1.0)
					if absf(l.x) < 0.6 and absf(absf(l.y)-2.0) < 0.7: return Vector3(999.0,0.0,1.0)
					if absf(l.x) < 2.5 and absf(l.y-8.0) < 1.75: return Vector3(999.0,0.0,1.0)  # kantor
	for b in RANAU_BLOCKS:
		if b.has_point(p): return Vector3(999.0,0.0,1.0)
	for i in range(-1,2):
		for j in range(-1,2):
			for b in box_grid.get(Vector2i(floori(x/8)+i,floori(z/8)+j),[]):
				var d: Vector2 = p-b[0]; var h: float = b[1]; var half: Vector2 = b[2]
				if absf(d.x*cos(h)-d.y*sin(h)) < half.x+0.25 and absf(d.x*sin(h)+d.y*cos(h)) < half.y+0.25:
					tall = maxf(tall,b[3])
	return Vector3(0.0,0.0,tall)

# bangunan tinggi saja: kamera tidak perlu tertarik pagar rendah
func solid_tall(p: Vector2) -> bool:
	rb_sync()
	if at_sea(p.x,p.y,130.0): return true
	for i in range(-1,2):
		for j in range(-1,2):
			for b in box_grid.get(Vector2i(floori(p.x/8)+i,floori(p.y/8)+j),[]):
				if b[3] < 1.6: continue
				var d: Vector2 = p-b[0]; var h: float = b[1]; var half: Vector2 = b[2]
				if absf(d.x*cos(h)-d.y*sin(h)) < half.x+0.25 and absf(d.x*sin(h)+d.y*cos(h)) < half.y+0.25: return true
	var c := Vector2i(floori(p.x/16),floori(p.y/16))
	for i in range(-1,2):
		for j in range(-1,2):
			for b in rb_grid.get(c+Vector2i(i,j),[]):
				if p.distance_to(b[0]) < b[1]: return true
	for s in site_grid.get(c,[]):
		if s["kind"] != "house": continue
		var l := local_of(s,p)
		if absf(l.x) < 2.0 and absf(l.y) < 2.7: return true
	return false

func solid(p: Vector2, tall := false) -> bool:
	return solid_tall(p) if tall else solid_info(p.x,p.y).z > 0.0

const SEA_A := 5.15  # arah pantai
const SEA_Y := -14.0
const LAKE_ROAD := 82.0
const LINK_A := Vector2(10.4,90.0)  # jalan lurus dari tepi danau ke jalan utama
const LINK_B := Vector2(600,0)

func lake_point(t: float, d: float) -> Vector2:
	return LAKE+Vector2(cos(t)*d*2.2,sin(t)*d*3.6)

func coast(x: float, z: float) -> float:
	return 1.0-smoothstep(0.35,0.5,absf(wrapf(atan2(z,x)-SEA_A,-PI,PI)))

func at_sea(x: float, z: float, margin: float) -> bool:
	return coast(x,z) > 0.3 and Vector2(x,z).length() > r2(atan2(z,x))+margin

# ---- sambungan tinggi di pertigaan ----
# Tinggi "jalan terdekat" meloncat di tempat dua jalan bertemu: aspalnya jadi undakan (sampai 66 cm)
# dan bercelah. Di sekitar jalan, tinggi semua jalan yang berdekatan dicampur halus.
# Sengaja hanya di GDScript, di atas hasil Rust maupun GDScript, jadi keduanya tetap sama persis.
var join_grid := {}  # petak 16 m -> [a, b, tinggi a, tinggi b, nomor jalan]
const JOIN_R := 9.0  # panjang peralihan antar jalan

func add_seg(a: Vector2, b: Vector2, ha: float, hb: float, road: int) -> void:
	var c := Vector2i(floori(a.x/64),floori(a.y/64))
	for dx in range(-1,2):
		for dz in range(-1,2):
			var key := c+Vector2i(dx,dz)
			if not branch_grid.has(key): branch_grid[key] = []
			branch_grid[key].append([a,b,ha,hb])
	var seg := [a,b,ha,hb,road]
	for i in range(floori((minf(a.x,b.x)-26.0)/16.0),floori((maxf(a.x,b.x)+26.0)/16.0)+1):
		for j in range(floori((minf(a.y,b.y)-26.0)/16.0),floori((maxf(a.y,b.y)+26.0)/16.0)+1):
			var key := Vector2i(i,j)
			if not join_grid.has(key): join_grid[key] = []
			join_grid[key].append(seg)

func road_info(x: float, z: float) -> Vector2:  # x = jarak ke jalan terdekat, y = tinggi permukaannya
	var v := road_base(x,z)
	if v.x > 16.0: return v
	var list: Array = join_grid.get(Vector2i(floori(x/16.0),floori(z/16.0)),[])
	if list.is_empty(): return v
	return Vector2(v.x,lerpf(road_join(Vector2(x,z),v.x,list),v.y,smoothstep(10.0,16.0,v.x)))

func road_join(p: Vector2, near: float, list: Array) -> float:
	var main_d := 999.0; var main_h := 0.0; var ring := Vector3(999,0,999)
	if p.length_squared() < 1440000.0:  # di luar 1,2 km tidak ada jalan lingkar
		ring = road_main(p)  # jarak & tinggi jalan lingkar, jarak jalan danau
		main_d = minf(ring.x,ring.z); main_h = 1.2 if ring.z < ring.x else ring.y
	var n := list.size()
	var dist := PackedFloat32Array(); dist.resize(n)
	var along := PackedFloat32Array(); along.resize(n)
	var closest := PackedFloat32Array(); closest.resize(32); closest.fill(1e9)  # jarak terdekat tiap jalan
	for k in n:
		var s: Array = list[k]
		var a: Vector2 = s[0]; var ab: Vector2 = s[1]-a
		var t := clampf((p-a).dot(ab)/maxf(0.0001,ab.length_squared()),0.0,1.0)
		var d := p.distance_to(a+ab*t)
		dist[k] = d; along[k] = t
		if d < closest[s[4]]: closest[s[4]] = d
	var sum := PackedFloat64Array(); sum.resize(32)
	var weight := PackedFloat64Array(); weight.resize(32)
	var branch_k := smoothstep(6.0,70.0,main_d)
	for k in n:
		var s: Array = list[k]; var road: int = s[4]
		var best := closest[road]
		var u := 1.0-(dist[k]-best)/6.0  # antar ruas satu jalan
		if u <= 0.0 or best-near >= JOIN_R: continue
		sum[road] += lerpf(main_h,lerpf(s[2],s[3],along[k]),branch_k)*u*u
		weight[road] += u*u
	var total := 0.0; var out := 0.0
	var w := maxf(0.0,1.0-(ring.x-near)/JOIN_R); total += w*w; out += w*w*ring.y
	w = maxf(0.0,1.0-(ring.z-near)/JOIN_R); total += w*w; out += w*w*1.2
	for road in 32:
		if weight[road] <= 0.0: continue
		w = maxf(0.0,1.0-(closest[road]-near)/JOIN_R)
		total += w*w; out += w*w*sum[road]/weight[road]
	return out/total if total > 0.0 else main_h

# x = jarak ke lingkar dalam/luar/jari-jari, y = tingginya, z = jarak ke jalan danau
func road_main(p: Vector2) -> Vector3:
	var r := p.length(); var a := atan2(p.y,p.x)
	var inner := rr(a); var outer := r2(a)
	var k1 := (420.0*cos(3*a)+300.0*cos(5*a))/maxf(r,1.0)  # kemiringan lingkar dalam
	var k2 := 160.0*cos(4*a+1.0)/maxf(r,1.0)
	if r < 300.0: k1 = 0.0; k2 = 0.0  # dekat titik tengah rumus kemiringan meledak: muncul jalan hantu
	var d := minf(absf(r-inner)/sqrt(1.0+k1*k1),absf(r-outer)/sqrt(1.0+k2*k2))
	if r > inner and r < outer:
		for s in SPOKES: d = minf(d,absf(wrapf(a-s,-PI,PI))*r)
	return Vector3(d,ry(a),absf(lake_d(p)-LAKE_ROAD)*2.4)

# jarak dan tinggi jalan terdekat apa adanya (sama persis dengan rust/src/lib.rs)
func road_base(x: float, z: float) -> Vector2:
	if native != null: return native.road_info(x,z)
	var p := Vector2(x,z)
	var ring := road_main(p)
	var d: float = ring.x; var h: float = ring.y
	if ring.z < d: d = ring.z; h = 1.2
	var main_d := d; var main_h := h
	for s in branch_grid.get(Vector2i(floori(x/64),floori(z/64)),[]):
		var q := Geometry2D.get_closest_point_to_segment(p,s[0],s[1])
		var bd := p.distance_to(q)
		if bd < d:
			d = bd
			var t: float = q.distance_to(s[0])/maxf(0.01,s[0].distance_to(s[1]))
			h = lerpf(main_h,lerpf(s[2],s[3],t),smoothstep(6.0,70.0,main_d))
	return Vector2(d,h)

func road_dist(x: float, z: float) -> float: return road_base(x,z).x

func forest(x: float, z: float) -> bool:
	var p := Vector2(x,z)
	if p.distance_to(ZONES[3][1]) < 140.0: return false
	return (x < -40 and z < 0) or p.distance_to(ZONES[2][1]) < 130.0 or noise(x/90+7,z/90) > 0.72

# Tanah yang digambar cuma punya titik tiap 7,5 m. Semua benda harus berdiri di segitiga yang
# digambar itu, bukan di rumus aslinya, supaya tidak ngambang atau tenggelam.
const MESH_STEP := 7.5
const MESH_X0 := -1350.0
var mesh_cache := {}
var mesh_lock := Mutex.new()  # rumput dihitung di thread lain

func mesh_vertex(i: int, j: int) -> float:
	var key := Vector2i(i,j)
	mesh_lock.lock()
	var found: Variant = mesh_cache.get(key)
	mesh_lock.unlock()
	if found != null: return float(found)
	var x := MESH_X0+i*MESH_STEP; var z := MESH_X0+j*MESH_STEP
	var y: float = hgt_raw(x,z)
	if road_dist(x,z) < 12.0: y -= 0.12  # sama dengan chunk_arrays
	mesh_lock.lock(); mesh_cache[key] = y; mesh_lock.unlock()
	return y

func mesh_height(x: float, z: float) -> float:
	var gx: float = (x-MESH_X0)/MESH_STEP; var gz: float = (z-MESH_X0)/MESH_STEP
	if gx < 0.0 or gz < 0.0 or gx >= 360.0 or gz >= 480.0: return hgt_raw(x,z)
	var i := int(gx); var j := int(gz)
	var u: float = gx-i; var v: float = gz-j
	if u+v <= 1.0:
		var h0: float = mesh_vertex(i,j)
		return h0+(mesh_vertex(i+1,j)-h0)*u+(mesh_vertex(i,j+1)-h0)*v
	var h1: float = mesh_vertex(i+1,j+1)
	return h1+(mesh_vertex(i,j+1)-h1)*(1.0-u)+(mesh_vertex(i+1,j)-h1)*(1.0-v)

# hgt() dipanggil puluhan ribu kali saat dunia dibangun (tiap benda, tiap kaki, tiap rumput).
# Hasilnya diingat per petak 4 m: di dalam satu petak tanah yang digambar praktis rata.
const HGT_CELL := 4.0
const HGT_LIMIT := 600000  # batas aman memori; lebih dari ini cache dilepas, bukan tumbuh terus
var hgt_cache := {}
var hgt_lock := Mutex.new()  # rumput dihitung di thread lain

func hgt_cell(x: float, z: float) -> float:
	var key := Vector2i(floori(x/HGT_CELL),floori(z/HGT_CELL))
	hgt_lock.lock()
	var found: Variant = hgt_cache.get(key)
	hgt_lock.unlock()
	if found != null: return float(found)
	var y := hgt_exact(x,z)
	if hgt_cache.size() < HGT_LIMIT:
		hgt_lock.lock(); hgt_cache[key] = y; hgt_lock.unlock()
	return y

func hgt_exact(x: float, z: float) -> float:
	var road := road_info(x,z)
	return road.y if road.x < 6.0 else mesh_height(x,z)

# tinggi tempat benda berdiri
func hgt(x: float, z: float) -> float:
	return hgt_exact(x,z)

# titik terendah di bawah benda lebar, supaya sisi bawah lereng tidak menggantung
func footing(x: float, z: float, r: float) -> float:
	return minf(hgt(x,z),minf(minf(hgt(x-r,z),hgt(x+r,z)),minf(hgt(x,z-r),hgt(x,z+r))))

const Sumbar := preload("res://scripts/world/sumbar.gd")

# Erosi hidraulik dipanggang di luar game (tools/erosi.py): selisih tinggi dalam cm, grid 7,5 m
# yang persis sama dengan titik mesh tanah.
const EROSI_X0 := -1350.0
const EROSI_NX := 361
const EROSI_NZ := 481
var erosi := FileAccess.get_file_as_bytes("res://data/erosi.bin")

func erosi_titik(i: int, j: int) -> float:
	return erosi.decode_s16((i*EROSI_NZ+j)*2)*0.01

# Dalam 20 m dari jalan mana pun selisihnya nol persis: aspal dan bahunya tidak berubah sama sekali.
func erosi_delta(x: float, z: float) -> float:
	var gx := (x-EROSI_X0)/7.5; var gz := (z-EROSI_X0)/7.5
	if gx < 0.0 or gz < 0.0 or gx >= EROSI_NX-1 or gz >= EROSI_NZ-1 or erosi.size() < EROSI_NX*EROSI_NZ*2: return 0.0
	var i := int(gx); var j := int(gz); var u := gx-i; var v := gz-j
	var d := lerpf(lerpf(erosi_titik(i,j),erosi_titik(i+1,j),u),lerpf(erosi_titik(i,j+1),erosi_titik(i+1,j+1),u),v)
	if d == 0.0: return 0.0
	return d*smoothstep(20.0,50.0,road_dist(x,z))

func hgt_raw(x: float, z: float) -> float:
	var h := hgt_core(x,z)
	if Sumbar.covers(x,z): h = Sumbar.height(self,x,z,h)
	return ratakan(x,z,h+erosi_delta(x,z)+bukit_terjun(x,z))

func ratakan(x: float, z: float, h: float) -> float:
	for d in datar:
		var j := Vector2(x,z).distance_to(d[0])
		if j < 48.0: return lerpf(h,d[1],1.0-smoothstep(30.0,48.0,j))
	return h

# bukit di belakang air terjun; ditambahkan di GDScript supaya hasil Rust tidak perlu diubah
func bukit_terjun(x: float, z: float) -> float:
	if terjun_ujung == Vector2.INF: return 0.0
	var d := Vector2(x,z).distance_to(terjun_ujung+terjun_arah*47.0)
	if d >= 26.0: return 0.0
	return 20.0*(1.0-smoothstep(14.0,26.0,d))*smoothstep(12.0,20.0,road_dist(x,z))

func hgt_core(x: float, z: float) -> float:
	if native != null: return native.hgt_raw(x,z)
	var r := Vector2(x,z).length(); var a := atan2(z,x)
	var h := noise(x/130,z/130)*3+noise(x/23,z/23)*0.6-0.5+smoothstep(1040.0,1330.0,r)*(130+noise(x/170,z/170)*260)
	h = lerpf(0.8,h,smoothstep(90.0,180.0,lake_d(Vector2(x,z))))  # tepi danau landai
	for m in HILLS:  # bukit hanya di titik tertentu: [posisi, tinggi, radius]
		h += m[1]*(1.0-smoothstep(0.15,1.0,Vector2(x,z).distance_to(m[0])/m[2]))*(0.8+noise(x/40,z/40)*0.4)
	for zone in ZONES:  # bentuk bukit dan padang
		h = lerpf(zone[2],h,smoothstep(zone[3],zone[4],Vector2(x,z).distance_to(zone[1])))
	var road := road_base(x,z)
	h = lerpf(road.y,h,smoothstep(18.0,75.0,road.x))
	# tebing hijau di sisi barat jalan danau: bukit di kiri, air di kanan
	var lq := Vector2(x,z)-LAKE
	var ld := lake_d(Vector2(x,z))
	var west := smoothstep(0.7,0.95,-cos(atan2(lq.y/3.6,lq.x/2.2)))
	h += 18.0*west*smoothstep(88.0,100.0,ld)*(1.0-smoothstep(112.0,145.0,ld))*smoothstep(10.0,22.0,road.x)
	var bank := maxf(smoothstep(10.0,22.0,river_dist(x,z)),smoothstep(60.0,95.0,absf(r-rr(a))))
	h = lerpf(ry(a)-5.0,h,bank)
	var t := shore_angle(x,z)
	var eff := lake_d(Vector2(x,z))+shore_warp(t)
	var flat := 1.0-smoothstep(0.15,0.3,absf(t))
	h = lerpf(h,PAD_Y,flat*(1.0-smoothstep(82.0,95.0,eff)))
	h = lerpf(-4.0,h,smoothstep(lerpf(38.0,46.0,flat),lerpf(70.0,60.0,flat),eff))
	var sea := coast(x,z)
	if sea > 0.0:  # tebing turun ke pantai, lalu dasar laut
		var edge := r-r2(a)
		h = lerpf(h,SEA_Y+1.3,smoothstep(10.0,48.0,edge)*sea)
		h = lerpf(h,SEA_Y-6.0,smoothstep(85.0,120.0,edge)*sea)
	return h

func ground(x: float, z: float) -> float:
	var road := road_info(x,z)
	var g: float = road.y+0.14
	if road.x >= 6.0: g = lerpf(g,hgt(x,z),smoothstep(6.0,8.0,road.x))  # turun dari aspal tanpa anak tangga
	for d in decks:
		var p := Vector2(x,z)
		if Geometry2D.get_closest_point_to_segment(p,d[0],d[1]).distance_to(p) < d[2]: g = maxf(g,d[3])
	return maxf(g,DECK_Y) if DOCK.has_point(Vector2(x,z)) else g

func wave(x: float, z: float) -> float:
	var t := Time.get_ticks_msec()*0.001
	return sin(x*0.35+t*1.1)*0.035+sin(z*0.55-t*0.8)*0.025

func water_level(x: float, z: float) -> float:
	var sw := Sumbar.water(x,z)
	if sw > -900.0: return sw+wave(x,z)
	if lake_d(Vector2(x,z)) < 68.0: return -2.0+wave(x,z)
	if at_sea(x,z,80.0): return SEA_Y+wave(x,z)
	return -999.0

func depth_at(x: float, z: float) -> float: return water_level(x,z)-ground(x,z)

# tujuan di ujung jalan cabang: [nama, posisi, tinggi, radius datar, radius lereng, sudut pangkal di lingkar dalam]
const ZONES := [
	["Bukit Bintang",Vector2(100,-200),52.0,22.0,150.0,-1.1],
	["Puncak Angin",Vector2(60,360),21.0,18.0,100.0,1.15],
	["Hutan Pinus",Vector2(-230,-230),8.0,16.0,55.0,3.93],
	["Padang Ilalang",Vector2(230,230),4.0,80.0,150.0,0.785]]
var branches: Array = []  # [PackedVector2Array]
var branch_grid := {}
var datar := []  # [pusat, tinggi] tanah rata untuk tempat indah
var terjun_ujung := Vector2.INF; var terjun_arah := Vector2.ZERO
var jalur_baru := []; var tinggi_cabang := []  # Phase 11: [indeks cabang, nama, jenis aspal, saung]

var native = null  # JpTerrain dari Rust; null = pakai GDScript

func setup_native() -> void:
	if not ClassDB.class_exists("JpTerrain"): return
	var n = ClassDB.instantiate("JpTerrain")
	for key in branch_grid:
		for s in branch_grid[key]: n.add_segment(key,s[0],s[1],s[2],s[3])
	native = n

func build_branches() -> void:
	if not branches.is_empty(): return
	for n in ZONES.size():
		var z: Array = ZONES[n]
		var a: float = z[5]
		var from := Vector2(cos(a),sin(a))*rr(a)
		var to: Vector2 = z[1]
		var side := (to-from).normalized().orthogonal()
		var bend := (hash2(n,7)-0.5)*90.0  # berkelok, sama di semua HP
		var count := int(from.distance_to(to)/7.0)+1
		var line := PackedVector2Array(); var hs := []
		for i in count+1:
			var t := float(i)/count
			var zig: float = [24.0,20.0,0.0,0.0][n]  # kelokan memperpanjang jalan gunung
			line.append(from.lerp(to,t)+side*(sin(t*TAU)*sin(t*PI)*bend+sin(t*TAU*2.0)*zig))
			hs.append(0.0)
		# tinggi mengikuti panjang jalan sebenarnya, bukan jarak lurus
		var total := 0.0; var run := [0.0]
		for i in count:
			total += line[i].distance_to(line[i+1]); run.append(total)
		for i in count+1:
			var u: float = clampf((run[i]-8.0)/(total-8.0-12.0),0.0,1.0)  # datar dulu di pertigaan
			hs[i] = lerpf(ry(a),z[2],lerpf(u,smoothstep(0.0,1.0,u),0.15))
		branches.append(line); tinggi_cabang.append(hs)
		for i in count: add_seg(line[i],line[i+1],hs[i],hs[i+1],n)

	var link := PackedVector2Array(); var hs := []  # jalan masuk Danau Ranau
	var side := (LINK_B-LINK_A).normalized().orthogonal()
	for i in 101:
		var t := i/100.0
		link.append(LINK_A.lerp(LINK_B,t)+side*sin(t*TAU*1.5)*sin(t*PI)*45.0)
		hs.append(lerpf(1.2,ry(0.0),t)+11.0*pow(sin(t*PI),2.0))
	branches.append(link)
	for i in 100: add_seg(link[i],link[i+1],hs[i],hs[i+1],ZONES.size())
	for r in Sumbar.side_roads():
		var sline: PackedVector2Array = r[0]; var heights: Array = r[1]
		branches.append(sline)
		for k in sline.size()-1: add_seg(sline[k],sline[k+1],heights[k],heights[k+1],branches.size())
	var up: PackedVector2Array = Sumbar.road_line()  # jalan ke Ranah Minang
	var base_y: float = ry(PI/2.0); var climbed := 0.0
	branches.append(up)
	var total := 0.0
	for i in up.size()-1: total += up[i].distance_to(up[i+1])
	for i in up.size()-1:
		var y0: float = lerpf(base_y,Sumbar.TOP,smoothstep(0.0,1.0,clampf(climbed/900.0,0.0,1.0)))
		climbed += up[i].distance_to(up[i+1])
		var y1: float = lerpf(base_y,Sumbar.TOP,smoothstep(0.0,1.0,clampf(climbed/900.0,0.0,1.0)))
		# ujung utara turun halus ke lingkar Danau Bawah
		var end_y: float = Sumbar.LAKES[1][2]+1.5
		y0 = lerpf(y0,end_y,smoothstep(0.0,1.0,1.0-clampf((total-climbed+up[i].distance_to(up[i+1])-25.0)/130.0,0.0,1.0)))
		y1 = lerpf(y1,end_y,smoothstep(0.0,1.0,1.0-clampf((total-climbed-25.0)/130.0,0.0,1.0)))
		add_seg(up[i],up[i+1],y0,y1,branches.size())
	# Punggung Bukit dan Kebun menyambung jalan buntu; Hutan memotong antara lingkar dalam dan luar
	var ia: int = branches[2].size()-15; var ib: int = branches[0].size()-15
	var ja: Vector2 = branches[2][ia]; var jb: Vector2 = branches[0][ib]
	var arah := (jb-ja).normalized().orthogonal()
	if arah.y > 0.0: arah = -arah  # melengkung menjauhi danau
	tambah_jalur(ja,jb,tinggi_cabang[2][ia],tinggi_cabang[0][ib],arah*40.0,18.0,8.0,["Jalur Punggung Bukit",3,"Puncak Pandang"])
	var ka: int = branches[1].size()-15; var kb: int = branches[3].size()-15
	tambah_jalur(branches[1][ka],branches[3][kb],tinggi_cabang[1][ka],tinggi_cabang[3][kb],Vector2(25,25),10.0,0.0,["Jalur Kebun",1,"Saung Kebun"])
	var ha: Vector2 = Vector2(cos(4.1),sin(4.1))*rr(4.1); var hb: Vector2 = Vector2(cos(4.35),sin(4.35))*r2(4.35)
	tambah_jalur(ha,hb,ry(4.1),ry(4.35),(hb-ha).normalized().orthogonal()*50.0,22.0,4.0,["Jalur Hutan",5,"Saung Hutan"])
	# jalan kecil dari tengah Jalur Hutan menuju air terjun tersembunyi
	var hutan: PackedVector2Array = branches[jalur_baru.back()[0]]
	var pangkal := hutan[hutan.size()/2]
	terjun_ujung = pangkal+Vector2(-48,36); terjun_arah = (terjun_ujung-pangkal).normalized()
	var yt := (ry(4.1)+ry(4.35))*0.5+4.0
	tambah_jalur(pangkal,terjun_ujung,yt,yt-1.0,Vector2(0,8),5.0,0.0,["Air Terjun Tersembunyi",5,"Air Terjun"])
	for t in [[1.2,710.0,"Pasar Senja"],[5.6,690.0,"Taman Bunga"],[5.9,680.0,"Kolam Teratai"],[0.1,800.0,"Hutan Bambu"]]:
		var sudut: float = t[0]; var arah_t := Vector2(cos(sudut),sin(sudut))
		var y0 := ry(sudut)+1.0
		datar.append([arah_t*float(t[1]),y0])
		tambah_jalur(arah_t*rr(sudut),arah_t*(float(t[1])-23.0),ry(sudut),y0,arah_t.orthogonal()*14.0,6.0,0.0,["Jalan "+t[2],1,t[2]])
	setup_native()

func tambah_jalur(a: Vector2, b: Vector2, ya: float, yb: float, lengkung: Vector2, liku: float, bukit: float, info: Array) -> void:
	var jalur := PackedVector2Array(); var jh := []
	var ruas := int(a.distance_to(b)/6.0)+1
	var samping := (b-a).normalized().orthogonal()
	for i in ruas+1:
		var t := float(i)/ruas
		jalur.append(a.lerp(b,t)+lengkung*sin(t*PI)+samping*(sin(t*TAU*3.0)*sin(t*PI)*liku))
		jh.append(lerpf(ya,yb,smoothstep(0.08,0.92,t))+bukit*pow(sin(t*PI),2.0))
	jalur_baru.append([branches.size()]+info)
	branches.append(jalur)
	for i in ruas: add_seg(jalur[i],jalur[i+1],jh[i],jh[i+1],branches.size())

func branch_dist(p: Vector2) -> float:
	var d := 999.0
	for s in branch_grid.get(Vector2i(floori(p.x/64),floori(p.y/64)),[]):
		d = minf(d,Geometry2D.get_closest_point_to_segment(p,s[0],s[1]).distance_to(p))
	return d
