extends RefCounted
# Bangunan dan properti wisata Ranah Minang. Semua kotak/prisma/kubah digabung per petak (hemat draw call).
const S := preload("res://scripts/world/sumbar.gd")

static func build(g) -> void:
	var box := []; var roof := []; var dome := []
	var add := func(list: Array, at: Vector3, yaw: float, off: Vector3, size: Vector3, col: String, tilt := 0.0):
		var turn := Basis(Vector3.UP,yaw)
		list.append([Transform3D(turn*Basis(Vector3.BACK,tilt)*Basis.from_scale(size),at+turn*off),Color(col)])
	var spot := func(x: float, z: float, r: float) -> Vector3:
		if r > 0.0: g.round_blocks.append([Vector2(x,z),r])
		return Vector3(x,g.footing(x,z,maxf(r,1.0)),z)
	var house := func(at: Vector3, yaw: float, w: float, d: float, wall: String, top: String):
		g.add_clearing(Vector2(at.x,at.z),maxf(w,d)*0.5+1.5)
		add.call(box,at,yaw,Vector3(0,0.2,0),Vector3(w+1.0,0.5,d+1.0),"8a857a")
		add.call(box,at,yaw,Vector3(0,1.8,0),Vector3(w,2.8,d),wall)
		add.call(roof,at,yaw,Vector3(0,4.1,0),Vector3(w+1.2,1.8,d+1.4),top)
		add.call(box,at,yaw,Vector3(0,1.4,d/2+0.03),Vector3(1.1,2.0,0.1),"3b2414")
		for sx in [-0.3,0.3]: add.call(box,at,yaw,Vector3(w*sx,2.0,d/2+0.03),Vector3(1.2,0.9,0.1),"bfe0e8")
	var rail := func(at: Vector3, w: float, z: float):
		add.call(box,at,0.0,Vector3(0,1.1,z),Vector3(w,0.12,0.12),"c9a15a")
		for i in int(w/1.5)+1: add.call(box,at,0.0,Vector3(-w/2+i*1.5,0.6,z),Vector3(0.12,1.1,0.12),"7a5a34")
	# Panorama Ngarai: rumah gadang, dek pandang, warung payung, parkiran, bangku
	var dz: float = S.river_z(18.0)-70.0
	var deck := Vector3(18.0,g.hgt(18.0,dz-4.5),dz)  # menjorok di bibir ngarai
	for sx in [-8.0,-4.0,0.0,4.0,8.0]:  # lantai di atas tanah tertinggi, tidak tertimbun
		for sz in [-4.5,0.0,4.5]: deck.y = maxf(deck.y,g.hgt(18.0+sx,dz+sz))
	for sx in [-7.5,0.0,7.5]:
		for sz in [-4.0,4.0]:  # tiang sampai menancap di tanah
			var t: float = deck.y-g.hgt(18.0+sx,dz+sz)+1.0
			add.call(box,deck,0.0,Vector3(sx,-t*0.5,sz),Vector3(0.4,t,0.4),"5a4330")
	add.call(box,deck,0.0,Vector3(0,0.15,0),Vector3(16,0.3,9),"a9825a"); rail.call(deck,16.0,4.4)
	for i in 3:
		house.call(spot.call(48.0+i*9.0,1571.0+i*7.0,3.4),-0.6,5.0,4.0,["d9c7a0","9fc0b0","d8a890"][i],"9a3b2e")
		var u: Vector3 = spot.call(-20.0-i*6.0,1588.0,0.0)
		add.call(box,u,0.0,Vector3(0,1.2,0),Vector3(0.1,2.4,0.1),"555555")
		add.call(dome,u,0.0,Vector3(0,2.5,0),Vector3(2.8,0.9,2.8),["c0392b","2e7bc4","e0a92e"][i])
		add.call(box,u,0.0,Vector3(1.2,0.5,0),Vector3(1.4,0.15,0.6),"7a5a34")
	# gerbang selamat datang di awal kelok
	var gate: Vector3 = spot.call(S.road_line()[3].x,S.road_line()[3].y,0.0)
	for sx in [-7.0,7.0]:
		add.call(box,gate,0.0,Vector3(sx,3.0,0),Vector3(1.0,6.0,1.0),"8e2f22")
		add.call(roof,gate,0.0,Vector3(sx,7.0,0),Vector3(3.0,2.0,2.0),"24211f")
	add.call(box,gate,0.0,Vector3(0,5.8,0),Vector3(14,0.9,0.5),"d9a62e")
	# dasar ngarai: saung sawah dan jembatan gantung
	for x in [-60.0,-130.0,-210.0,-300.0]:
		var h: Vector3 = spot.call(x,S.river_z(x)+22.0,0.0)
		for sx in [-1.2,1.2]:
			for sz in [-1.0,1.0]: add.call(box,h,0.0,Vector3(sx,1.0,sz),Vector3(0.15,2.0,0.15),"6b4a30")
		add.call(box,h,0.0,Vector3(0,0.8,0),Vector3(2.8,0.15,2.4),"a9825a"); add.call(roof,h,0.0,Vector3(0,2.6,0),Vector3(3.6,1.1,3.0),"8a7340")
	var br := Vector3(-160,11.0,S.river_z(-160.0))
	for i in range(-16,17): add.call(box,br,0.0,Vector3(0,1.3-absf(i)*0.02,i*1.1),Vector3(2.2,0.15,1.0),"8a6236")
	g.decks.append([Vector2(br.x,br.z-17.6),Vector2(br.x,br.z+17.6),1.2,br.y+1.2])
	for sx in [-1.1,1.1]:
		add.call(box,br,0.0,Vector3(sx,1.7,0),Vector3(0.08,0.08,35),"444444")
		for sz in [-17.5,17.5]: add.call(box,br,0.0,Vector3(sx,1.0,sz),Vector3(0.3,4.0,0.3),"5a4330")
	# Danau Ateh: dermaga, perahu, vila, gazebo
	var lake: Array = S.LAKES[0]; var c: Vector2 = lake[0]; var lv: float = lake[2]
	var pier := Vector3(c.x,lv+0.4,c.y-lake[1]*1.15*S.lake_warp(0,-PI/2)-4.0)
	for i in 18:
		add.call(box,pier,0.0,Vector3(0,0,i*2.0),Vector3(3.0,0.25,2.0),"9a7248")
		for sx in [-1.4,1.4]: add.call(box,pier,0.0,Vector3(sx,-2.0,i*2.0),Vector3(0.25,4.4,0.25),"5a4330")
	g.decks.append([Vector2(pier.x,pier.z-1.0),Vector2(pier.x,pier.z+35.0),1.5,pier.y+0.12])
	for i in 5:
		var a := PI*1.18+i*0.16; var q := c+Vector2(cos(a),sin(a))*186.0
		house.call(spot.call(q.x,q.y,4.0),atan2(c.x-q.x,c.y-q.y),7.0,5.0,"e6dcc4","2f5f66" if i%2 == 0 else "9a3b2e")
	mosque(g,add,box,dome)
	pickers(g,add,box,roof)
	trails(g); guards(g,add,box)
	# pabrik teh
	var tea: Vector3 = spot.call(-70.0,1862.0,9.0)
	house.call(tea,0.0,16.0,8.0,"d8d8d0","7a2f28"); add.call(box,tea,0.0,Vector3(6,6.0,0),Vector3(0.9,5.0,0.9),"777777")
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.9
	g.batch(BoxMesh.new(),m,box,"detail"); g.batch(PrismMesh.new(),m,roof,"detail")
	var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; ball.radial_segments = 12; ball.rings = 6
	g.batch(ball,m,dome,"detail")
	for s in [["Panorama Ngarai",30.0,1648.0],["Dermaga Danau Ateh",c.x,c.y-140.0],["Masjid Danau Bawah",112.0,1887.0],["Pabrik Teh",-70.0,1854.0]]:
		g.sign_at(Vector3(s[1],g.hgt(s[1],s[2])+3.2,s[2]),s[0],true)

