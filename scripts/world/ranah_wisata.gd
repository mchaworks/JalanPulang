extends Node3D
# Keramaian Ranah Minang: sungai + air terjun, Nagari Gadang + Jam Gadang, perahu wisata,
# resto apung, warung kelok, camping, sawah, pengendara lain, burung dan layangan.
const S := preload("res://scripts/world/sumbar.gd")
const Merge := preload("res://scripts/perf/mesh_merge.gd")
const WARNA := ["c0392b","2e7bc4","e0a92e","2f8a5a","8e44ad","e8e8e2"]

var game
var box := []; var prism := []; var ball := []
var glow := []; var kabel := []
var boats := []; var riders := []; var birds := []; var kites := []; var flames := []; var hands := []
var waters: Array[ShaderMaterial] = []
var t := 0.0; var sync_t := 0.0

func _ready() -> void:
	sungai(); air_terjun(); danau(); nagari(); warung_kelok(); ngarai(); bundaran(); jalanan(); langit()
	preload("res://scripts/world/gapura.gd").build(self)
	preload("res://scripts/world/pemandangan.gd").build(self)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.9
	game.batch(game.bulat(),game.bulat_mat(true),box,"",1,420.0); game.batch(PrismMesh.new(),game.atap_mat(true),prism,"",1,600.0)
	var orb := SphereMesh.new(); orb.radius = 0.5; orb.height = 1.0; orb.radial_segments = 16; orb.rings = 8
	game.batch(orb,m,ball,"",0,420.0)
	game.batch(BoxMesh.new(),m,kabel,"clutter"); game.batch(BoxMesh.new(),game.lamp_mat,glow,"clutter")
	box.clear(); prism.clear(); ball.clear(); kabel.clear(); glow.clear()
	game.folk_commit()

# ---- alat bantu ----
func put(list: Array, at: Vector3, size: Vector3, col: String, yaw := 0.0, off := Vector3.ZERO, tilt := Basis()) -> void:
	var turn := Basis(Vector3.UP,yaw)
	list.append([Transform3D(turn*tilt*Basis.from_scale(size),at+turn*off),Color(col)])

func ground_at(x: float, z: float) -> Vector3: return Vector3(x,minf(game.hgt(x,z),game.mesh_height(x,z)),z)

func tanah(v: Vector3) -> Vector3: return ground_at(v.x,v.z)

func folk(at: Vector3, yaw: float, pose: int, day := true) -> void: game.add_folk(at,yaw,pose,day)

func sign_(x: float, z: float, text: String, high := 3.2) -> void:
	game.sign_at(Vector3(x,game.hgt(x,z)+high,z),text,true)

func block(x: float, z: float, hx: float, hz: float, yaw := 0.0) -> void:
	game.add_box(Vector2(x,z),yaw,Vector2(hx,hz),3.0)

func shape(parts: Array) -> ArrayMesh:  # [mesh, posisi, warna, basis]
	var b := Merge.bucket()
	for p in parts: Merge.append(b,p[0].get_mesh_arrays(),Transform3D(p[3] if p.size() > 3 else Basis(),p[1]),Color(p[2]))
	return Merge.commit([b])

