extends "res://scripts/ranau.gd"
# Karakter tiap destinasi. Koordinat lokal: fw = arah datang diteruskan, sd = samping.

var wood_list := []; var glow_list := []; var roof_list := []; var rock_list := []
var origin := Vector2.ZERO; var dir := Vector2.DOWN
var stars: MultiMeshInstance3D

func scenery_start() -> void:
	await super()
	for n in 4:
		var line: PackedVector2Array = branches[n]
		origin = ZONES[n][1]; dir = (origin-line[line.size()-5]).normalized()
		call(["bintang","angin","pinus","ilalang"][n])
		await get_tree().process_frame
	pantai()
	polisi_tidur()
	commit()
	build_stars()
	preload("res://scripts/world/dekor.gd").build(self)

func scenery(dt: float) -> void:
	super(dt)
	if stars:
		stars.position = cam.position
		stars.visible = cover < 0.2 and fog_mix < 0.2 and lamp_mat.emission_energy_multiplier > 1.4

func pt(fw: float, sd: float) -> Vector2: return origin+dir*fw+Vector2(dir.y,-dir.x)*sd

func put(list: Array, fw: float, sd: float, o: Vector3, s: Vector3, c: String) -> void:
	var p := pt(fw,sd)
	part(list,Vector3(p.x,hgt(p.x,p.y),p.y),atan2(dir.x,dir.y),o,s,c)

func lay(list: Array, fw: float, sd: float, o: Vector3, s: Vector3, c: String) -> void:
	var p := pt(fw,sd)
	drape(list,Vector3(p.x,0,p.y),atan2(dir.x,dir.y),o,s,c)

func rail(a: Vector2, b: Vector2, y: float, c: String) -> void:
	var d := b-a; var mid := (a+b)*0.5
	drape([],Vector3(mid.x,0,mid.y),atan2(-d.y,d.x),Vector3(0,y,0),Vector3(d.length()+0.1,0.1,0.1),c)

func block(fw: float, sd: float, r: float) -> void: round_blocks.append([pt(fw,sd),r])

func bench(fw: float, sd: float, w := 2.0) -> void:  # menghadap depan
	put(wood_list,fw,sd,Vector3(0,0.45,0),Vector3(w,0.09,0.5),"987451")
	put(wood_list,fw,sd,Vector3(0,0.85,-0.28),Vector3(w,0.45,0.08),"987451")
	for x in [-w*0.4,w*0.4]: put(wood_list,fw,sd,Vector3(x,0.22,0),Vector3(0.1,0.44,0.4),"4a3320")

func lamp(fw: float, sd: float) -> void:
	put(wood_list,fw,sd,Vector3(0,0.7,0),Vector3(0.14,1.4,0.14),"3d3a36")
	put(glow_list,fw,sd,Vector3(0,1.5,0),Vector3(0.24,0.24,0.24),"ffd6a0")
	for d: Array in [[0.05,0.34,0.1],[1.36,0.3,0.05],[1.65,0.36,0.07],[1.73,0.16,0.09]]:  # kaki, alas, kap
		put(wood_list,fw,sd,Vector3(0,d[0],0),Vector3(d[1],d[2],d[1]),"2a2825")
	for x: float in [-0.13,0.13]:
		for z: float in [-0.13,0.13]: put(wood_list,fw,sd,Vector3(x,1.5,z),Vector3(0.03,0.26,0.03),"2a2825")

func fence(fw: float, half: int) -> void:  # pagar melengkung di sisi pemandangan
	for i in range(-half,half+1):
		var f := fw-i*i*0.12
		put(wood_list,f,i*2.0,Vector3(0,0.55,0),Vector3(0.16,1.1,0.16),"72503a")
		put(wood_list,f,i*2.0,Vector3(0,1.14,0),Vector3(0.23,0.08,0.23),"5b3b25")
		if i < half:
			for y: float in [0.55,0.95]: rail(pt(f,i*2.0),pt(fw-(i+1)*(i+1)*0.12,(i+1)*2.0),y,"72503a")
		block(f,i*2.0,0.5); block(f-(2*i+1)*0.06,i*2.0+1.0,0.6)

func boulder(fw: float, sd: float, k: float) -> void:
	put(rock_list,fw,sd,Vector3(0,k*0.25,0),Vector3(k*1.3,k*0.8,k),"7d776c")
	block(fw,sd,k*0.6)

