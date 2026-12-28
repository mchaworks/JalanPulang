extends RefCounted
# Phase 10.3: tempat singgah, dermaga pancing, gorong-gorong, dan patok reflektor di Danau Ranau.
# Semua masuk batch milik ranah_wisata (tanpa draw call per benda).
const SUDUT := [0.9, 2.15, -2.05, -0.95]
const AIR := -2.0

# titik di sisi danau yang berjarak minimal `jarak` meter dari jalan
static func _tepi(game, t: float, jarak: float) -> Vector2:
	var d: float = game.LAKE_ROAD
	while d > 62.0:
		var p: Vector2 = game.lake_point(t,d)
		if game.road_dist(p.x,p.y) >= jarak: return p
		d -= 0.25
	return Vector2.INF

# dipanggil SEBELUM pohon ditanam supaya pandangan ke danau terbuka
static func lahan(game) -> void:
	var spots := []
	for t in SUDUT:
		var p := _tepi(game,t,9.0)
		if p == Vector2.INF or game.hgt(p.x,p.y) < AIR+0.4 or game.cleared(p,4.0) or game.ranau_paved(p): continue
		spots.append([p,t])
		var ke: Vector2 = (game.LAKE-p).normalized()
		for i in 3: game.add_clearing(p+ke*i*5.0,5.0)
	game.set_meta("pandang",spots)
	for j in game.jalur_baru: game.add_clearing(_titik_saung(game,j)[0],7.0)
	for d in game.datar: game.add_clearing(d[0],31.0)
	for k in 8: game.add_clearing(game.terjun_ujung+game.terjun_arah*k*3.5,11.0)

# di tengah tiap jalur baru, 9 m dari as jalan: [posisi, arah menjauhi jalan]
static func _titik_saung(game, j: Array) -> Array:
	var jp: PackedVector2Array = game.branches[j[0]]
	var i: int = jp.size()/2
	var n: Vector2 = (jp[i+1]-jp[i]).normalized().orthogonal()
	return [jp[i]+n*9.0,n]

static func build(w) -> void:
	var game = w.game
	var spots: Array = game.get_meta("pandang",[])
	for i in spots.size():
		var p: Vector2 = spots[i][0]
		var ke: Vector2 = (game.LAKE-p).normalized()
		var yaw := atan2(ke.x,ke.y)
		var at: Vector3 = w.ground_at(p.x,p.y)
		if i%2 == 0: _saung(w,at,yaw)
		else: _anjungan(w,at,yaw)
		w.sign_(p.x-ke.x*2.0+ke.y*3.0,p.y-ke.y*2.0-ke.x*3.0,["Tepi Ranau","Pandang Seminung"][i%2],2.0)
		for k in 14:  # semak, batu, dan ranting di sekeliling, bagian depan tetap terbuka
			var a: float = yaw+PI*0.45+k*0.11*PI+game.hash2(k,i)*0.2
			var q: Vector2 = p+Vector2(sin(a),cos(a))*(4.2+game.hash2(k,i+9)*2.0)
			if game.road_dist(q.x,q.y) < 6.0: continue
			var g: Vector3 = w.ground_at(q.x,q.y)
			if k%3 == 0: w.put(w.ball,g,Vector3(1.1,0.7,0.9)*(0.6+game.hash2(k,3)),"7f7b70",a)
			elif k == 7: w.put(w.box,g,Vector3(2.4,0.14,0.16),"5a4330",a,Vector3(0,0.08,0))
			else: w.put(w.ball,g,Vector3(1.2,0.9,1.2)*(0.6+game.hash2(k,4)*0.7),["3f6b34","567d38","4a7040"][k%3],a,Vector3(0,0.25,0))
	for j in game.jalur_baru:
		var titik := _titik_saung(game,j)
		var p: Vector2 = titik[0]; var n: Vector2 = titik[1]
		_saung(w,w.ground_at(p.x,p.y),atan2(n.x,n.y))
		w.sign_(p.x-n.x*3.0,p.y-n.y*3.0,j[3],2.0)
	var terjun := preload("res://scripts/world/air_terjun_hutan.gd").new()
	terjun.game = game; game.add_child(terjun)
	var indah := preload("res://scripts/world/tempat_indah.gd").new()
	indah.game = game; game.add_child(indah)
	_dermaga(w,1.55)
	_dermaga(w,-1.5)
	_jalan(w)

static func _bangku(w, at: Vector3, yaw: float, off: Vector3) -> void:
	w.put(w.box,at,Vector3(1.8,0.1,0.5),"a9825a",yaw,off+Vector3(0,0.5,0))
	w.put(w.box,at,Vector3(1.8,0.35,0.08),"96704a",yaw,off+Vector3(0,0.88,-0.26))
	for x in [-0.75,0.75]: w.put(w.box,at,Vector3(0.12,0.9,0.45),"4a3320",yaw,off+Vector3(x,0.25,-0.05))

