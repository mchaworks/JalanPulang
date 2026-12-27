extends Node3D
# Kehidupan Danau Ranau: peta kedalaman air, keramba, perahu wisata, bambu, kelapa, tikar, gerobak.
# Komponen berdiri sendiri (bukan bagian rantai inheritance); memakai pembangun aset milik game.

var game
const MAP_ORIGIN := Vector2(-320,-155)  # sudut bidang air; samakan dengan shader air
const MAP_SIZE := Vector2(300,490)
var depth_image: Image
var cruisers := []  # [perahu, fase, laju]
var people := []
var spots: Array[Vector2] = []  # benda di darat, untuk tes penempatan

func _ready() -> void:
	bake_depth()
	pulau_marisa(Vector2(-250,130))
	keramba(Vector2(-190,-30))
	keramba(Vector2(-220,200))
	tourist_boats()
	bamboo_groves()
	coconuts()
	picnic()
	cart(Vector2(-14,95.6))

# pulau kecil di tengah danau, seperti Pulau Marisa
func pulau_marisa(mid: Vector2) -> void:
	for e in [[Vector3(19,1.1,13.5),-2.35,"c2ad7a"],[Vector3(16,2.8,11),-2.3,"3f6b2c"]]:
		var bola := SphereMesh.new(); bola.radius = 1.0; bola.height = 2.0
		var o: MeshInstance3D = game.inst(bola,game.mat(Color(e[2])))
		o.scale = e[0]; o.position = Vector3(mid.x,e[1],mid.y)
	var pohon := [[],[],[]]
	for i in 26:
		var u := Vector2.from_angle(i*2.4)*sqrt((i+0.5)/26.0)*0.85
		var y := -2.3+2.8*sqrt(1.0-u.length_squared())-0.25
		var k: float = 0.55+game.hash2(i,191)*0.45
		var jenis := 2 if u.length() > 0.65 else i%2
		pohon[jenis].append([Transform3D(Basis(Vector3.UP,i*1.7).scaled(Vector3.ONE*k),Vector3(mid.x+u.x*16.0,y,mid.y+u.y*11.0)),Color.WHITE])
	for j in 3:
		var mesh: ArrayMesh = game.broad(j*2) if j < 2 else game.palm(0)
		game.batch(mesh,game.tree_mat(),pohon[j],"",0,900.0)

func bake_depth() -> void:
	var w := 128; var h := 208
	var px := PackedByteArray(); px.resize(w*h)
	for y in h:
		for x in w:
			var p := MAP_ORIGIN+MAP_SIZE*Vector2((x+0.5)/w,(y+0.5)/h)
			var ground: float = game.hgt(p.x,p.y)
			px[y*w+x] = int(clampf((-2.0-ground)/2.0,0.0,1.0)*255.0)
	depth_image = Image.create_from_data(w,h,false,Image.FORMAT_L8,px)
	game.water_mat.set_shader_parameter("depth_map",ImageTexture.create_from_image(depth_image))
	game.water_mat.set_shader_parameter("has_depth",1.0)

func add(list: Array, at: Vector3, size: Vector3, color: String, yaw := 0.0) -> void:
	game.part(list,at,yaw,Vector3.ZERO,size,color)

func plain() -> StandardMaterial3D:
	var m: StandardMaterial3D = game.mat(Color.WHITE,true)
	return m

# keramba jaring apung: bingkai bambu, pelampung drum, gubuk jaga
func keramba(mid: Vector2) -> void:
	var list := []
	for i in range(-1,2):
		var along := i*3.2
		add(list,Vector3(mid.x+along,-1.86,mid.y),Vector3(0.18,0.14,6.4),"a88a50")
		add(list,Vector3(mid.x,-1.86,mid.y+along),Vector3(6.4,0.14,0.18),"a88a50")
	for x in [-3.2,0.0,3.2]:
		for z in [-3.2,0.0,3.2]:
			add(list,Vector3(mid.x+x,-2.0,mid.y+z),Vector3(0.55,0.3,0.55),"2f5c8a")
	for x in [-1.0,1.0]:
		for z in [-0.9,0.9]: add(list,Vector3(mid.x+4.6+x,-1.2,mid.y+z),Vector3(0.12,1.4,0.12),"72503a")
	add(list,Vector3(mid.x+4.6,-1.86,mid.y),Vector3(2.4,0.14,2.2),"83603f")
	add(list,Vector3(mid.x+4.6,-0.4,mid.y),Vector3(2.7,0.2,2.5),"8a3f2c")
	for k in range(-6,7):  # jaring
		add(list,Vector3(mid.x+k*0.5,-1.93,mid.y),Vector3(0.015,0.015,6.3),"3a4a3c")
		add(list,Vector3(mid.x,-1.93,mid.y+k*0.5),Vector3(6.3,0.015,0.015),"3a4a3c")
	for x: float in [-3.2,0.0,3.2]:
		for z: float in [-3.2,3.2]: add(list,Vector3(mid.x+x,-1.6,mid.y+z),Vector3(0.1,0.65,0.1),"a88a50")
	for k in 3: add(list,Vector3(mid.x+4.0+k*0.5,-1.6,mid.y-0.6),Vector3(0.42,0.35,0.55),"d8cfa8",k*0.4)
	game.batch(game.bulat(),game.bulat_mat(true),list,"",0,500.0)
	game.round_blocks.append([mid,4.6])

