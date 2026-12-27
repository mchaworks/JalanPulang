# Gerbang masuk, jalan setapak, dan daftar tempat wisata.
const S := preload("res://scripts/world/sumbar.gd")

# [nama, pusat, radius kunjungan]
static func spots(game) -> Array:
	var list: Array = [["Nagari Gadang",S.NAGARI,30.0],
		["Air Terjun Sianok",Vector2(22,S.river_z(22.0)-21.0),10.0],
		["Lobang Jepang",Vector2(-222,S.river_z(-222.0)-36.0),10.0],
		["Camping Ngarai",Vector2(-183,S.river_z(-183.0)+27.0),12.0],
		["Resto Apung",Vector2(190,1960),14.0],
		["Dermaga Ateh",Vector2(-190,1890),18.0],
		["Kebun Teh",Vector2(-120,1880),20.0],
		["Danau Ranau",Vector2(game.camp.x,game.camp.z),30.0]]
	var sea: Vector3 = game.road_point(game.SEA_A,game.r2(game.SEA_A))
	list.append(["Pantai Senja",Vector2(sea.x,sea.z),35.0])
	for zone in game.ZONES: list.append([zone[0],zone[1],20.0])
	return list

static func kosong(game, p: Vector2, r: float) -> bool:
	if S.water(p.x,p.y) > -900.0: return false
	for i in range(floori((p.x-r)/8.0),floori((p.x+r)/8.0)+1):
		for j in range(floori((p.y-r)/8.0),floori((p.y+r)/8.0)+1):
			for b in game.box_grid.get(Vector2i(i,j),[]):
				var c: Vector2 = b[0]; var half: Vector2 = b[2]
				if p.distance_to(c) < r+maxf(half.x,half.y): return false
	for b in game.round_blocks:
		var c: Vector2 = b[0]; var rad: float = b[1]
		if p.distance_to(c) < r+rad: return false
	return true

# titik gerbang paling dekat jalan yang kedua tiang dan setapaknya bebas halangan
static func gate_at(game, c: Vector2, near_r: float, far_r: float, stop: float) -> Vector2:
	var best := Vector2.INF; var score := INF
	for ring in 4:
		var radius := lerpf(near_r,far_r,ring/3.0)
		for i in 32:
			var p := c+Vector2.from_angle(i*TAU/32.0)*radius
			var road: float = game.road_dist(p.x,p.y)
			if road < 7.5 or road >= score: continue
			var d := (c-p).normalized(); var side := Vector2(d.y,-d.x)*2.6
			var h1: float = game.hgt(p.x+side.x,p.y+side.y)
			var h2: float = game.hgt(p.x-side.x,p.y-side.y)
			var hc: float = game.hgt(c.x,c.y)
			if absf(h1-h2) > 0.8 or absf((h1+h2)*0.5-hc) > 5.0: continue
			if not kosong(game,p+side,0.6) or not kosong(game,p-side,0.6): continue
			var ok := true
			var run := 0.0
			while ok and run < radius-stop:
				ok = kosong(game,p+d*run,1.4)
				run += 2.0
			if ok: best = p; score = road
	return best

# titik di jalan lurus dan rata dekat tempat wisata; [titik, arah jalan, jarak tiang dari as]
static func di_jalan(game, paths: Array, c: Vector2, r: float, sudah: Array) -> Array:
	var hasil := []; var skor := INF
	for id in paths.size():
		var p: PackedVector2Array = paths[id]
		for i in range(3,p.size()-3):
			var a := p[i]; var jarak := a.distance_to(c)
			var nilai := absf(jarak-(r+12.0))
			if jarak < r or jarak > r+45.0 or nilai >= skor: continue
			var d := (p[i+1]-p[i-1]).normalized()
			if (a-p[i-3]).normalized().dot((p[i+3]-a).normalized()) < 0.97: continue
			if sudah.any(func(q): return a.distance_to(q) < 60.0): continue
			var lebar: float = float(game.HALF[game.road_type(id,a)])+2.0
			var muat := true
			var tinggi := []
			for sisi: float in [-lebar,lebar]:
				var q := a+Vector2(d.y,-d.x)*sisi
				if game.road_dist(q.x,q.y) < lebar-0.6 or not kosong(game,q,0.8): muat = false
				tinggi.append(game.hgt(q.x,q.y))
			if not muat or absf(tinggi[0]-tinggi[1]) > 1.0: continue
			hasil = [a,d,lebar]; skor = nilai
	return hasil

static func build(w) -> void:
	var game = w.game
	var paths: Array = game.road_net()
	var list: Array = spots(game)
	var sudah := []
	for n in [0,1,2,3,4,5,6]:
		var label: String = list[n][0]
		var g := di_jalan(game,paths,list[n][1],minf(list[n][2],30.0),sudah)
		if g.is_empty():
			print("gapura dilewati: ",label)
			continue
		var p: Vector2 = g[0]; var d: Vector2 = g[1]; var lebar: float = g[2]
		sudah.append(p)
		var side := Vector2(d.y,-d.x); var yaw := atan2(d.x,d.y)
		var top: float = game.hgt(p.x,p.y)
		for k: float in [-lebar,lebar]:
			var q := p+side*k
			var at: Vector3 = w.ground_at(q.x,q.y)
			top = maxf(top,at.y)
			w.put(w.box,at,Vector3(1.2,0.5,1.2),"77736a",yaw,Vector3(0,0.15,0))
			w.put(w.box,at,Vector3(0.9,0.5,0.9),"9b968a",yaw,Vector3(0,0.6,0))
			w.put(w.box,at,Vector3(0.55,5.6,0.55),"6b4a30",yaw,Vector3(0,3.4,0))
			for y: float in [1.2,4.9]: w.put(w.box,at,Vector3(0.68,0.16,0.68),"c9a24a",yaw,Vector3(0,y,0))
			w.put(w.glow,at,Vector3(0.3,0.4,0.3),"ffd6a0",yaw,Vector3(0,3.2,0.45))
			w.block(q.x,q.y,0.45,0.45,yaw)
			game.add_clearing(q,2.5)
		var mid := Vector3(p.x,top+5.9,p.y)
		var bentang := lebar*2.0+0.8
		w.put(w.box,mid,Vector3(bentang,0.3,0.45),"6b4a30",yaw,Vector3(0,-0.35,0))
		w.put(w.box,mid,Vector3(bentang,0.7,0.3),"23352c",yaw,Vector3(0,0.15,0))
		w.put(w.box,mid,Vector3(bentang,0.1,0.36),"c9a24a",yaw,Vector3(0,0.55,0))
		w.gonjong(mid+Vector3(0,0.65,0),yaw,bentang+1.2,1.6,1.3)
		game.sign_at(mid-Vector3.UP*0.85,label)