func bintang() -> void:
	fence(19.0,6)
	for sd in [-6.0,-2.0,2.0]: bench(15.0,sd)
	for sd in [-11.0,11.0]: lamp(14.0,sd); lamp(-6.0,sd*0.8)
	for i in 9: boulder(4.0+hash2(i,71)*13.0,(9.0+hash2(i,72)*6.0)*(1 if i%2 else -1),0.8+hash2(i,73))
	ribbon([pt(1.0,7.0),pt(15.5,7.0)],2.0,0.08,"a49c8d")
	sign_at(Vector3(pt(18,5).x,hgt(pt(18,5).x,pt(18,5).y)+1.8,pt(18,5).y),"Spot foto lembah",true)

func angin() -> void:
	var fw := 6.0; var sd := -10.0  # menara pandang
	for x in [-1.6,1.6]:
		for z in [-1.6,1.6]:
			put(wood_list,fw,sd,Vector3(x,3.0,z),Vector3(0.25,6.0,0.25),"72503a")
			block(fw+z,sd-x,0.35)
	put(wood_list,fw,sd,Vector3(0,4.3,0),Vector3(4.2,0.2,4.2),"987451")
	for x in [-2.0,2.0]:
		put(wood_list,fw,sd,Vector3(x,5.0,0),Vector3(0.1,0.1,4.1),"72503a")
		put(wood_list,fw,sd,Vector3(0,5.0,x),Vector3(4.1,0.1,0.1),"72503a")
	put(roof_list,fw,sd,Vector3(0,6.5,0),Vector3(5,1.2,5),"985642")
	fence(15.0,4)
	bench(11.0,0.0,5.0); bench(9.0,8.0,3.0)
	for i in 14: boulder(-8.0+hash2(i,81)*24.0,(8.0+hash2(i,82)*14.0)*(1 if i%3 else -1.3),1.0+hash2(i,83)*1.8)
	var p := pt(2,8); var y := hgt(p.x,p.y)
	put(wood_list,2,8,Vector3(0,1.2,0),Vector3(0.16,2.4,0.16),"72503a")
	sign_at(Vector3(p.x,y+2.6,p.y),"Lembah →\n← Menara pandang")
	meadow(origin,55.0,1100,0.45,0.35,"6f7a3e","b4a16b")

func pinus() -> void:
	var trunk := cylinder(0.14,0.3,9.0,6)
	var parts_list := [[trunk,Vector3(0,4.5,0),"514438"]]
	for k in 5: parts_list.append([cylinder(0.1,2.2-k*0.36,1.7,7),Vector3(0.12*(k%2),5.2+k*1.25,0),["294c36","355b3d"][k%2]])
	var mesh := solid_mesh(parts_list)
	var list := []
	for i in 420:
		var p := origin+Vector2.from_angle(hash2(i,91)*TAU)*(14.0+sqrt(hash2(i,92))*62.0)
		if road_dist(p.x,p.y) < 8.0 or p.distance_to(origin+Vector2(9,0)) < 7.0 or p.distance_to(pt(8,-8)) < 7.0: continue
		var k := 0.7+hash2(i,93)*0.8
		list.append(Transform3D(Basis(Vector3.UP,hash2(i,94)*TAU).scaled(Vector3(k,k*(0.85+hash2(i,95)*0.4),k)),Vector3(p.x,hgt(p.x,p.y)-0.2,p.y)))
		trees[Vector2i(floori(p.x/4),floori(p.y/4))] = p
		add_box(p,0.0,Vector2(0.3,0.3),5.0)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	mm.mesh = mesh; mm.instance_count = list.size()/2
	for i in list.size()/2:
		mm.set_instance_transform(i,list[i*2]); mm.set_instance_color(i,Color(0.85+hash2(i,96)*0.3,0.9+hash2(i,97)*0.15,0.9))
	for v in 2:
		var extra := MultiMesh.new(); extra.transform_format = MultiMesh.TRANSFORM_3D; extra.use_colors = true
		extra.mesh = call("pine",v*2); extra.instance_count = list.size()/4
		for i in list.size()/4:
			extra.set_instance_transform(i,list[i*4+1+v*2]); extra.set_instance_color(i,Color.WHITE)
		var e := MultiMeshInstance3D.new(); e.multimesh = extra; e.material_override = tree_mat(); e.cast_shadow = 1
		add_child(e); e.add_to_group("detail")
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = tree_mat(); o.cast_shadow = 1
	add_child(o); o.add_to_group("detail")
	for i in 5:  # batang tumbang
		var fw := -14.0+i*7.0; var sd := (11.0+hash2(i,98)*6.0)*(1 if i%2 else -1)
		put(wood_list,fw,sd,Vector3(0,0.25,0),Vector3(3.6,0.45,0.45),"514438"); block(fw,sd,0.9)
	for i in 160:  # daun kering
		put(wood_list,-30.0+hash2(i,99)*44.0,(hash2(i,100)-0.5)*16.0,Vector3(0,0.17,0),Vector3(0.18,0.01,0.12),["987451","72543d","b4a16b"][i%3])
	bench(8.0,-8.0); bench(4.0,-12.0); lamp(10.0,-10.0); lamp(-2.0,8.0)
	for sd in [-14.0,-9.0]: put(roof_list,12.0,sd,Vector3(0,0.7,0),Vector3(2.4,1.4,2.6),"c1663d")