func bx(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new(); m.size = Vector3(x,y,z); return m

func sp(x: float, y: float) -> SphereMesh:
	var m := SphereMesh.new(); m.radius = x*0.5; m.height = y; m.radial_segments = 10; m.rings = 5; return m

func node(mesh: Mesh, at: Vector3, far := 500.0, parent: Node3D = null) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = game.mat(Color.WHITE,true); o.position = at
	o.cast_shadow = 0; o.visibility_range_end = far
	(parent if parent else self).add_child(o); return o

func water_mat(deep: String) -> ShaderMaterial:
	var m: ShaderMaterial = game.water_mat.duplicate()
	m.set_shader_parameter("disc",0.0); m.set_shader_parameter("has_depth",0.0)
	m.set_shader_parameter("deep",Color(deep)); m.set_shader_parameter("mid",Color(deep))
	waters.append(m); return m

# ---- Batang Sianok: satu pita menyambung, bukan potongan kotak ----
func sungai() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	var x := -505.0
	while x < 46.0:
		var nx := minf(x+3.0,48.0)
		for k in 6:
			var u := -15.0+k*5.0
			for c in [[x,u],[nx,u],[x,u+5.0],[nx,u],[nx,u+5.0],[x,u+5.0]]:
				st.add_vertex(Vector3(c[0],S.RIVER_Y,S.river_z(c[0])+c[1]))
		x = nx
	game.inst(st.commit(),water_mat("3f7f86"))
	for i in 70:  # batu kali di tepi
		var px: float = -430.0+i*6.7
		var side := 1.0 if game.hash2(i,61) > 0.5 else -1.0
		var k: float = 0.6+game.hash2(i,62)*1.5
		put(ball,Vector3(px,S.RIVER_Y,S.river_z(px)+side*(8.0+game.hash2(i,63)*4.0)),Vector3(k*1.3,k*0.7,k),"8b877c" if i%3 else "6f6c64",i*1.3)

func air_terjun() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	for i in 49:
		var x := 40.0+i*2.0; var half := lerpf(9.0,3.5,i/48.0)
		var row := []
		for k in 5:
			var z := S.river_z(x)+half*(k/2.0-1.0)
			row.append(Vector3(x,maxf(game.mesh_height(x,z)+0.7,S.RIVER_Y),z))
		rows.append(row)
	for i in 48:
		for k in 4:
			for c in [[i,k],[i+1,k],[i,k+1],[i+1,k],[i+1,k+1],[i,k+1]]:
				st.set_uv(Vector2(c[1]/4.0,c[0]*2.0)); st.set_normal(Vector3.UP); st.add_vertex(rows[c[0]][c[1]])
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode cull_disabled, unshaded; void fragment(){ float f = sin(UV.y*1.3+TIME*7.0+sin(UV.x*23.0)*2.5)*0.5+0.5; float e = abs(UV.x-0.5)*2.0; ALBEDO = mix(vec3(0.42,0.66,0.7),vec3(0.95),smoothstep(0.35,0.9,f)+e*0.3); }"
	var mm := ShaderMaterial.new(); mm.shader = sh
	game.inst(st.commit(),mm)
	var mist := CPUParticles3D.new(); mist.amount = 36; mist.lifetime = 2.2; mist.preprocess = 2.0
	var q := QuadMesh.new(); q.size = Vector2(2.4,2.4)
	var qm := StandardMaterial3D.new(); qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var grad := GradientTexture2D.new(); grad.fill = GradientTexture2D.FILL_RADIAL; grad.fill_from = Vector2(0.5,0.5); grad.fill_to = Vector2(1,0.5)
	grad.gradient = Gradient.new(); grad.gradient.set_color(0,Color(1,1,1,0.35)); grad.gradient.set_color(1,Color(1,1,1,0))
	qm.albedo_texture = grad; q.material = qm; mist.mesh = q
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; mist.emission_box_extents = Vector3(3,0.5,8)
	mist.direction = Vector3.UP; mist.spread = 30; mist.gravity = Vector3(0,-0.6,0); mist.initial_velocity_min = 1.0; mist.initial_velocity_max = 2.5
	mist.position = Vector3(46,S.RIVER_Y+1.5,S.river_z(46.0)); mist.visibility_range_end = 450.0; add_child(mist)
	# dek pandang air terjun + jalan tanah dari ujung turunan
	var dx := 22.0; var dz := S.river_z(dx)-21.0
	var at := ground_at(dx,dz)
	put(box,at,Vector3(9,0.25,6),"9a7248",0.0,Vector3(0,0.15,0))
	game.decks.append([Vector2(dx-3.0,dz),Vector2(dx+3.0,dz),3.0,at.y+0.27])
	for i in 7: put(box,at,Vector3(0.14,1.1,0.14),"6b4a30",0.0,Vector3(-4.4+i*1.47,0.8,2.9))
	put(box,at,Vector3(9,0.12,0.12),"c9a15a",0.0,Vector3(0,1.35,2.9))
	folk(at+Vector3(-1.5,0.28,2.2),0.0,3); folk(at+Vector3(0.2,0.28,2.2),0.2,0); folk(at+Vector3(2.0,0.28,1.0),-2.0,2)
	sign_(dx-7.0,dz,"Air Terjun Sianok",3.0)
	var st2 := SurfaceTool.new(); st2.begin(Mesh.PRIMITIVE_TRIANGLES); st2.set_normal(Vector3.UP)
	for i in 80:
		var a := lerpf(-148.0,18.0,i/80.0); var b := lerpf(-148.0,18.0,(i+1)/80.0)
		var row := []
		for x in [a,b]:
			for w in [-1.3,1.3]:
				var z: float = S.river_z(x)-21.0+w
				row.append(Vector3(x,game.mesh_height(x,z)+0.12,z))
		game.quad(st2,row[0],row[1],row[2],row[3],Color("a8946c").darkened(0.07*(i%2)))
	game.inst(st2.commit(),game.mat(Color.WHITE,true))

# ---- danau: air bertepi alami, perahu wisata, resto apung ----
func danau() -> void:
	for n in 2:
		var l: Array = S.LAKES[n]; var c: Vector2 = l[0]; var r: float = l[1]; var lv: float = l[2]
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
		for ring in 6:
			for i in 72:
				for k in [[ring,i],[ring+1,i],[ring,i+1],[ring+1,i],[ring+1,i+1],[ring,i+1]]:
					var a: float = k[1]*TAU/72.0
					var p: Vector2 = c+Vector2.from_angle(a)*r*1.2*S.lake_warp(n,a)*k[0]/6.0
					st.add_vertex(Vector3(p.x,lv,p.y))
		game.inst(st.commit(),water_mat("2b6f86" if n == 0 else "2f6a72"))
		# armada: speedboat, perahu bebek, perahu wisata beratap
		for i in 7:
			var kind: int = [0,1,2,1,2,1,0][i]
			var f: float = [0.72,0.45,0.6,0.3,0.82,0.55,0.38][i]
			boat(n,kind,f,i*TAU/7.0+n,[0.09,0.025,0.04,0.02,0.035,0.022,0.11][i],i)
		for i in 26:  # pohon kelapa dan batu di tepi
			var a: float = i*TAU/26.0+game.hash2(i,n+70)*0.15
			var p: Vector2 = c+Vector2.from_angle(a)*r*1.22*S.lake_warp(n,a)
			if game.road_dist(p.x,p.y) > 8.0: put(ball,ground_at(p.x,p.y),Vector3(2.0,1.1,1.6)*(0.5+game.hash2(i,71)),"8b877c",a)
		# gazebo, tikar piknik, pemancing di sisi luar jalan
		for i in 8:
			var a: float = i*TAU/8.0+0.35
			var p: Vector2 = c+Vector2.from_angle(a)*(r*1.4+13.0)
			if p.y > 2225.0 or game.road_dist(p.x,p.y) < 9.0: continue
			var at := ground_at(p.x,p.y); var yaw := atan2(c.x-p.x,c.y-p.y)
			if i%2 == 0: warung(at,yaw,i+n*3)
			else: gazebo(at,i)
	var c2: Vector2 = S.LAKES[1][0]; var r2_: float = S.LAKES[1][1]; var lv2: float = S.LAKES[1][2]
	# resto apung dengan jembatan dari tepi selatan
	var mid := Vector3(c2.x,lv2+0.35,c2.y-r2_*0.55)
	var shore: float = c2.y-r2_*1.15*S.lake_warp(1,-PI/2)-4.0
	var walk: float = mid.z-shore-5.0
	put(box,mid,Vector3(18,0.4,11),"9a7248")
	put(box,Vector3(mid.x,mid.y,shore+walk*0.5),Vector3(2.6,0.25,walk),"a9825a")
	game.decks.append([Vector2(mid.x,shore),Vector2(mid.x,mid.z),1.3,mid.y+0.2])
	game.decks.append([Vector2(mid.x-5.0,mid.z),Vector2(mid.x+5.0,mid.z),5.0,mid.y+0.2])
	for x in [-8.5,-3.0,3.0,8.5]:
		for z in [-5.0,5.0]: put(box,mid,Vector3(0.25,3.2,0.25),"6b4a30",0.0,Vector3(x,1.6,z))
	gonjong(mid+Vector3(0,3.2,1.5),0.0,20.0,9.0,1.6)
	for x in [-6.0,-2.0,2.0,6.0]:
		put(box,mid,Vector3(1.6,0.1,1.0),"c9a15a",0.0,Vector3(x,0.95,1.0))
		folk(mid+Vector3(x,0.22,0.1),0.0,1,false); folk(mid+Vector3(x,0.22,1.9),PI,1)
	var pojok := [Vector3(-8.5,3.0,-5),Vector3(8.5,3.0,-5),Vector3(8.5,3.0,5),Vector3(-8.5,3.0,5)]
	for i in 4: game.untai(kabel,glow,mid+pojok[i],mid+pojok[(i+1)%4],22 if i%2 == 0 else 12)
	for i in 4: game.pot(box,mid+pojok[i]*Vector3(0.93,0,0.86)+Vector3.UP*0.2,i)
	var n_tiang := int(walk/4.0)
	for i in n_tiang+1:  # jembatan: tiang pancang, pagar, lampu
		for x in [-1.25,1.25]:
			var kaki := Vector3(c2.x+x,mid.y,shore+walk*i/maxi(n_tiang,1))
			put(box,kaki,Vector3(0.18,3.2,0.18),"5a4330",0.0,Vector3(0,-0.6,0))
			put(ball,kaki,Vector3.ONE*0.2,"ffd28a",0.0,Vector3(0,1.05,0))
	for x in [-1.25,1.25]: put(box,Vector3(c2.x+x,mid.y+0.8,shore+walk*0.5),Vector3(0.07,0.07,walk),"c9a15a")
	for x in [-7.0,0.0,7.0]:  # drum pelampung
		for z in [-5.2,5.2]: put(box,mid,Vector3(2.2,0.6,0.9),"2f5c8a",0.0,Vector3(x,-0.45,z))
	game.sign_at(mid+Vector3(0,3.0,-6.0),"Resto Apung Danau Bawah")
	for i in 18:  # area renang berpelampung
		var p := Vector2(c2.x-48.0,c2.y-r2_*0.6)+Vector2.from_angle(i*TAU/18.0)*13.0
		put(ball,Vector3(p.x,lv2+0.1,p.y),Vector3.ONE*0.7,"e2564a" if i%2 else "f4f4ee")
	for i in 6: folk(Vector3(c2.x-54.0+i*2.6,lv2-1.15,c2.y-r2_*0.6+sin(i*2.0)*5.0),i*1.7,2)

func boat(n: int, kind: int, f: float, phase: float, speed: float, i: int) -> void:
	var b := Node3D.new(); add_child(b)
	var col: String = WARNA[(i+n*2)%6]
	var tip := PrismMesh.new(); tip.size = Vector3(1.6,1.1,0.5)
	var lay := Basis(Vector3.RIGHT,PI/2)
	var parts := []
	if kind == 0:  # speedboat
		parts = [[bx(1.6,0.5,3.4),Vector3(0,0.25,0),"f2f0e8"],[tip,Vector3(0,0.25,2.25),"f2f0e8",lay],[bx(1.66,0.18,3.45),Vector3(0,0.4,0),col],
			[bx(1.3,0.5,0.08),Vector3(0,0.75,0.7),"9fd0e0"],[bx(0.5,0.6,0.5),Vector3(0,0.6,-1.8),"333333"]]
	elif kind == 1:  # perahu bebek
		parts = [[sp(1.0,1.0),Vector3(0,0.3,0),"f6cf3a",Basis.from_scale(Vector3(1.6,0.9,2.6))],[bx(0.34,1.1,0.34),Vector3(0,0.9,1.05),"f6cf3a"],
			[sp(0.66,0.66),Vector3(0,1.55,1.15),"f6cf3a"],[bx(0.34,0.14,0.42),Vector3(0,1.48,1.55),"ee7d22"],[bx(0.1,0.1,0.06),Vector3(0.2,1.68,1.42),"151515"],
			[bx(0.1,0.1,0.06),Vector3(-0.2,1.68,1.42),"151515"],[bx(1.7,0.1,1.4),Vector3(0,1.85,-0.3),col],[bx(0.07,1.3,0.07),Vector3(0.7,1.2,-0.8),"72503a"],[bx(0.07,1.3,0.07),Vector3(-0.7,1.2,-0.8),"72503a"]]
	else:  # perahu wisata beratap
		parts = [[bx(2.0,0.55,5.2),Vector3(0,0.2,0),"7a4a2c"],[tip,Vector3(0,0.25,3.15),col,lay],[tip,Vector3(0,0.25,-3.15),col,Basis(Vector3.RIGHT,-PI/2)],
			[bx(2.3,0.1,3.6),Vector3(0,2.0,-0.3),col]]
		for x in [-0.95,0.95]:
			for z in [-2.0,1.4]: parts.append([bx(0.08,1.7,0.08),Vector3(x,1.15,z),"72503a"])
	node(shape(parts),Vector3.ZERO,600.0,b)
	for k in (4 if kind == 2 else 2):
		var o: MultiMeshInstance3D = game.solo(game.person(1,(i+k)%4),Color(game.SHIRT[(i*3+k*2+n)%8]),b)
		o.position = Vector3(0,-0.15,-1.3+k*0.75) if kind != 1 else Vector3(-0.35+k*0.7,0.0,-0.35)
		o.visibility_range_end = 220.0
	var wake: CPUParticles3D = null
	if kind == 0:
		wake = CPUParticles3D.new(); wake.amount = 40; wake.lifetime = 1.4; wake.local_coords = false
		var drop := bx(0.28,0.05,0.28); drop.material = game.mat(Color("e8f6fa")); wake.mesh = drop
		wake.direction = Vector3.UP; wake.spread = 70.0; wake.initial_velocity_min = 0.5; wake.initial_velocity_max = 1.8
		wake.position = Vector3(0,0.1,-2.2); wake.visibility_range_end = 300.0; b.add_child(wake)
	boats.append([b,n,f,phase,speed])

# ---- atap bagonjong: pelana melengkung dengan tanduk di kedua ujung ----
func gonjong(at: Vector3, yaw: float, w: float, d: float, rise: float) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ridge := func(u: float) -> Vector3: return Vector3(u*w*0.5,rise+pow(absf(u),2.6)*rise*1.1,0)
	var eave := func(u: float, s: float) -> Vector3: return Vector3(u*w*0.46,pow(absf(u),2.6)*rise*0.35,s*d*0.5)
	for i in 14:
		var a := -1.0+i/7.0; var b := a+1.0/7.0
		for s in [-1.0,1.0]:
			game.quad(st,ridge.call(a),ridge.call(b),eave.call(a,s),eave.call(b,s),Color("2e2824" if i%2 else "3a322c"))
		game.quad(st,ridge.call(a)+Vector3(0,0.18,0),ridge.call(b)+Vector3(0,0.18,0),ridge.call(a),ridge.call(b),Color("d9a62e"))
	for u in [-1.0,1.0]:
		var top: Vector3 = ridge.call(u)
		for c in [[top,eave.call(u,-1.0),eave.call(u,1.0),"8e2f22"],[top+Vector3(0,0.2,0),top+Vector3(u*w*0.08,rise*0.75,0),top-Vector3(u*w*0.07,0.1,0),"d9a62e"]]:
			for k in 3:
				st.set_color(Color(c[3])); st.add_vertex(c[k])
	st.generate_normals()
	var o := node(st.commit(),at,800.0); o.rotation.y = yaw

func rumah_gadang(at: Vector3, yaw: float, i: int) -> void:
	var wall: String = ["8e2f22","7a3b22","6f2a2a"][i%3]
	put(box,at,Vector3(12,0.3,5.4),"5a4330",yaw,Vector3(0,1.4,0))
	for x in [-5.6,-2.8,0.0,2.8,5.6]:
		for z in [-2.4,2.4]: put(box,at,Vector3(0.32,2.2,0.32),"3f2c1d",yaw,Vector3(x,0.5,z))
	put(box,at,Vector3(11.6,2.6,5.0),wall,yaw,Vector3(0,2.85,0))
	for y in [1.75,2.2,4.0]: put(box,at,Vector3(11.7,0.14,5.1),"d9a62e" if y > 2.0 else "1f7a55",yaw,Vector3(0,y,0))
	for x in [-4.4,-2.4,2.4,4.4]:
		put(box,at,Vector3(1.0,1.2,0.08),"1f7a55",yaw,Vector3(x,3.0,2.54))
		put(box,at,Vector3(0.7,0.9,0.1),"f0d890",yaw,Vector3(x,3.0,2.56))
	put(box,at,Vector3(1.3,2.0,0.1),"3b2414",yaw,Vector3(0,2.6,2.55))
	for k in 5: put(box,at,Vector3(1.8,0.2,0.45),"8a857a",yaw,Vector3(0,1.3-k*0.29,2.9+k*0.42))
	gonjong(at+Vector3(0,4.15,0),yaw,14.0,6.8,1.8)
	gonjong(at+Vector3(0,5.3,0),yaw,7.5,4.0,1.3)
	block(at.x,at.z,6.0,2.8,yaw)

func rangkiang(at: Vector3, yaw: float) -> void:
	for x in [-0.8,0.8]:
		for z in [-0.8,0.8]: put(box,at,Vector3(0.2,1.8,0.2),"5a4330",yaw,Vector3(x,0.8,z))
	put(box,at,Vector3(2.2,1.6,2.2),"b9794a",yaw,Vector3(0,2.4,0))
	put(box,at,Vector3(2.3,0.14,2.3),"d9a62e",yaw,Vector3(0,2.3,0))
	gonjong(at+Vector3(0,3.2,0),yaw,3.6,3.0,0.9)
	block(at.x,at.z,1.1,1.1,yaw)

func tiang(at: Vector3, tinggi: float) -> Vector3:
	put(box,at,Vector3(0.12,tinggi+0.4,0.12),"6b4a2f",0.0,Vector3(0,tinggi*0.5-0.2,0))
	return at+Vector3.UP*tinggi

func umbul(at: Vector3, yaw: float, col: String) -> void:
	tiang(at,5.0)
	put(box,at,Vector3(0.55,3.0,0.03),col,yaw,Vector3(0.33,3.4,0))
	put(box,at,Vector3(0.55,0.18,0.04),"f4efe2",yaw,Vector3(0.33,2.4,0))
	put(ball,at,Vector3.ONE*0.22,"d9a62e",0.0,Vector3(0,5.05,0))

func warung(at: Vector3, yaw: float, i: int) -> void:
	var col: String = WARNA[i%5]
	put(box,at,Vector3(4.6,1.4,3.4),"8a857a",yaw,Vector3(0,-0.55,0))  # pondasi: tidak mengambang di lereng
	var hadap := Transform3D(Basis(Vector3.UP,yaw),at)
	for k in 8: put(box,at,Vector3(0.575,0.06,1.4),col if k%2 == 0 else "f4efe2",yaw,Vector3(-2.0125+k*0.575,2.4,2.05),Basis(Vector3.RIGHT,0.35))  # kanopi belang
	for k in 8: put(box,at,Vector3(0.03,1.6,0.04),"8f5c36",yaw,Vector3(-1.75+k*0.5,0.9,-1.38))  # sambungan papan
	put(box,at,Vector3(0.18,0.12,4.1),"5b3b25",yaw,Vector3(0,3.62,0))  # bubungan
	put(box,at,Vector3(1.8,0.6,0.08),"23352c",yaw,Vector3(0,2.05,-1.36))  # papan menu
	for k in 4: put(box,at,Vector3(1.3-(k%2)*0.4,0.04,0.02),"f4efe2",yaw,Vector3(-0.1,2.24-k*0.13,-1.31))
	game.untai(kabel,glow,hadap*Vector3(-2.0,2.3,2.6),hadap*Vector3(2.0,2.3,2.6),10)
	for x in [-2.5,2.5]: game.pot(box,tanah(hadap*Vector3(x,0,1.9)),i+int(x))
	for x in [-2.0,2.0]:
		for z in [-1.4,1.4]: put(box,at,Vector3(0.14,2.6,0.14),"6b4a2f",yaw,Vector3(x,1.3,z))
	put(prism,at,Vector3(5.0,1.0,4.0),col,yaw,Vector3(0,3.1,0))
	put(box,at,Vector3(4.2,1.6,0.12),"b9794a",yaw,Vector3(0,0.9,-1.45))
	put(box,at,Vector3(3.6,0.14,0.8),"c9a15a",yaw,Vector3(0,1.05,0.1))
	put(box,at,Vector3(3.5,0.9,0.1),"7a5a34",yaw,Vector3(0,0.55,0.45))
	for k in 9: put(box,at,Vector3(0.22,0.34,0.22),WARNA[(i+k)%6],yaw,Vector3(-1.5+k*0.37,1.3,-0.05))
	put(box,at,Vector3(3.0,0.1,0.5),"a9703c",yaw,Vector3(0,0.5,2.2))
	for x in [-1.35,1.35]: put(box,at,Vector3(0.12,1.3,0.4),"5b3b25",yaw,Vector3(x,-0.18,2.2))  # kaki bangku
	var turn := Basis(Vector3.UP,yaw)
	var lot: Vector3 = at+turn*Vector3(1.0,0,0.6)
	game.add_clearing(Vector2(lot.x,lot.z),4.8)
	folk(at+turn*Vector3(0.3,0.15,-0.7),yaw,0,false)
	folk(at+turn*Vector3(-0.8,0.0,2.2),yaw+PI,1); folk(at+turn*Vector3(0.7,0.0,2.2),yaw+PI-0.2,1)
	game.parked(tanah(at+turn*Vector3(3.4,0.0,1.0)),yaw+0.3,i)
	if i%2 == 0: game.parked(tanah(at+turn*Vector3(4.4,0.0,1.1)),yaw+0.2,i+1)
	block(at.x,at.z,2.1,1.0,yaw)

func gazebo(at: Vector3, i: int) -> void:
	game.add_clearing(Vector2(at.x+2.0,at.z),5.0)
	put(box,at,Vector3(4,0.3,4),"a9825a",0.0,Vector3(0,0.2,0))
	for x in [-1.8,1.8]:
		for z in [-1.8,1.8]: put(box,at,Vector3(0.18,2.6,0.18),"6b4a30",0.0,Vector3(x,1.6,z))
	put(prism,at,Vector3(4.8,1.3,4.8),"9a3b2e" if i%4 == 1 else "2f5f66",0.0,Vector3(0,3.5,0))
	put(box,at,Vector3(4,1.4,4),"8a857a",0.0,Vector3(0,-0.6,0))
	for z in [-1.8,1.8]:
		put(box,at,Vector3(3.6,0.1,0.08),"c9a15a",0.0,Vector3(0,1.2,z))
		for k in 8: put(box,at,Vector3(0.07,0.85,0.06),"a9825a",0.0,Vector3(-1.4+k*0.4,0.77,z))
	put(box,at,Vector3(0.3,0.4,0.3),"5b3b25",0.0,Vector3(0,4.3,0))
	folk(at+Vector3(-0.6,0.36,0),PI/2,1); folk(at+Vector3(0.6,0.36,0),-PI/2,1)
	put(box,tanah(at+Vector3(4.5,0,0)),Vector3(2.4,0.3,1.8),WARNA[i%5],0.4,Vector3(0,-0.05,0))
	folk(tanah(at+Vector3(4.2,0.0,-0.4)),0.3,1); folk(tanah(at+Vector3(4.9,0.0,0.6)),-2.6,1)

# ---- Nagari Gadang: alun-alun, Jam Gadang, rumah gadang, pasar ----
func nagari() -> void:
	var c := Vector3(S.NAGARI.x,S.TOP,S.NAGARI.y)
	for i in 6:
		var a := PI*0.08+i*PI*0.3  # sisi tenggara dibiarkan terbuka untuk jalan masuk
		var p := Vector2(c.x,c.z)+Vector2.from_angle(a)*47.0
		var yaw := atan2(c.x-p.x,c.z-p.y)
		var at := ground_at(p.x,p.y)
		rumah_gadang(at,yaw,i)
		var side := Basis(Vector3.UP,yaw)
		rangkiang(tanah(at+side*Vector3(11.5,0,3.0)),yaw)
		folk(at+side*Vector3(-1.6,0,5.6),yaw,2); folk(at+side*Vector3(-0.6,0,5.8),yaw-1.4,0)
		game.parked(tanah(at+side*Vector3(-7.0,0,4.0)),yaw+0.5,i)
	# Jam Gadang
	put(box,c,Vector3(9,0.8,9),"b9b4a6",0.0,Vector3(0,0.2,0))
	put(box,c,Vector3(6.4,0.8,6.4),"d8d2c2",0.0,Vector3(0,0.9,0))
	put(box,c,Vector3(4.2,12,4.2),"f1ede0",0.0,Vector3(0,7.0,0))
	for y in [4.6,8.4,13.2,16.2]: put(box,c,Vector3(5.0,0.35,5.0),"c9a15a",0.0,Vector3(0,y,0))
	put(box,c,Vector3(4.4,2.8,4.4),"f1ede0",0.0,Vector3(0,14.7,0))
	gonjong(c+Vector3(0,16.4,0),0.0,6.0,5.0,1.4)
	for k in 4:
		var turn := Basis(Vector3.UP,k*PI/2)
		put(box,c,Vector3(1.2,2.0,0.1),"3b2414",k*PI/2,Vector3(0,2.3,2.14))
		for y in [6.4,10.4]: put(box,c,Vector3(0.9,1.4,0.1),"3f8f9a",k*PI/2,Vector3(0,y,2.14))
		var disc := CylinderMesh.new(); disc.top_radius = 1.25; disc.bottom_radius = 1.25; disc.height = 0.12
		node(shape([[disc,Vector3.ZERO,"fbfaf2",Basis(Vector3.RIGHT,PI/2)]]),c+turn*Vector3(0,14.7,2.24),500.0).rotation.y = k*PI/2
		for h in 2:
			var pivot := Node3D.new(); add_child(pivot); pivot.position = c+turn*Vector3(0,14.7,2.34); pivot.rotation.y = k*PI/2
			var arm := node(shape([[bx(0.12 if h == 0 else 0.08,0.7 if h == 0 else 1.05,0.05),Vector3(0,0.35 if h == 0 else 0.52,0),"181818"]]),Vector3.ZERO,200.0,pivot)
			hands.append([arm,h])
	block(c.x,c.z,3.4,3.4)
	for i in 8:  # untaian lampion dari Jam Gadang, umbul-umbul keliling
		var a := i*TAU/8.0+0.4+TAU/16.0
		var arah := Vector3(cos(a),0,sin(a))
		var ujung := tiang(ground_at(c.x+arah.x*22.0,c.z+arah.z*22.0),4.0)
		game.untai(kabel,glow,c+arah*2.3+Vector3.UP*8.2,ujung,24)
		umbul(ground_at(c.x+arah.x*24.0,c.z+arah.z*24.0),-a,["c8382e","e0a82e","2f7a55","222222"][i%4])
	for i in 4:
		var a := i*PI/2+PI/4
		game.pot(box,c+Vector3(cos(a)*5.6,0,sin(a)*5.6),i)
	for i in 8:  # lapak pasar di dalam lingkar
		var a := i*TAU/8.0+0.4
		var p := Vector2(c.x,c.z)+Vector2.from_angle(a)*17.0
		var at := ground_at(p.x,p.y); var yaw := atan2(p.x-c.x,p.y-c.z)
		put(box,at,Vector3(2.6,0.12,1.3),"a9825a",yaw,Vector3(0,0.9,0))
		for x in [-1.2,1.2]: put(box,at,Vector3(0.1,2.3,0.1),"6b4a2f",yaw,Vector3(x,1.15,0))
		put(prism,at,Vector3(3.0,0.6,2.0),WARNA[i%5],yaw,Vector3(0,2.6,0))
		for k in 8: put(ball,at,Vector3.ONE*0.3,["e67e22","c0392b","f1c40f","27ae60"][(i+k/4)%4],yaw,Vector3(-0.9+(k%4)*0.6,1.1,-0.3+(k/4)*0.55))
		var turn := Basis(Vector3.UP,yaw)
		folk(at+turn*Vector3(0,0,-1.1),yaw,0,false); folk(at+turn*Vector3(0.5,0,1.2),yaw+PI,3 if i%3 == 0 else 0)
		block(p.x,p.y,1.3,0.6,yaw)
	for i in 14:  # umbul-umbul dan warga di alun-alun
		var a := i*TAU/14.0
		var p := Vector2(c.x,c.z)+Vector2.from_angle(a)*23.0
		var at := ground_at(p.x,p.y)
		put(box,at,Vector3(0.08,4.2,0.08),"8a7a55",0.0,Vector3(0,2.1,0))
		put(box,at,Vector3(0.6,1.6,0.04),["c0392b","f1c40f","1c1c1c"][i%3],a,Vector3(0.35,3.3,0))
		if i%2 == 0: folk(ground_at(p.x+1.5,p.y+1.0),a*3.0,2 if i%4 == 0 else 3)
	for k in 4:
		var a := k*PI/2
		game.walker(ground_at(c.x+cos(a)*11.0,c.z+sin(a)*11.0),ground_at(c.x+cos(a+PI/2)*11.0,c.z+sin(a+PI/2)*11.0),k*9.0)
	sign_(-50.0,1490.0,"Nagari Gadang · Jam Gadang",3.4)

# ---- warung dan papan sepanjang kelok ----
func warung_kelok() -> void:
	var made := 0
	for k: Array in S.kelok_spots(game):
		warung(ground_at(k[0].x,k[0].y),atan2(k[1].x-k[0].x,k[1].y-k[0].y),made)
		made += 1

# ---- dasar ngarai: camping, Lobang Jepang, sawah berpenghuni ----
func ngarai() -> void:
	var cx := -183.0; var cz := S.river_z(cx)+29.0
	for i in 5:
		var p := Vector2(cx-12.0+i*5.5,cz+(i%2)*4.0)
		var at := ground_at(p.x,p.y)
		put(prism,at,Vector3(3.0,1.7,3.2),WARNA[i%5],0.15*i,Vector3(0,0.85,0))
		put(box,at,Vector3(0.9,1.0,0.05),"222222",0.15*i,Vector3(0,0.5,-1.62))
		block(p.x,p.y,1.4,1.5,0.15*i)
	var fire := ground_at(cx,cz-6.0)
	for i in 6: put(box,fire,Vector3(1.2,0.18,0.18),"4a3320",i*PI/6,Vector3(0,0.12,0))
	var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.albedo_color = Color("ff9a2e")
	for i in 3:
		var f := PrismMesh.new(); f.size = Vector3(0.5-i*0.1,0.9-i*0.15,0.3); f.material = fm
		var o := MeshInstance3D.new(); o.mesh = f; o.position = fire+Vector3(sin(i*2.1)*0.2,0.5,cos(i*2.1)*0.2); o.rotation.y = i*1.1
		o.visibility_range_end = 250.0; add_child(o); flames.append(o)
	var cahaya := OmniLight3D.new(); cahaya.light_color = Color("ff9a3e"); cahaya.omni_range = 9.0; cahaya.position = fire+Vector3.UP*1.2
	cahaya.distance_fade_enabled = true; cahaya.distance_fade_begin = 80.0; add_child(cahaya)
	for i in 5:
		var a := i*TAU/5.0
		var p := fire+Vector3(sin(a)*2.1,0,cos(a)*2.1)
		folk(ground_at(p.x,p.z),a+PI,1,false)
	sign_(cx+14.0,cz,"Camping Ngarai",2.8)
	game.untai(kabel,glow,tiang(ground_at(cx-15.0,cz-3.0),3.4),tiang(ground_at(cx,cz-2.0),3.4),18)
	game.untai(kabel,glow,ground_at(cx,cz-2.0)+Vector3.UP*3.4,tiang(ground_at(cx+13.0,cz-3.0),3.4),16)
	for i in 3:  # batang kayu tempat duduk di sekitar api
		var a := i*TAU/3.0+0.5
		var p := fire+Vector3(sin(a)*2.8,0,cos(a)*2.8)
		put(box,ground_at(p.x,p.z),Vector3(1.7,0.36,0.36),"6b4a2f",a,Vector3(0,0.18,0))
	# Lobang Jepang di kaki tebing selatan
	var tx := -222.0; var tz := S.river_z(tx)-39.0
	var at := ground_at(tx,tz)
	put(box,at,Vector3(3.2,3.2,0.6),"0e0c0a",0.0,Vector3(0,1.6,-0.3))
	for x in [-2.0,2.0]: put(box,at,Vector3(1.0,3.8,1.4),"9b968a",0.0,Vector3(x,1.9,0))
	put(box,at,Vector3(5.4,1.0,1.6),"8a857a",0.0,Vector3(0,4.1,0))
	for i in 24:
		var x: float = -4.5+(i%8)*1.3
		put(ball,at,Vector3(2.6,2.0,2.4)*(0.7+game.hash2(i,81)*0.6),"6f6a55" if i%3 else "4d6b32",i*0.9,Vector3(x,4.6+(i/8)*0.9 if absf(x) < 3.0 else 0.8+(i/8)*1.5,-3.0-(i/8)*0.5))
	folk(tanah(at+Vector3(-1.0,0,2.2)),PI,3); folk(tanah(at+Vector3(1.4,0,2.8)),PI+0.4,0)
	block(tx,tz-0.6,2.8,0.8)
	sign_(tx+5.0,tz+2.0,"Lobang Jepang",2.6)
	# petani bercaping dan kerbau di sawah
	for i in 26:
		var x: float = -470.0+i*18.0+game.hash2(i,91)*8.0
		var z: float = S.river_z(x)+(23.0+game.hash2(i,92)*9.0)*(1.0 if i%3 else -1.0)
		if game.road_dist(x,z) < 8.0 or absf(x-cx) < 26.0 or x > 20.0: continue
		var p := ground_at(x,z)
		if i%4 == 1: kerbau(p,game.hash2(i,93)*TAU)
		else:
			folk(p,game.hash2(i,93)*TAU,0)
			put(prism,p,Vector3(0.8,0.28,0.8),"d8b866",0.0,Vector3(0,1.82,0))
	for i in 40:  # rumpun bambu di kaki tebing
		var x: float = -440.0+i*11.5
		var side := 1.0 if i%2 else -1.0
		var z: float = S.river_z(x)+side*(35.0+game.hash2(i,95)*3.0)
		if game.road_dist(x,z) < 8.0 or absf(x-tx) < 10.0 or absf(x-cx) < 18.0 or x > 20.0: continue
		var p := ground_at(x,z)
		for k in 6:
			var o := Vector3(sin(k*2.4),0,cos(k*2.4))*(0.3+k*0.13)
			put(box,p,Vector3(0.11,6.0,0.11),"8a9a3c",0.0,o+Vector3(0,2.9,0))
			put(ball,p,Vector3(1.6,1.2,1.6),"5a8a34" if k%2 else "6f9a3c",0.0,o*1.6+Vector3(0,5.6+(k%3)*0.6,0))

func kerbau(at: Vector3, yaw: float) -> void:
	put(ball,at,Vector3(1.0,0.95,1.9),"4a4643",yaw,Vector3(0,0.95,0))
	put(ball,at,Vector3(0.55,0.55,0.7),"403c3a",yaw,Vector3(0,1.15,1.15))
	for x in [-0.35,0.35]:
		for z in [-0.55,0.55]: put(box,at,Vector3(0.2,0.75,0.2),"332f2d",yaw,Vector3(x,0.37,z))
		put(box,at,Vector3(0.5,0.09,0.09),"cfc6ae",yaw,Vector3(x*1.1,1.45,1.1))
	block(at.x,at.z,0.5,1.0,yaw)

# ---- tengah bundaran ujung ngarai ----
func bundaran() -> void:
	var c := ground_at(-278.0,1630.0)
	put(box,c,Vector3(8,0.7,8),"9b968a",0.0,Vector3(0,0.25,0))
	put(box,c,Vector3(1.6,5.0,1.6),"f1ede0",0.0,Vector3(0,3.0,0))
	gonjong(c+Vector3(0,5.5,0),0.0,4.0,3.0,0.9)
	for i in 20: put(ball,c,Vector3.ONE*0.8,["e2564a","f1c40f","f4f4ee","4d8a32"][i%4],0.0,Vector3(cos(i*TAU/20)*3.3,0.9,sin(i*TAU/20)*3.3))
	block(c.x,c.z,4.0,4.0)
	sign_(-261.0,1632.0,"Bundaran Ngarai",2.8)
	warung(ground_at(-303.0,1634.0),PI/2,4)

# ---- pengendara lain di jalan-jalan baru (lajur kiri) ----
func jalanan() -> void:
	var lines: Array = [S.road_line()]
	for r in S.side_roads(): lines.append(r[0])
	var bike: ArrayMesh = game.bike_mesh()
	var pick := [0,0,0,1,2,4,5,7,7]
	for i in pick.size():
		var line: PackedVector2Array = lines[pick[i]]
		var total := 0.0
		for k in line.size()-1: total += line[k].distance_to(line[k+1])
		var n := Node3D.new(); add_child(n)
		var b: MultiMeshInstance3D = game.solo(bike,Color(WARNA[i%5]),n)
		var man: MultiMeshInstance3D = game.solo(game.person(1,i%4),Color(game.SHIRT[(i*3)%8]),n)
		man.position = Vector3(0,0.12,-0.25); b.visibility_range_end = 260.0; man.visibility_range_end = 260.0
		var hit := [Vector2(1e6,0),0.6]; game.round_blocks.append(hit)
		riders.append([n,line,total,total*game.hash2(i,97),7.0+game.hash2(i,98)*5.0,hit])

# ---- burung di atas ngarai, layangan di atas danau ----
func langit() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(0,0,0.5),Vector3(-1.8,0.25,-0.2),Vector3(0,0,-0.2),Vector3(0,0,0.5),Vector3(0,0,-0.2),Vector3(1.8,0.25,-0.2)]:
		st.set_color(Color("2a2420")); st.set_normal(Vector3.UP); st.add_vertex(v)
	var bird := st.commit()
	for i in 10: birds.append([node(bird,Vector3.ZERO,600.0),i])
	for i in 6:
		var dm := SurfaceTool.new(); dm.begin(Mesh.PRIMITIVE_TRIANGLES)
		var col: String = WARNA[i%5]
		for v in [Vector3(0,1.2,0),Vector3(-0.8,0.3,0),Vector3(0.8,0.3,0),Vector3(-0.8,0.3,0),Vector3(0,-0.9,0),Vector3(0.8,0.3,0)]:
			dm.set_color(Color(col)); dm.set_normal(Vector3.BACK); dm.add_vertex(v)
		var at := Vector3(150.0+i*17.0,0,1975.0+(i%3)*9.0)
		at.y = game.hgt(at.x,at.z)+22.0+(i%3)*5.0
		var k := node(dm.commit(),at,500.0)
		var foot := ground_at(at.x-9.0,at.z-7.0)
		var line := node(shape([[bx(0.02,0.02,foot.distance_to(at)),Vector3.ZERO,"e8e2d0"]]),(foot+at)*0.5,120.0)
		line.look_at_from_position(line.position,at)
		folk(foot,atan2(9.0,7.0),3)
		kites.append([k,at,i])

