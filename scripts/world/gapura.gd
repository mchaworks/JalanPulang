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

static func build(w) -> void:
	var game = w.game
	# [indeks spots(), radius gerbang min, maks, setapak berhenti sejauh ini dari pusat]
	var plan: Array = [[0,40.0,56.0,30.0],[1,12.0,26.0,7.0],[2,10.0,22.0,6.0],[3,16.0,28.0,9.0],
		[4,8.0,18.0,3.0],[5,8.0,18.0,3.0],[6,10.0,22.0,4.0]]
	var list: Array = spots(game)
	for n in plan:
		var spot: Array = list[n[0]]
		var label: String = spot[0]; var c: Vector2 = spot[1]
		var p := gate_at(game,c,n[1],n[2],n[3])
		if p == Vector2.INF:
			print("gapura dilewati: ",label)
			continue
		var d := (c-p).normalized(); var side := Vector2(d.y,-d.x)
		var yaw := atan2(d.x,d.y)
		var top := 0.0
		for k: float in [-2.6,2.6]:
			var q := p+side*k
			var at: Vector3 = w.ground_at(q.x,q.y)
			top = maxf(top,at.y) if top != 0.0 else at.y
			w.put(w.box,at,Vector3(0.8,0.6,0.8),"9b968a",yaw,Vector3(0,0.2,0))
			w.put(w.box,at,Vector3(0.42,4.0,0.42),"6b4a30",yaw,Vector3(0,2.0,0))
			w.put(w.glow,at,Vector3(0.3,0.3,0.3),"ffd6a0",yaw,Vector3(0,2.6,-0.36))
			w.block(q.x,q.y,0.3,0.3,yaw)
		var mid := Vector3(p.x,top+3.8,p.y)
		w.put(w.box,mid,Vector3(5.8,0.7,0.25),"23352c",yaw)
		w.gonjong(mid+Vector3(0,0.4,0),yaw,6.4,1.4,0.8)
		game.sign_at(mid-Vector3(d.x,0,d.y)*0.4,label)
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
		var length := p.distance_to(c)-float(n[3])
		var parts := maxi(1,ceili(length/1.5))
		for i in parts:
			var row: Array = []
			for f: float in [float(i)/parts,float(i+1)/parts]:
				var m := p+d*(length*f)
				for e: float in [-1.4,1.4]:
					var q := m+side*e
					var y: float = game.mesh_height(q.x,q.y)
					row.append(Vector3(q.x,y+0.14,q.y))
			game.quad(st,row[0],row[1],row[2],row[3],Color("b7ab93").darkened(0.08*(i%2)))
			game.add_clearing(p+d*(length*float(i)/parts),2.6)
		game.inst(st.commit(),game.mat(Color.WHITE,true))