func boat_mesh(paint: String) -> ArrayMesh:
	var box := func(size: Vector3, at: Vector3, c: String) -> Array:
		var m := BoxMesh.new(); m.size = size
		return [m,at,c]
	var parts := [box.call(Vector3(1.3,0.32,4.2),Vector3(0,0.08,0),"7a4a2c"),
		box.call(Vector3(0.8,0.3,0.8),Vector3(0,0.14,2.4),paint),box.call(Vector3(0.8,0.3,0.8),Vector3(0,0.14,-2.4),paint),
		box.call(Vector3(1.6,0.08,2.6),Vector3(0,1.75,-0.3),paint)]
	for x in [-0.66,0.66]:
		parts.append(box.call(Vector3(0.12,0.22,4.2),Vector3(x,0.34,0),paint))
		for z in [-1.5,0.9]: parts.append(box.call(Vector3(0.07,1.5,0.07),Vector3(x,1.0,z),"72503a"))
	for z: float in [-1.2,-0.3,0.6]: parts.append(box.call(Vector3(1.15,0.07,0.24),Vector3(0,0.42,z),"a9825a"))
	for x: float in [-0.68,0.68]:
		parts.append(box.call(Vector3(0.06,0.05,2.6),Vector3(x,0.72,-0.3),"e8e2d0"))
		for z: float in [-1.1,-0.3,0.5]: parts.append(box.call(Vector3(0.04,0.3,0.04),Vector3(x,0.57,z),"e8e2d0"))
		for z: float in [-0.7,0.2]:  # pelampung
			parts.append(box.call(Vector3(0.09,0.3,0.3),Vector3(x*1.08,0.45,z),"e8642a"))
			parts.append(box.call(Vector3(0.1,0.12,0.12),Vector3(x*1.09,0.45,z),"f4efe2"))
	parts.append(box.call(Vector3(0.04,0.7,0.04),Vector3(0,0.65,2.55),"72503a"))
	parts.append(box.call(Vector3(0.02,0.14,0.34),Vector3(0,0.93,2.38),"c8382e"))
	parts.append(box.call(Vector3(0.02,0.14,0.34),Vector3(0,0.79,2.38),"f4efe2"))
	parts.append(box.call(Vector3(0.34,0.38,0.34),Vector3(0,0.35,-2.85),"2e2e30"))  # motor tempel
	parts.append(box.call(Vector3(0.07,0.55,0.07),Vector3(0,0.0,-2.95),"a8adb2"))
	var mesh: ArrayMesh = game.compose(parts)
	return mesh

# perahu wisata berkeliling; posisinya dari jam, jadi sama di semua HP
func tourist_boats() -> void:
	for i in 2:
		var boat := Node3D.new(); add_child(boat)
		var hull := MeshInstance3D.new(); hull.mesh = boat_mesh(["c8382e","2f8a8a"][i]); hull.cast_shadow = 0
		hull.visibility_range_end = 600.0; boat.add_child(hull)
		for k in 3:
			var mesh: ArrayMesh = game.person(1,(i+k)%4)
			var o: MultiMeshInstance3D = game.solo(mesh,Color(game.SHIRT[(i*3+k*2)%8]),boat)
			o.position = Vector3(0,0.05,-1.1+k*0.9); o.visibility_range_end = 220.0
			people.append(o)
		cruisers.append([boat,i*PI,0.022+i*0.004])
		game.boats.append(boat)  # ikut bergoyang bersama perahu lain