var water_sync: Array = []

const WATER_KEYS := ["sky_color","sun_dir","sun_color","rain","murk"]

func _process(dt: float) -> void:
	t = fmod(Time.get_unix_time_from_system(),100000.0)
	sync_t -= dt
	if sync_t <= 0.0:  # warna air mengikuti langit danau utama
		sync_t = 0.3
		for i in WATER_KEYS.size():
			water_sync.resize(WATER_KEYS.size())
			water_sync[i] = game.water_mat.get_shader_parameter(WATER_KEYS[i])
		for m in waters:
			for i in WATER_KEYS.size(): m.set_shader_parameter(WATER_KEYS[i],water_sync[i])
		var now := Time.get_time_dict_from_system()
		for h in hands:
			h[0].rotation.z = -TAU*((now["hour"]%12+now["minute"]/60.0)/12.0 if h[1] == 0 else now["minute"]/60.0)
	var eye: Vector3 = game.cam.position
	if eye.z < 700.0: return  # jauh dari Ranah Minang: hemat CPU
	for b in boats:
		var l: Array = S.LAKES[b[1]]
		var a: float = b[3]+t*b[4]
		var at := func(u: float) -> Vector2: return l[0]+Vector2.from_angle(u)*l[1]*b[2]*S.lake_warp(b[1],u)
		var p: Vector2 = at.call(a); var q: Vector2 = at.call(a+0.02)
		b[0].position = Vector3(p.x,l[2]+game.wave(p.x,p.y)-0.05,p.y)
		b[0].rotation = Vector3(sin(t*1.3+b[3])*0.02,atan2(q.x-p.x,q.y-p.y),sin(t*1.7+b[3])*0.04)
	for r in riders:
		var total: float = r[2]
		var s := fposmod(r[3]+t*r[4],total*2.0)
		var back: bool = s > total
		if back: s = total*2.0-s
		var line: PackedVector2Array = r[1]
		var p := line[0]; var f := Vector2.DOWN
		for i in line.size()-1:
			var d := line[i].distance_to(line[i+1])
			if s <= d:
				p = line[i].lerp(line[i+1],s/maxf(d,0.001)); f = (line[i+1]-line[i]).normalized(); break
			s -= d
		if back: f = -f
		p += Vector2(f.y,-f.x)*2.4
		r[5][0] = p
		if p.distance_to(Vector2(eye.x,eye.z)) > 280.0: r[0].visible = false; continue
		r[0].visible = true
		r[0].position = Vector3(p.x,game.road_info(p.x,p.y).y+0.14,p.y); r[0].rotation.y = atan2(f.x,f.y)
	for b in birds:
		var i: int = b[1]
		var a := t*(0.09+i*0.006)+i*0.7
		var x := -170.0+cos(a)*(90.0+i*9.0)
		b[0].position = Vector3(x,72.0+i*2.5+sin(t*0.7+i)*3.0,S.river_z(x)+sin(a)*26.0)
		b[0].rotation.y = atan2(-sin(a)*(90.0+i*9.0),cos(a)*26.0); b[0].scale = Vector3(1,1.0+sin(t*5.0+i)*2.0,1)
	for k in kites:
		var i: int = k[2]
		k[0].position = k[1]+Vector3(sin(t*0.8+i)*1.4,sin(t*1.3+i*2.0)*0.9,0); k[0].rotation.z = sin(t*1.1+i)*0.2
	for i in flames.size():
		flames[i].scale.y = 0.85+sin(t*9.0+i*2.0)*0.2