func ilalang() -> void:
	ribbon(range(23).map(func(i): return pt(2.0+i*1.5,sin(i*0.35)*3.0)),1.6,0.1,"987451")
	bench(35.0,3.0); bench(35.0,-2.0); lamp(33.0,6.0)
	for i in 10: boulder(10.0+hash2(i,101)*40.0,(8.0+hash2(i,102)*25.0)*(1 if i%2 else -1),0.6+hash2(i,103))
	var p := pt(38,-12); var at := Vector3(p.x,hgt(p.x,p.y),p.y)  # pohon tunggal
	var big := inst(tree_round(),tree_mat(),true); big.position = at; big.scale = Vector3(2.6,2.1,2.6)
	round_blocks.append([p,1.0])
	sign_at(at+Vector3(0,3.0,0),"Pohon Teduh",true)
	meadow(origin,110.0,3200,1.1,0.18,"8a8f45","c9a45a")

func meadow(mid: Vector2, radius: float, count: int, height: float, wind: float, a: String, b: String) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var x := cos(k*2.4)*0.04*k; var z := sin(k*2.4)*0.04*k; var h := height*(0.6+(k%4)*0.14)
		for v in [Vector3(x-0.03,0,z),Vector3(x+0.03,0,z),Vector3(x*1.6,h,z*1.6)]: st.add_vertex(v)
	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 base : source_color; uniform vec3 tip : source_color; uniform float height = 1.0; uniform float wind = 0.2;