func boat_spot(angle: float, lane: int) -> Vector2:
	return game.LAKE+Vector2(cos(angle)*(58.0-lane*16.0),sin(angle)*(105.0-lane*24.0))

func bamboo() -> ArrayMesh:
	var parts := []
	for k in 8:
		var base := Vector3(cos(k*2.4),0,sin(k*2.4))*(0.12+k*0.09)
		var top: Vector3 = base*2.6+Vector3.UP*(5.0+game.hash2(k,7)*2.5)
		parts.append(game.limb(base,top,0.09,["8a9a3c","a0a84a","70862f"][k%3]))
		for n in 3:
			var at := base.lerp(top,0.68+n*0.16)
			parts.append([game.ball(0.55-n*0.1,0.45),at,["5a8a34","6f9a3c","4a7a2c"][(k+n)%3]])
	var mesh: ArrayMesh = game.compose(parts)
	return mesh

func bamboo_groves() -> void:
	var list := []
	for i in 46:
		var t := wrapf(i*TAU/46.0+game.hash2(i,171)*0.08,-PI,PI)
		if absf(t) < 0.4 or game.hash2(i,172) < 0.4: continue
		var p: Vector2 = game.lake_point(t,64.0+game.hash2(i,173)*4.0)
		var y: float = game.hgt(p.x,p.y)
		if y < -1.6 or game.road_dist(p.x,p.y) < 7.0 or game.branch_dist(p) < 9.0: continue
		var size: float = 0.75+game.hash2(i,174)*0.5
		list.append([Transform3D(Basis(Vector3.UP,game.hash2(i,175)*TAU).scaled(Vector3.ONE*size),Vector3(p.x,y-0.15,p.y)),Color.WHITE])
		game.trees[Vector2i(floori(p.x/4),floori(p.y/4))] = p
		game.add_box(p,0.0,Vector2(0.4,0.4),5.0)
		spots.append(p)
	var mesh := bamboo()
	game.batch(mesh,game.tree_mat(),list,"detail")

func coconuts() -> void:
	var lists := [[],[]]
	var n := 0
	for p in [Vector2(-36,56),Vector2(-41,70),Vector2(-37,108),Vector2(-33,126),Vector2(-20,132),Vector2(-42,48)]:
		var y: float = game.hgt(p.x,p.y)
		if y < -1.8: continue
		lists[n%2].append([Transform3D(Basis(Vector3.UP,game.hash2(n,181)*TAU),Vector3(p.x,y-0.1,p.y)),Color.WHITE])
		game.round_blocks.append([p,0.4]); spots.append(p)
		n += 1
	for v in 2:
		var mesh: ArrayMesh = game.palm(v)
		game.batch(mesh,game.tree_mat(),lists[v],"",0,500.0)

func picnic() -> void:
	var list := []
	var n := 0
	for p in [Vector2(-33,105),Vector2(-21,122),Vector2(-34,70)]:
		var y: float = game.ground(p.x,p.y)
		add(list,Vector3(p.x,y+0.04,p.y),Vector3(2.4,0.05,1.8),["c8382e","2f5c8a","5a8a5a"][n%3])
		add(list,Vector3(p.x,y+0.13,p.y),Vector3(0.45,0.14,0.3),"d9a53f")  # bekal
		for k in 3:
			var q := Vector3(p.x+sin(k*2.1+n)*0.55,y,p.y+cos(k*2.1+n)*0.55)
			add(list,q+Vector3.UP*0.075,Vector3(0.24,0.02,0.24),"f4f4ee")
			add(list,q+Vector3(0.18,0.12,0),Vector3(0.08,0.12,0.08),"9fc4d8")
		for k in 3:
			var a: float = k*2.1+n
			var at := Vector3(p.x+sin(a)*1.15,y,p.y+cos(a)*1.15)
			add(list,at+Vector3.UP*0.5,Vector3(0.4,0.08,0.4),"8a6038",a)
			add(list,at+Vector3.UP*0.24,Vector3(0.12,0.46,0.12),"4a3320",a)
			var mesh: ArrayMesh = game.person(1,(n+k)%4)
			var holder := Node3D.new(); add_child(holder); holder.position = at; holder.rotation.y = a+PI
			var o: MultiMeshInstance3D = game.solo(mesh,Color(game.SHIRT[(n*3+k)%8]),holder)
			people.append(o)
		game.round_blocks.append([p,1.5]); spots.append(p)
		n += 1
	game.batch(game.bulat(),game.bulat_mat(true),list,"clutter")

