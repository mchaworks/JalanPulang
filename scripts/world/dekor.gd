# Pojok wisata bertema, ditata simetris di tiap tempat pada peta.
const G := preload("res://scripts/world/gapura.gd")
const WARNA := ["c0392b","2e7bc4","e0a92e","2f8a5a","8e44ad","e8e8e2"]

# prop: [daftar (0 kotak, 1 atap, 2 bola), posisi, ukuran, warna]
static func taruh(out: Array, xf: Transform3D, o: Vector3, s: Vector3, c: String, k := 0) -> void:
	out[k].append([xf*Transform3D(Basis.from_scale(s),o),Color(c)])

static func aman(game, p: Vector2) -> bool:
	if game.road_dist(p.x,p.y) < 9.0 or game.on_river(p.x,p.y) or game.at_sea(p.x,p.y,8.0): return false
	if game.lake_d(p) <= 68.0 or game.paved(p) or game.ranau_paved(p): return false
	return G.kosong(game,p,6.5)

# seluruh tapak pelataran (10 x 8 m), bukan cuma titik tengahnya, bebas dari jalan setapak
static func bersih(game, p: Vector2) -> bool:
	for r: Rect2 in game.RANAU_BERSIH:
		if r.grow(6.5).has_point(p): return false
	for x: float in [-6.0,-3.0,0.0,3.0,6.0]:
		for z: float in [-6.0,-3.0,0.0,3.0,6.0]:
			var q := p+Vector2(x,z)
			if game.paved(q) or game.ranau_paved(q): return false
	return true

# lahan datar kosong paling dekat dengan pusat tempat
static func cari(game, c: Vector2) -> Vector2:
	for ketat: bool in [true,false]:  # cadangan aturan lama, supaya tidak ada tempat yang hilang
		for ring in (16 if ketat else 9):
			for i in 24:
				var p := c+Vector2.from_angle(i*TAU/24.0)*(6.0+ring*5.0)
				if not aman(game,p) or (ketat and not bersih(game,p)): continue
				var lo := INF; var hi := -INF
				for d: Vector2 in [Vector2.ZERO,Vector2(5,5),Vector2(-5,5),Vector2(5,-5),Vector2(-5,-5)]:
					var h: float = game.hgt(p.x+d.x,p.y+d.y)
					lo = minf(lo,h); hi = maxf(hi,h)
				if hi-lo < 0.7: return p
	return Vector2.INF

static func isi(out: Array, xf: Transform3D, nama: String, n: int) -> void:
	# perlengkapan yang sama di semua tempat: lampu, bangku, tong sampah, pot bunga, papan info
	for x: float in [-4.3,4.3]:
		for z: float in [-3.3,3.3]:
			taruh(out,xf,Vector3(x,0.25,z),Vector3(0.7,0.5,0.7),"9a5b3a")
			taruh(out,xf,Vector3(x,0.7,z),Vector3(0.8,0.6,0.8),"3f7a34",2)
			taruh(out,xf,Vector3(x,1.05,z),Vector3(0.35,0.3,0.35),WARNA[n%5],2)
		taruh(out,xf,Vector3(x,1.4,0),Vector3(0.14,2.8,0.14),"3d3a36")
		taruh(out,xf,Vector3(x,2.9,0),Vector3(0.35,0.35,0.35),"ffd6a0",2)
		var bx := x*0.6
		taruh(out,xf,Vector3(bx,0.45,1.6),Vector3(1.8,0.1,0.5),"987451")
		taruh(out,xf,Vector3(bx,0.85,1.33),Vector3(1.8,0.45,0.08),"987451")
		for k: float in [-0.7,0.7]: taruh(out,xf,Vector3(bx+k,0.22,1.6),Vector3(0.1,0.44,0.4),"4a3320")
		taruh(out,xf,Vector3(x*0.93,0.45,-1.8),Vector3(0.5,0.9,0.5),"2f6a4a" if x < 0 else "c99a2e")
	for x: float in [-1.3,1.3]: taruh(out,xf,Vector3(x,0.9,-3.5),Vector3(0.14,1.8,0.14),"6b4a30")
	taruh(out,xf,Vector3(0,1.6,-3.5),Vector3(2.8,1.1,0.12),"23352c")
	if nama.contains("Pantai"):  # payung dan kursi jemur
		for i in 3:
			var x := -2.6+i*2.6
			taruh(out,xf,Vector3(x,1.2,-1.2),Vector3(0.1,2.4,0.1),"e8e2d0")
			taruh(out,xf,Vector3(x,2.5,-1.2),Vector3(2.2,0.6,2.2),WARNA[i],1)
			taruh(out,xf,Vector3(x,0.35,-0.4),Vector3(0.8,0.15,1.7),WARNA[i+1])
			for z: float in [-1.1,0.3]: taruh(out,xf,Vector3(x,0.15,z),Vector3(0.7,0.3,0.1),"6b4a30")
	elif nama.contains("Ranau") or nama.contains("Resto") or nama.contains("Dermaga"):  # loket perahu dan pelampung
		taruh(out,xf,Vector3(-1.8,0.7,-1.8),Vector3(2.2,1.4,1.4),"b9794a")
		taruh(out,xf,Vector3(-1.8,2.4,-1.8),Vector3(2.8,0.9,2.0),"2e7bc4",1)
		for x: float in [-2.8,-0.8]: taruh(out,xf,Vector3(x,1.6,-1.2),Vector3(0.1,1.2,0.1),"6b4a30")
		for i in 5:
			taruh(out,xf,Vector3(0.6+i*0.6,0.9,-2.0),Vector3(0.5,0.7,0.2),"e2564a" if i%2 else "f4f4ee",2)
		taruh(out,xf,Vector3(1.8,0.5,-2.0),Vector3(3.2,0.08,0.1),"6b4a30")
		for x: float in [0.3,3.3]: taruh(out,xf,Vector3(x,0.45,-2.0),Vector3(0.1,0.9,0.1),"6b4a30")
	elif nama.contains("Teh"):  # keranjang petik teh berbaris
		for i in 6:
			var x := -2.5+i
			taruh(out,xf,Vector3(x,0.35,-1.6),Vector3(0.7,0.7,0.7),"b08a50")
			taruh(out,xf,Vector3(x,0.75,-1.6),Vector3(0.65,0.35,0.65),"4f8a34",2)
			taruh(out,xf,Vector3(x,0.2,-0.4),Vector3(0.8,0.28,0.8),"d8b866",1)
	elif nama.contains("Camping"):  # tumpukan kayu bakar dan meja
		for i in 9:
			taruh(out,xf,Vector3(-2.6+(i%3)*0.35,0.18+(i/3)*0.32,-1.8),Vector3(0.3,0.3,1.4),"6b4a2f")
		taruh(out,xf,Vector3(1.4,0.8,-1.4),Vector3(2.6,0.12,1.2),"a9825a")
		for x: float in [0.3,2.5]: taruh(out,xf,Vector3(x,0.4,-1.4),Vector3(0.12,0.8,1.0),"4a3320")
	elif nama.contains("Nagari") or nama.contains("Desa") or nama.contains("Kota"):  # lapak suvenir dan marawa
		for x: float in [-2.2,2.2]:
			taruh(out,xf,Vector3(x,0.55,-1.6),Vector3(2.0,1.1,1.0),"a9825a")
			taruh(out,xf,Vector3(x,2.3,-1.6),Vector3(2.6,0.7,1.6),"c0392b" if x < 0 else "e0a92e",1)
			for k: float in [-1.0,1.0]: taruh(out,xf,Vector3(x+k,1.0,-1.6),Vector3(0.1,2.0,0.1),"6b4a2f")
			for i in 4: taruh(out,xf,Vector3(x-0.6+i*0.4,1.25,-1.4),Vector3(0.3,0.3,0.3),WARNA[i],2)
		for i in 3:
			var x := -0.7+i*0.7
			taruh(out,xf,Vector3(x,1.8,-2.8),Vector3(0.07,3.6,0.07),"8a7a55")
			taruh(out,xf,Vector3(x+0.18,2.6,-2.8),Vector3(0.3,1.8,0.04),["1c1c1c","c0392b","f1c40f"][i])
	else:  # spot foto: bingkai besar menghadap pemandangan
		for x: float in [-1.8,1.8]: taruh(out,xf,Vector3(x,1.5,-1.4),Vector3(0.25,3.0,0.25),"e0a92e")
		for y: float in [0.7,3.0]: taruh(out,xf,Vector3(0,y,-1.4),Vector3(3.85,0.25,0.25),"e0a92e")
		for i in 7: taruh(out,xf,Vector3(-1.5+i*0.5,3.3,-1.4),Vector3(0.3,0.3,0.3),WARNA[i%5],2)