static func mosque(g, add: Callable, box: Array, dome: Array) -> void:
	var at := Vector3(S.MOSQUE.x,S.TOP,S.MOSQUE.y)
	var wall := "f1f0e8"; var green := "1f7a55"; var gold := "d9a62e"
	var part := func(off: Vector3, size: Vector3, col: String, hit := false):
		add.call(box,at,0.0,off,size,col)
		if hit: g.add_box(Vector2(at.x+off.x,at.z+off.z),0.0,Vector2(size.x,size.z)*0.5,5.0)
	part.call(Vector3(0,-0.45,-1.0),Vector3(18,1.1,17),"b9b4a6")  # lantai dan teras
	part.call(Vector3(0,0.12,0),Vector3(15.4,0.06,13.4),"17603f")  # karpet
	for i in 6: part.call(Vector3(0,0.16,-4.6+i*1.9),Vector3(14.6,0.02,0.12),gold)  # garis saf
	part.call(Vector3(0,2.6,7.0),Vector3(16,5,0.4),wall,true)
	for sx in [-1.0,1.0]:
		part.call(Vector3(sx*8.0,2.6,0),Vector3(0.4,5,14.4),wall,true)
		part.call(Vector3(sx*4.9,2.6,-7.0),Vector3(6.2,5,0.4),wall,true)  # depan, pintu di tengah
		for z in [-4.0,0.0,4.0]:
			for face in [-0.22,0.22]: part.call(Vector3(sx*8.0+face,2.4,z),Vector3(0.05,2.0,1.4),"7fc4c9")
		for z in [-2.5,2.5]:
			part.call(Vector3(sx*3.8,2.6,z),Vector3(0.45,5,0.45),"e4d9b8",true)
			part.call(Vector3(sx*3.8,0.4,z),Vector3(0.7,0.5,0.7),gold)
		part.call(Vector3(sx*9.4,5.0,-7.6),Vector3(1.2,10,1.2),wall,true)
		add.call(dome,at,0.0,Vector3(sx*9.4,10.2,-7.6),Vector3(2.0,2.6,2.0),green)
	part.call(Vector3(0,4.4,-7.0),Vector3(3.6,1.4,0.42),green)  # ambang pintu
	part.call(Vector3(0,5.3,0),Vector3(17,0.5,15.4),green)  # atap
	part.call(Vector3(0,5.9,0),Vector3(8,0.8,8),wall)
	var cap := SphereMesh.new(); cap.radius = 3.7; cap.height = 4.2; cap.is_hemisphere = true  # setengah bola, tidak menembus plafon
	g.inst(cap,g.mat(Color(gold))).position = at+Vector3(0,6.3,0)
	part.call(Vector3(0,10.3,0),Vector3(0.15,1.6,0.15),gold)
	part.call(Vector3(0,1.7,6.76),Vector3(2.4,3.2,0.08),green)  # mihrab
	add.call(dome,at,0.0,Vector3(0,3.3,6.76),Vector3(2.4,1.8,0.1),green)
	for sx in [-1.35,1.35]: part.call(Vector3(sx,1.8,6.7),Vector3(0.18,3.4,0.14),gold)
	part.call(Vector3(3.2,0.6,6.2),Vector3(1.4,1.0,1.0),"6b4224",true)  # mimbar
	part.call(Vector3(3.2,1.5,6.6),Vector3(1.4,1.0,0.2),"6b4224")
	for i in 4:  # tempat wudu
		part.call(Vector3(10.6,0.9,-2.0+i*1.3),Vector3(0.5,0.12,0.12),"9aa0a6")
	part.call(Vector3(11.0,0.6,0),Vector3(0.3,1.2,5.4),"8fb8c0",true)
	mosque_detail(g,add,box,dome,at)
	var lamp := OmniLight3D.new(); lamp.position = at+Vector3(0,4.0,0); lamp.omni_range = 13.0
	lamp.light_color = Color("ffe2b0"); lamp.light_energy = 0.8; g.add_child(lamp)
	g.decks.append([Vector2(at.x-3.0,at.z),Vector2(at.x+3.0,at.z),7.0,at.y+0.15])