static func _saung(w, at: Vector3, yaw: float) -> void:
	w.put(w.box,at,Vector3(4.2,1.2,3.4),"8a857a",yaw,Vector3(0,-0.5,0))  # pondasi batu
	for x in [-1.9,1.9]:
		for z in [-1.5,1.5]: w.put(w.box,at,Vector3(0.18,2.5,0.18),"6b4a30",yaw,Vector3(x,1.35,z))
	w.put(w.prism,at,Vector3(5.0,1.2,4.2),"7d4632",yaw,Vector3(0,3.2,0))
	_bangku(w,at,yaw,Vector3(0,0.1,-0.9))
	w.block(at.x,at.z,1.0,0.4,yaw)

static func _anjungan(w, at: Vector3, yaw: float) -> void:
	w.put(w.box,at,Vector3(5.0,1.4,3.6),"85807a",yaw,Vector3(0,-0.62,0))
	for k in 10: w.put(w.box,at,Vector3(0.47,0.08,3.6),["8b6844","7c5b3b"][k%2],yaw,Vector3(-2.25+k*0.5,0.1,0))
	for x in [-2.4,-1.2,0.0,1.2,2.4]: w.put(w.box,at,Vector3(0.14,1.1,0.14),"5a4330",yaw,Vector3(x,0.6,1.75))
	for y in [0.7,1.12]: w.put(w.box,at,Vector3(4.95,0.09,0.1),"a9825a",yaw,Vector3(0,y,1.75))
	_bangku(w,at,yaw,Vector3(-1.0,0.1,-0.8))

static func _dermaga(w, t: float) -> void:
	var game = w.game
	var d := 80.0
	var p: Vector2 = game.lake_point(t,d)
	while d > 50.0 and game.hgt(p.x,p.y) > AIR:
		d -= 0.25; p = game.lake_point(t,d)
	if d <= 50.0 or game.road_dist(p.x,p.y) < 7.0: return
	var ke: Vector2 = (game.LAKE-p).normalized()
	var a := p-ke*3.0
	var b := p+ke*9.0
	var yaw := atan2(ke.x,ke.y)
	var y: float = game.DECK_Y
	if game.hgt(a.x,a.y) > y+0.5: a = p-ke
	var n := int(a.distance_to(b)/0.55)
	for i in n+1:
		var q := a.lerp(b,float(i)/n)
		var at := Vector3(q.x,y-0.06,q.y)
		w.put(w.box,at,Vector3(2.0,0.12,0.5),["83603f","72503a","8d6b48"][i%3],yaw)
		if i%5 == 0:
			for x in [-0.9,0.9]:
				w.put(w.box,at,Vector3(0.2,3.2,0.2),"4a3320",yaw,Vector3(x,-1.2,0))
				w.put(w.box,at,Vector3(0.12,0.9,0.12),"72503a",yaw,Vector3(x,0.45,0))
	var m := (a+b)*0.5
	w.put(w.box,Vector3(m.x,y+0.82,m.y),Vector3(0.08,0.08,a.distance_to(b)),"a9825a",yaw,Vector3(-0.9,0,0))
	game.decks.append([a,b,1.0,y])

static func _jalan(w) -> void:
	var game = w.game
	for i in 90:
		var t := i*TAU/90.0
		if absf(wrapf(t,-PI,PI)) < 0.5: continue  # area dermaga utama dibiarkan
		var p := _tepi(game,t,5.6)
		if p == Vector2.INF or game.ranau_paved(p): continue
		var ke: Vector2 = (game.LAKE-p).normalized()
		var yaw := atan2(ke.x,ke.y)
		var at: Vector3 = w.ground_at(p.x,p.y)
		if i%15 == 7:  # gorong-gorong: dinding batu, mulut gelap, saluran turun ke danau
			w.put(w.box,at,Vector3(2.4,0.9,0.4),"8d897e",yaw,Vector3(0,-0.1,0))
			w.put(w.box,at,Vector3(0.9,0.5,0.06),"1c1d1a",yaw,Vector3(0,-0.2,0.22))
			w.put(w.box,at,Vector3(2.6,0.12,0.5),"a5a094",yaw,Vector3(0,0.4,0))
			for k in range(1,8):
				var q := p+ke*(k*0.8)
				var g: Vector3 = w.ground_at(q.x,q.y)
				if g.y < AIR: break
				for x in [-0.55,0.55]: w.put(w.box,g,Vector3(0.28,0.22,0.85),"77736a",yaw,Vector3(x,0.04,0))
		elif i%2 == 0:
			w.put(w.box,at,Vector3(0.12,0.9,0.12),"e8e6dc",yaw,Vector3(0,0.4,0))
			w.put(w.box,at,Vector3(0.13,0.16,0.13),"d9433a",yaw,Vector3(0,0.72,0))