# gerobak jajanan dengan lampu
func cart(p: Vector2) -> void:
	var y: float = game.ground(p.x,p.y)
	var list := []; var glow := []
	var at := Vector3(p.x,y,p.y)
	add(list,at+Vector3(0,0.65,0),Vector3(1.6,0.7,0.8),"2f6b45")
	add(list,at+Vector3(0,1.55,0),Vector3(1.5,0.55,0.7),"9fc4d8")
	add(list,at+Vector3(0,2.15,0),Vector3(2.0,0.12,1.2),"c8382e")
	for x in [-0.75,0.75]:
		add(list,at+Vector3(x,1.6,0),Vector3(0.06,1.1,0.06),"d8d8d4")
		add(list,at+Vector3(x*0.8,0.3,0.45),Vector3(0.55,0.55,0.1),"222222")
	for k in 6: add(list,at+Vector3(-0.835+k*0.334,2.04,0.62),Vector3(0.334,0.2,0.04),"f4efe2" if k%2 == 0 else "c8382e")
	for k in 5: add(list,at+Vector3(-0.56+k*0.28,1.4,0.36),Vector3(0.16,0.16,0.04),"b4773c")  # bakso di etalase
	add(list,at+Vector3(1.05,0.9,0),Vector3(0.55,0.06,0.08),"d8d8d4")  # gagang dorong
	for k in 4: add(list,at+Vector3(-0.55+k*0.2,1.06,0.33),Vector3(0.15,0.07,0.15),"f4f4ee")  # mangkuk
	for k in 3:
		add(list,at+Vector3(0.35+k*0.13,1.12,0.33),Vector3(0.07,0.2,0.07),["c0281e","3a2016","e0a92e"][k])
		add(list,at+Vector3(0.35+k*0.13,1.245,0.33),Vector3(0.035,0.05,0.035),"f4f4ee")
	add(list,at+Vector3(-0.45,1.92,0),Vector3(0.42,0.2,0.42),"a8adb2")  # panci
	add(list,at+Vector3(-0.45,2.04,0),Vector3(0.46,0.04,0.46),"d8d8d4")
	for k in 4: add(list,at+Vector3(-1.15,0.16+(k/3)*0.27,-0.28+(k%3)*0.29),Vector3(0.27,0.3,0.27),"5a7a2c",k*0.7)  # kelapa
	for x: float in [-0.6,0.5]:  # bangku plastik
		add(list,at+Vector3(x,0.45,1.15),Vector3(0.36,0.06,0.36),"2f5c8a")
		for i: float in [-0.13,0.13]:
			for j: float in [-0.13,0.13]: add(list,at+Vector3(x+i,0.21,1.15+j),Vector3(0.05,0.43,0.05),"2f5c8a")
	add(glow,at+Vector3(0,1.98,0.3),Vector3(0.22,0.14,0.14),"ffc066")
	game.batch(game.bulat(),game.bulat_mat(true),list,"clutter")
	game.batch(BoxMesh.new(),game.lamp_mat,glow,"clutter")
	game.round_blocks.append([p,1.1]); spots.append(p)
	game.sign_at(at+Vector3.UP*2.6,"Bakso & Es Kelapa")

var murk_now := -1.0
var people_out := true

func _process(_dt: float) -> void:
	var now := fmod(Time.get_unix_time_from_system(),100000.0)
	# perahu wisata ada di danau: tidak perlu dihitung saat pemain jauh di utara
	var near: bool = Vector2(game.cam.position.x,game.cam.position.z).distance_to(game.LAKE) < 700.0
	for i in cruisers.size():
		var c: Array = cruisers[i]
		var boat: Node3D = c[0]
		boat.visible = near
		if not near: continue
		var angle: float = c[1]+now*c[2]
		var p := boat_spot(angle,i); var next := boat_spot(angle+0.02,i)
		boat.position.x = p.x; boat.position.z = p.y
		boat.rotation.y = atan2(next.x-p.x,next.y-p.y)
	var out: bool = int(game.day_t/game.DAY_STEP) < 5 and game.weather != 2
	if out != people_out:
		people_out = out
		for o in people: o.visible = out
	# nilai yang sama tidak perlu ditulis ulang ke shader tiap frame
	var murk := clampf(maxf(game.fog_mix,game.rain_mix*0.8),0.0,1.0)
	if absf(murk-murk_now) > 0.01:
		murk_now = murk
		game.water_mat.set_shader_parameter("murk",murk)