varying float h; varying float tone;
void vertex(){
	vec3 root = MODEL_MATRIX[3].xyz; h = VERTEX.y/height; tone = INSTANCE_CUSTOM.x;
	float gust = sin(TIME*1.7+root.x*0.11+root.z*0.07)+0.4*sin(TIME*3.1+root.x*0.5);
	VERTEX.x += gust*wind*h*h;
}
void fragment(){ ALBEDO = mix(base,tip,h*(0.5+tone)); NORMAL = (VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz; ROUGHNESS = 1.0; }"""
	var m := ShaderMaterial.new(); m.shader = sh
	for u in [["base",Color(a)],["tip",Color(b)],["height",height],["wind",wind]]: m.set_shader_parameter(u[0],u[1])
	var sectors := [[],[],[],[],[],[],[],[]]
	for i in count:
		var p := mid+Vector2.from_angle(hash2(i,111)*TAU)*sqrt(hash2(i,112))*radius
		if road_dist(p.x,p.y) < 7.0 or (noise(p.x/14,p.y/14) < 0.32): continue
		var local := p-origin
		if local.dot(dir) > 0 and local.dot(dir) < 36 and absf(local.dot(Vector2(dir.y,-dir.x))) < 4.5: continue  # jalan setapak
		var k := 0.6+noise(p.x/9,p.y/9)*0.8
		sectors[int((mid.angle_to_point(p)+PI)/TAU*7.99)].append(Transform3D(Basis(Vector3.UP,hash2(i,113)*TAU).scaled(Vector3.ONE*k),Vector3(p.x,hgt(p.x,p.y),p.y)))
	for list in sectors:
		if list.is_empty(): continue  # petak kosong tidak perlu jadi simpul di pohon adegan
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
		mm.mesh = mesh; mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i,list[i])
			mm.set_instance_custom_data(i,Color(noise(list[i].origin.x/25,list[i].origin.z/25),0,0))
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.cast_shadow = 0
		add_child(o); o.add_to_group("detail")

func pantai() -> void:
	var a := SEA_A-0.06
	dir = Vector2(cos(a),sin(a)); origin = dir*r2(a)  # fw = meter dari jalan ke arah laut
	ribbon(range(40).map(func(i): return pt(6.5+i*1.3,sin(i*0.2)*1.5)),2.4,0.18,"987451")  # jalan setapak turun
	for k in [-1,1]:  # dua warung seafood
		var sd: float = k*11.0
		for x in [-2.6,2.6]:
			for z in [-1.8,1.8]:
				put(wood_list,58.0,sd,Vector3(x,1.3,z),Vector3(0.18,2.6,0.18),"72503a")
				block(58.0+z,sd-x,0.3)
		put(roof_list,58.0,sd,Vector3(0,3.1,0),Vector3(6.4,1.2,4.8),"985642" if k < 0 else "72503a")
		put(wood_list,58.0,sd,Vector3(0,0.55,-1.2),Vector3(3.6,1.1,0.6),"b9794a")
		put(glow_list,58.0,sd,Vector3(0,2.4,0),Vector3(3.0,0.12,0.12),"ffd6a0")
		var p := pt(58,sd)
		sign_at(Vector3(p.x,hgt(p.x,p.y)+4.2,p.y),"Ikan Bakar Bu Ani" if k < 0 else "Es Kelapa Muda")
	for i in 6:  # payung dan kursi pantai
		var fw := 68.0+hash2(i,121)*5.0; var sd := -22.0+i*8.5
		put(wood_list,fw,sd,Vector3(0,1.1,0),Vector3(0.1,2.2,0.1),"72503a")
		put(roof_list,fw,sd,Vector3(0,2.35,0),Vector3(2.6,0.5,2.6),["c8382e","4eaaa7","f0b429"][i%3])
		for x in [-0.9,0.9]: put(wood_list,fw+0.3,sd+x,Vector3(0,0.3,0),Vector3(0.6,0.1,1.5),"987451")
	for sd in [-26.0,-6.0,6.0,26.0]: lamp(54.0,sd)
	for i in 3:  # perahu nelayan di pasir basah
		var sd := 18.0+i*6.0
		put(wood_list,80.0,sd,Vector3(0,0.35,0),Vector3(1.4,0.55,4.6),["4f6fa8","e8e2d0","c8382e"][i])
		put(wood_list,80.0,sd,Vector3(0,0.68,0),Vector3(1.6,0.1,4.8),"72503a")
		block(80.0,sd,1.6)
	var y := SEA_Y+1.0  # dermaga kayu, bisa diinjak
	for i in 26:
		var p := pt(80.0+i*1.2,-16.0)
		part(wood_list,Vector3(p.x,y-0.08,p.y),atan2(dir.x,dir.y),Vector3.ZERO,Vector3(3.0,0.16,1.12),"72503a" if i%2 else "83603f",false)
		if i%4 == 0:
			for x in [-1.3,1.3]: part(wood_list,Vector3(p.x,y-1.8,p.y),atan2(dir.x,dir.y),Vector3(x,0,0),Vector3(0.22,3.6,0.22),"4a3320")
	decks.append([pt(79.4,-16),pt(110.6,-16),1.5,y])

func polisi_tidur() -> void:  # di kedua ujung desa dan kota
	for v in VILLAGES:
		for end in [-1.0,1.0]:
			var a: float = v[0]+end*(v[1]*9.0+10.0)/r2(v[0])
			var p := Vector2(cos(a),sin(a))*r2(a)
			var along := (Vector2(cos(a+0.01),sin(a+0.01))*r2(a+0.01)-p).normalized()
			bumps.append([p,along])
			for i in 10:  # belang kuning hitam
				var q := p+p.normalized()*(-4.5+i)
				part(wood_list,Vector3(q.x,road_info(q.x,q.y).y+0.17,q.y),atan2(along.x,along.y),Vector3.ZERO,Vector3(1.0,0.07,0.8),"f0b429" if i%2 else "333333",false)

func commit() -> void:
	var plain := StandardMaterial3D.new(); plain.vertex_color_use_as_albedo = true; plain.vertex_color_is_srgb = true; plain.roughness = 0.95
	for set_ in [[BoxMesh.new(),plain,wood_list],[PrismMesh.new(),plain,roof_list],[rock_mesh(),plain,rock_list],[BoxMesh.new(),lamp_mat,glow_list]]:
		batch(set_[0],set_[1],set_[2])

func build_stars() -> void:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("e8eeff"); m.disable_fog = true
	var box := BoxMesh.new(); box.size = Vector3.ONE*1.6; box.material = m
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = box; mm.instance_count = 350
	for i in 350:
		var up := 0.12+hash2(i,131)*0.88; var a := hash2(i,132)*TAU; var flat_r := sqrt(1.0-up*up)
		mm.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ONE*(0.5+hash2(i,133))),Vector3(cos(a)*flat_r,up,sin(a)*flat_r)*800.0))
	stars = MultiMeshInstance3D.new(); stars.multimesh = mm; stars.cast_shadow = 0; stars.visible = false; add_child(stars)