static func build(game) -> void:
	var out: Array = [[],[],[]]
	var list: Array = G.spots(game)
	list[7][1] = Vector2(-40,87)  # Danau Ranau: kemah belum tentu sudah dipasang
	for d: Array in [["Desa Sukamaju",0.15],["Kota Lama",0.95]]:
		var r: Vector3 = game.road_point(d[1],game.r2(d[1]))
		list.append([d[0],Vector2(r.x,r.z),20.0])
	for n in list.size():
		var nama: String = list[n][0]; var c: Vector2 = list[n][1]
		var p := cari(game,c)
		if p == Vector2.INF:
			print("dekor dilewati: ",nama)
			continue
		# bagian depan (+z) menghadap jalan
		var g := Vector2(game.road_dist(p.x-1,p.y)-game.road_dist(p.x+1,p.y),game.road_dist(p.x,p.y-1)-game.road_dist(p.x,p.y+1))
		var d := g.normalized() if g.length() > 0.05 else (c-p).normalized()
		var yaw := atan2(d.x,d.y)
		var turn := Basis(Vector3.UP,yaw)
		var top := -INF
		for x: float in [-5.0,0.0,5.0]:
			for z: float in [-4.0,0.0,4.0]:
				var q: Vector3 = turn*Vector3(x,0,z)
				top = maxf(top,game.hgt(p.x+q.x,p.y+q.z))
		var xf := Transform3D(turn,Vector3(p.x,top+0.15,p.y))
		taruh(out,xf,Vector3(0,-1.25,0),Vector3(10,2.5,8),"b7ab93")
		for x: float in [-4.9,4.9]: taruh(out,xf,Vector3(x,0.01,0),Vector3(0.2,0.04,7.8),"8a5a40")
		var along := Vector2(d.y,-d.x)
		game.decks.append([p-along*2.0,p+along*2.0,3.8,top+0.17])
		game.add_clearing(p,7.0)
		isi(out,xf,nama,n)
		game.sign_at(xf*Vector3(0,2.6,-3.4),nama)
		for q: Vector3 in [Vector3(-1.8,0,-1.5),Vector3(1.8,0,-1.5)]:
			var w: Vector3 = xf*q
			game.add_box(Vector2(w.x,w.z),yaw,Vector2(0.9,0.6),3.0)
	var orb := SphereMesh.new(); orb.radius = 0.5; orb.height = 1.0; orb.radial_segments = 10; orb.rings = 5
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	game.batch(game.bulat(),game.bulat_mat(true),out[0],"",0,420.0)
	game.batch(PrismMesh.new(),game.atap_mat(true),out[1],"",0,500.0)
	game.batch(orb,m,out[2],"",0,300.0)