# pemetik teh bercaping di lorong petik
static func pickers(g, add: Callable, box: Array, roof: Array) -> void:
	for i in 14:
		var x: float = -42.0*(1+i%7)+0.8
		var z: float = 1830.0+g.hash2(i,9)*44.0
		var at := Vector3(x,g.hgt(x,z),z)
		add.call(box,at,0.0,Vector3(0,0.9,0),Vector3(0.45,0.9,0.3),["c0392b","2e7bc4","8e44ad"][i%3])
		add.call(box,at,0.0,Vector3(0,1.5,0),Vector3(0.3,0.3,0.3),"a8704a")
		add.call(box,at,0.0,Vector3(0,1.0,-0.28),Vector3(0.5,0.6,0.3),"8a6a35")
		add.call(roof,at,0.0,Vector3(0,1.8,0),Vector3(0.9,0.3,0.9),"d8b866")

static func trails(g) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	for to: Vector2 in S.PATHS:
		var from: Vector2 = S.near_road(g,to)
		var side := (to-from).normalized().orthogonal()*1.6
		var n := maxi(1,int(from.distance_to(to)/2.0))
		for i in n:
			var row := []
			for t in [float(i)/n,float(i+1)/n]:
				for sg in [-1.0,1.0]:
					var q: Vector2 = from.lerp(to,t)+side*sg
					row.append(Vector3(q.x,g.hgt(q.x,q.y)+0.12,q.y))
			g.quad(st,row[0],row[1],row[2],row[3],Color("a8946c").darkened(0.08*(i%2)))
	g.inst(st.commit(),g.mat(Color.WHITE,true))

# pagar pengaman hanya di sisi jalan yang berjurang
# tiang menapak tanah, palang miring mengikuti tanjakan, menyambung dari tiang ke tiang
static func guards(g, _add: Callable, box: Array) -> void:
	var lines: Array = [S.road_line()]
	for r in S.side_roads(): lines.append(r[0])
	for line: PackedVector2Array in lines:
		for sg in [-1.0,1.0]:
			var run: Array = []
			var left := 0.0
			for i in line.size()-1:
				var d := line[i+1]-line[i]; var len_ := d.length()
				if len_ < 0.05: continue
				while left < len_:
					var p := line[i]+d*(left/len_); left += 3.0
					var out: Vector2 = d.orthogonal().normalized()*sg
					var q := p+out*6.6; var far := p+out*22.0
					if q.y < 965.0 or g.road_dist(q.x,q.y) < 6.2 or S.water(q.x,q.y) > -900.0 or g.hgt(far.x,far.y) > g.hgt(p.x,p.y)-5.0:
						rail_run(box,run); run = []
					else: run.append(Vector3(q.x,maxf(g.hgt(q.x,q.y),g.road_info(q.x,q.y).y-0.45),q.y))
				left -= len_
			rail_run(box,run)

static func rail_run(box: Array, run: Array) -> void:
	if run.size() < 4: return
	for i in run.size():
		box.append([Transform3D(Basis.from_scale(Vector3(0.22,2.2,0.22)),run[i]+Vector3.DOWN*0.05),Color("e8e8e2")])
		if i == 0: continue
		var a: Vector3 = run[i-1]+Vector3.UP*0.85; var b: Vector3 = run[i]+Vector3.UP*0.85
		if a.distance_to(b) > 5.0: continue
		var turn := Basis.looking_at(b-a,Vector3.UP)
		box.append([Transform3D(turn*Basis.from_scale(Vector3(0.1,0.28,a.distance_to(b)+0.05)),(a+b)*0.5),Color("c0392b" if i%2 == 0 else "e8e8e2")])

static func mosque_detail(g, add: Callable, box: Array, dome: Array, at: Vector3) -> void:
	var white := "f1f0e8"; var green := "1f7a55"; var gold := "d9a62e"; var stone := "cfc8b4"
	var part := func(off: Vector3, size: Vector3, col: String, tilt := 0.0): add.call(box,at,0.0,off,size,col,tilt)
	var orb := func(off: Vector3, size: Vector3, col: String): add.call(dome,at,0.0,off,size,col)
	var arch := func(c: Vector3, rx: float, ry: float, col: String):
		for i in 10:
			var p := Vector2(cos(PI*i/10.0)*rx,sin(PI*i/10.0)*ry); var q := Vector2(cos(PI*(i+1)/10.0)*rx,sin(PI*(i+1)/10.0)*ry)
			var m := (p+q)*0.5
			part.call(c+Vector3(m.x,m.y,0),Vector3(p.distance_to(q)+0.06,0.18,0.18),col,(q-p).angle())
	# serambi: tiang, lengkung, atap, dan lisplang emas
	for x in [-7.8,-5.0,-2.2,2.2,5.0,7.8]:
		part.call(Vector3(x,2.1,-9.2),Vector3(0.35,3.9,0.35),white)
		part.call(Vector3(x,0.35,-9.2),Vector3(0.6,0.5,0.6),gold); part.call(Vector3(x,3.1,-9.2),Vector3(0.55,0.2,0.55),gold)
		g.add_box(Vector2(at.x+x,at.z-9.2),0.0,Vector2(0.2,0.2),4.0)
	for a in [[-6.4,1.4],[-3.6,1.4],[0.0,2.2],[3.6,1.4],[6.4,1.4]]: arch.call(Vector3(a[0],3.1,-9.2),a[1],0.9,gold)
	part.call(Vector3(0,4.25,-8.4),Vector3(16.6,0.35,2.6),green)
	part.call(Vector3(0,4.05,-9.7),Vector3(16.6,0.14,0.08),gold)
	# pintu dan jendela berbingkai lengkung
	arch.call(Vector3(0,3.0,-7.25),1.7,0.95,gold)
	for x in [-6.4,-3.8,3.8,6.4]:
		part.call(Vector3(x,1.9,-7.23),Vector3(1.3,1.9,0.06),"3f8f9a")
		orb.call(Vector3(x,2.85,-7.23),Vector3(1.3,1.1,0.08),"3f8f9a")
		arch.call(Vector3(x,2.85,-7.3),0.75,0.65,gold)
		for dx in [-0.72,0.0,0.72]: part.call(Vector3(x+dx,1.9,-7.3),Vector3(0.1,1.9,0.08),gold)
		part.call(Vector3(x,0.9,-7.32),Vector3(1.7,0.14,0.2),stone)
	# ornamen tepi atap: pita emas dan mahkota kecil
	for z in [-7.72,7.72]:
		part.call(Vector3(0,5.05,z),Vector3(17.1,0.14,0.08),gold)
		for i in 17: orb.call(Vector3(-8.0+i,5.75,z*0.98),Vector3(0.45,0.7,0.25),white)
	for x in [-8.52,8.52]:
		part.call(Vector3(x,5.05,0),Vector3(0.08,0.14,15.5),gold)
		for i in 14: orb.call(Vector3(x*0.98,5.75,-6.5+i),Vector3(0.25,0.7,0.45),white)
	# kubah: cincin, jendela tambur, bulan sabit, empat kubah kecil
	part.call(Vector3(0,6.33,0),Vector3(8.3,0.14,8.3),gold)
	for x in [-2.7,-0.9,0.9,2.7]:
		for z in [-4.03,4.03]: part.call(Vector3(x,5.9,z),Vector3(0.7,0.5,0.06),"3f8f9a")
	orb.call(Vector3(0,9.0,0),Vector3(0.6,0.6,0.6),gold)
	for i in 14:
		var a := PI*0.75+i*PI*1.5/13.0
		orb.call(Vector3(cos(a)*0.55,11.5+sin(a)*0.55,0),Vector3.ONE*(0.1+0.14*sin(PI*i/13.0)),gold)
	for x in [-6.2,6.2]:
		for z in [-5.6,5.6]:
			part.call(Vector3(x,5.85,z),Vector3(1.8,0.6,1.8),white); orb.call(Vector3(x,6.2,z),Vector3(1.7,1.9,1.7),green)
			orb.call(Vector3(x,7.3,z),Vector3(0.25,0.5,0.25),gold)
	# menara: cincin, balkon, jendela, ujung emas
	for x in [-9.4,9.4]:
		for y in [1.2,3.6,6.0]: part.call(Vector3(x,y,-7.6),Vector3(1.45,0.18,1.45),gold)
		part.call(Vector3(x,8.3,-7.6),Vector3(2.1,0.2,2.1),stone)
		for dx in [-0.95,0.95]:
			for dz in [-0.95,0.95]: part.call(Vector3(x+dx,8.75,-7.6+dz),Vector3(0.12,0.8,0.12),gold)
			part.call(Vector3(x+dx,9.15,-7.6),Vector3(0.1,0.1,2.0),gold); part.call(Vector3(x,9.15,-7.6+dx),Vector3(2.0,0.1,0.1),gold)
		for y in [2.4,4.8,7.2]: orb.call(Vector3(x,y,-8.22),Vector3(0.45,0.9,0.08),"2f5f52")
		orb.call(Vector3(x,11.8,-7.6),Vector3(0.3,0.9,0.3),gold)
	# anak tangga, lampu taman
	for i in 3: part.call(Vector3(0,0.0-i*0.22,-9.8-i*0.45),Vector3(6.0,0.2,0.5),stone)
	for x in [-3.6,3.6]:
		for z in [-10.8,-13.8]:
			part.call(Vector3(x,0.7,z),Vector3(0.12,1.6,0.12),"3a3f44"); orb.call(Vector3(x,1.65,z),Vector3(0.42,0.42,0.42),"ffe9a8")
	# dalam: rak Al-Qur'an, jam, lampu gantung, pita dinding
	for x in [-6.5,6.5]:
		part.call(Vector3(x,0.8,6.65),Vector3(2.0,1.3,0.3),"6b4224")
		for i in 8: part.call(Vector3(x-0.8+i*0.23,1.05,6.47),Vector3(0.14,0.5,0.08),["1f7a55","7a2f28","24486e"][i%3])
	orb.call(Vector3(0,4.55,6.72),Vector3(0.8,0.8,0.1),gold); orb.call(Vector3(0,4.55,6.66),Vector3(0.62,0.62,0.1),"ffffff")
	part.call(Vector3(0,4.65,6.6),Vector3(0.05,0.24,0.03),"222222")
	part.call(Vector3(0,3.9,6.76),Vector3(15.6,0.12,0.06),gold)
	for x in [-7.77,7.77]: part.call(Vector3(x,3.9,0),Vector3(0.06,0.12,13.6),gold)
	part.call(Vector3(0,4.5,0),Vector3(0.05,1.1,0.05),gold)
	for i in 10: orb.call(Vector3(cos(i*TAU/10.0)*0.9,3.95,sin(i*TAU/10.0)*0.9),Vector3(0.24,0.3,0.24),"ffe9a8")
