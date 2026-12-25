extends "res://scripts/terrain_math.gd"

const Merge := preload("res://scripts/perf/mesh_merge.gd")

func mat(c: Color, vc := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.95
	m.vertex_color_use_as_albedo = vc; m.vertex_color_is_srgb = vc; m.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	for i in 33:
		for j in 33: h[i*33+j] = hgt(x0+(i-1)*7.5,z0+(j-1)*7.5)
	return {"near":chunk_arrays(h,x0,z0,1,6.0),"far":chunk_arrays(h,x0,z0,3,14.0)}

func chunk_arrays(h: PackedFloat32Array, x0: float, z0: float, s: int, drop: float) -> Array:
	var n := 30/s+1
	var v := PackedVector3Array(); var nm := PackedVector3Array(); var col := PackedColorArray(); var idx := PackedInt32Array()
	for i in n:
		for j in n:
			var gi := i*s+1; var gj := j*s+1
			var x := x0+i*s*7.5; var z := z0+j*s*7.5; var y := h[gi*33+gj]
			var normal := Vector3(h[(gi-1)*33+gj]-h[(gi+1)*33+gj],15.0,h[gi*33+gj-1]-h[gi*33+gj+1]).normalized()
			var c := Color("eef0f2") if y > 140 else Color("6d6a66") if y > 65 else Color("4c6136") if forest(x,z) else Color("b8933f")
			if y < 65 and road_dist(x,z) < 11: c = c.lerp(Color("8a7350"),0.55)  # bahu jalan tanah
			if y < 2 and lake_d(Vector2(x,z)) < 80: c = Color("a89a74")  # tepian pasir
			if at_sea(x,z,20.0): c = Color("e8d5a4")  # pantai
			# versi jauh diturunkan dekat jalan supaya tidak menembus aspal
			if s > 1 and road_dist(x,z) < 25: y -= 1.5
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

func commit_chunk(d: Dictionary) -> void:
	for key in ["near","far"]:
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,d[key])
		var o := inst(m,ground_mat)
		if key == "near": o.visibility_range_end = terrain_lod
		else: o.visibility_range_begin = terrain_lod
		o.add_to_group("terrain_"+key)

func build_chunk(cx: int, cz: int) -> void:
	commit_chunk(chunk_data(cx,cz))

func _chunk_job(c: Vector2i) -> void:
	terrain_data = chunk_data(c.x,c.y)

func terrain_step() -> void:
	if terrain_task >= 0:
		if not WorkerThreadPool.is_task_completed(terrain_task): return
		WorkerThreadPool.wait_for_task_completion(terrain_task); terrain_task = -1
		commit_chunk(terrain_data)
	if not chunk_queue.is_empty():
		terrain_task = WorkerThreadPool.add_task(_chunk_job.bind(chunk_queue.pop_front()))

func _exit_tree() -> void:
	if terrain_task >= 0: WorkerThreadPool.wait_for_task_completion(terrain_task)

func chunk_dist(c: Vector2i) -> float:
	return Vector2(-1237.5+c.x*225,-1237.5+c.y*225).distance_to(Vector2(ppos.x,ppos.z))

# chunk dekat spawn dibuat langsung, sisanya dicicil dari yang terdekat
func build_terrain() -> void:
	for cx in 12:
		for cz in 12:
			chunk_queue.append(Vector2i(cx,cz))
	chunk_queue.sort_custom(func(a, b): return chunk_dist(a) < chunk_dist(b))
	while not chunk_queue.is_empty() and chunk_dist(chunk_queue[0]) < 230:
		var c: Vector2i = chunk_queue.pop_front()
		build_chunk(c.x,c.y)

func solid_mesh(parts: Array) -> ArrayMesh:  # banyak bentuk -> 1 surface, 1 draw call
	var b := Merge.bucket()
	for p in parts: Merge.append(b,p[0].get_mesh_arrays(),Transform3D(Basis(),p[1]),Color(p[2]))
	return Merge.commit([b])

func cylinder(top: float, bottom: float, height: float, seg := 7) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = top; c.bottom_radius = bottom; c.height = height
	c.radial_segments = seg; c.rings = 1
	return c

func ball(r: float, h: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = h; s.radial_segments = 7; s.rings = 3
	return s

func tree_cone() -> ArrayMesh:
	return solid_mesh([[cylinder(0.2,0.3,2,5),Vector3(0,1,0),"4f3a2a"],[cylinder(0,2.5,3.6),Vector3(0,3.0,0),"233f2d"],
		[cylinder(0,2.0,3.2),Vector3(0,4.8,0),"2d5038"],[cylinder(0,1.4,2.8),Vector3(0,6.4,0),"3a6142"]])

func tree_round() -> ArrayMesh:
	return solid_mesh([[cylinder(0.2,0.35,2.6,5),Vector3(0,1.3,0),"5a4330"],[ball(2.1,3.4),Vector3(0,3.8,0),"44602d"],
		[ball(1.4,2.4),Vector3(1.2,4.8,0.4),"5a7a36"],[ball(1.2,2.0),Vector3(-1.2,4.3,-0.6),"4d6b32"]])

func tree_palm() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		var d := Vector3(cos(k*TAU/7),0,sin(k*TAU/7)); var side := Vector3(-d.z,0,d.x)*0.55
		for v in [Vector3(0,6,0),d*1.5+side+Vector3(0,6.3,0),d*3.2+Vector3(0,5.0,0),Vector3(0,6,0),d*3.2+Vector3(0,5.0,0),d*1.5-side+Vector3(0,6.3,0)]:
			st.set_normal(Vector3.UP); st.add_vertex(v)
	var b := Merge.bucket()
	Merge.append(b,cylinder(0.14,0.28,6,5).get_mesh_arrays(),Transform3D(Basis(),Vector3(0,3,0)),Color("7a6247"))
	Merge.append(b,st.commit_to_arrays(),Transform3D(),Color("3f7a34"))
	return Merge.commit([b])

var kinds: Array = []

func build_world() -> void:
	ground_mat = mat(Color.WHITE,true)
	road_mat = mat(Color.WHITE,true)
	build_road()
	build_lake()
	build_terrain()
	build_grass()
	build_vegetation()

func road_line(st: SurfaceTool, pa: Vector3, pb: Vector3, dash: bool) -> void:
	var d := pb-pa
	var side := Vector3(-d.z,0,d.x).normalized()
	quad(st,pa-side*5.6,pa+side*5.6,pb-side*5.6,pb+side*5.6,Color("3a3b42"))
	var up := Vector3.UP*0.02
	for e in [-4.8,4.8]:  # garis tepi putih
		quad(st,pa+side*(e-0.12)+up,pa+side*(e+0.12)+up,pb+side*(e-0.12)+up,pb+side*(e+0.12)+up,Color("e8e8e2"))
	if dash:
		quad(st,pa-side*0.1+up,pa+side*0.1+up,pb-side*0.1+up,pb+side*0.1+up,Color("d9c27a"))

func road_seg(st: SurfaceTool, a: float, b: float, ra: float, rb: float, dash: bool) -> void:
	road_line(st,Vector3(cos(a)*ra,ry(a)+0.14,sin(a)*ra),Vector3(cos(b)*rb,ry(b)+0.14,sin(b)*rb),dash)

func build_road() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in 960:
		var a := i*TAU/960.0; var b := (i+1)*TAU/960.0
		road_seg(st,a,b,rr(a),rr(b),i%2 == 0)
		road_seg(st,a,b,r2(a),r2(b),i%2 == 0)
	for s in SPOKES:
		var from := rr(s); var step := (r2(s)-from)/40.0
		for i in 40: road_seg(st,s,s,from+i*step,from+(i+1)*step,i%2 == 0)
	for i in 240:
		var p := lake_point(i*TAU/240.0,LAKE_ROAD); var q := lake_point((i+1)*TAU/240.0,LAKE_ROAD)
		road_line(st,Vector3(p.x,1.34,p.y),Vector3(q.x,1.34,q.y),i%2 == 0)
	for i in 120:
		var p := LINK_A.lerp(LINK_B,i/120.0); var q := LINK_A.lerp(LINK_B,(i+1)/120.0)
		road_line(st,Vector3(p.x,lerpf(1.34,ry(0.0)+0.14,i/120.0),p.y),Vector3(q.x,lerpf(1.34,ry(0.0)+0.14,(i+1)/120.0),q.y),i%2 == 0)
	inst(st.commit(),road_mat)

func build_lake() -> void:
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode cull_disabled; uniform vec3 sky_color : source_color = vec3(0.6,0.7,0.8); uniform float disc = 1.0; varying vec3 w; void vertex(){ w = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; } void fragment(){ if (disc > 0.5 && distance(UV,vec2(0.5)) > 0.5) discard; float g = sin(w.x*0.35+TIME*1.1)*sin(w.z*0.55-TIME*0.8)+sin((w.x+w.z)*0.13+TIME*0.5); ALBEDO = mix(vec3(0.03,0.2,0.3),sky_color,0.4)+vec3(0.04)*smoothstep(0.7,1.6,g); ROUGHNESS = 0.12; METALLIC = 0.3; }"
	water_mat.shader = sh
	water_mat.set_shader_parameter("disc",1.0)
	var plane := PlaneMesh.new(); plane.size = Vector2(300,490)
	inst(plane,water_mat).position = Vector3(LAKE.x,-2.0,LAKE.y)

func build_grass() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var x := cos(k*1.26)*0.25; var z := sin(k*1.26)*0.25
		for v in [Vector3(x-0.04,0,z),Vector3(x+0.04,0,z),Vector3(x*2,0.5+k%3*0.12,z*2)]:
			st.set_normal(Vector3.UP); st.add_vertex(v)
	grass_mesh = st.commit()
	var gsh := Shader.new(); gsh.code = "shader_type spatial;render_mode cull_disabled;uniform float fade = 48.0;void vertex(){VERTEX *= 1.0-smoothstep(fade*.65,fade,distance((MODEL_MATRIX*vec4(VERTEX,1.)).xyz,CAMERA_POSITION_WORLD));VERTEX.x+=sin(TIME*2.+MODEL_MATRIX[3].x+NODE_POSITION_WORLD.z+float(INSTANCE_ID))*.25*VERTEX.y*VERTEX.y;}void fragment(){ALBEDO=vec3(.34,.21,.035);EMISSION=vec3(.015,.009,0.);NORMAL=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;}"
	grass_mat.shader = gsh

func build_vegetation() -> void:
	await get_tree().process_frame
	kinds = [tree_cone(),tree_round(),tree_palm()]
	var cells := {}
	for ix in range(-82,83):
		gen_veg = (ix+82)/165.0
		if ix%6 == 0: await get_tree().process_frame  # dicicil supaya game cepat terbuka
		for iz in range(-82,83):
			var x := ix*14.0+hash2(ix,iz)*10.0-5.0
			var z := iz*14.0+hash2(iz,ix+7)*10.0-5.0
			if Vector2(x,z).length() > 1150 or road_dist(x,z) < 11: continue
			var shore := lake_d(Vector2(x,z))
			if shore < 92 or at_sea(x,z,6.0): continue
			if hash2(ix+31,iz+17) > (0.55 if forest(x,z) else 0.04): continue
			if reserved(x,z,3.0): continue
			var y := hgt(x,z)
			if y > 135: continue
			var kind := 2 if shore < 110 else 0 if forest(x,z) or y > 45 else 1
			var key := Vector3i(floori(x/150),floori(z/150),kind)
			if not cells.has(key): cells[key] = []
			var size := 0.8+hash2(ix,iz+3)*0.6
			var basis_t := Basis(Vector3.UP,hash2(ix+5,iz)*TAU).scaled(Vector3.ONE*size)
			cells[key].append(Transform3D(basis_t,Vector3(x,y-0.2,z)))
			trees[Vector2i(floori(x/4),floori(z/4))] = Vector2(x,z)
	tree_cells(cells,func(key): return kinds[key.z],"trees_near")
	var far := {}
	for key in cells:
		var k2 := Vector2i(key.x,key.y)
		if not far.has(k2): far[k2] = []
		far[k2].append_array(cells[key])
	var cheap := solid_mesh([[cylinder(0,2.3,6.5,4),Vector3(0,3.6,0),"314f31"]])
	tree_cells(far,func(_k): return cheap,"trees_far")
	if has_method("apply_quality"): call("apply_quality",get("level"))
	gen_veg = 1.0

func tree_cells(cells: Dictionary, mesh_for: Callable, group: String) -> void:
	for key in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_for.call(key); mm.instance_count = list.size()
		for i in list.size(): mm.set_instance_transform(i,list[i])
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.cast_shadow = 0
		add_child(o); o.add_to_group(group)

func update_grass(at: Vector3) -> void:
	var c := Vector2i(floori(at.x/16),floori(at.z/16))
	for k in grass.keys():
		if maxi(absi(k.x-c.x),absi(k.y-c.y)) > grass_r:
			grass[k].queue_free(); grass.erase(k)
	for r in grass_r+1:
		for i in range(-r,r+1):
			for j in range(-r,r+1):
				var k := c+Vector2i(i,j)
				if grass.has(k) or r > grass_r: continue
				var list := []
				var mid := Vector2(k.x*16+8,k.y*16+8)
				var near := near_sites(mid.x,mid.y)
				var river := river_dist(mid.x,mid.y) < 40
				var gap := 16.0/grass_n
				for a in grass_n:
					for b in grass_n:
						var gx := k.x*16+a*gap+hash2(k.x*20+a,k.y*20+b)*gap; var gz := k.y*16+b*gap+hash2(k.y*20+b,k.x*20+a)*gap
						var p := Vector2(gx,gz)
						if road_dist(gx,gz) <= 6.5 or lake_d(p) <= 62 or (river and on_river(gx,gz)) or at_sea(gx,gz,12.0): continue
						if near.any(func(s): return s["kind"] != "pole" and s["p"].distance_to(p) < (9.5 if s["kind"] == "spbu" else 4.0)): continue
						list.append(Transform3D(Basis(Vector3.UP,hash2(a,b)*6),Vector3(gx,hgt(gx,gz),gz)))
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = grass_mesh; mm.instance_count = list.size()
				for n in list.size(): mm.set_instance_transform(n,list[n])
				var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.cast_shadow = 0
				g.material_override = grass_mat
				add_child(g); grass[k] = g
				return

func set_weather() -> void:
	var w: Array = [["4f86c6","e9d3a4",1.1],["332c5e","f08a55",0.8],["3a434e","8d96a0",0.4]][weather]
	sky.sky_top_color = Color(w[0]); sky.sky_horizon_color = Color(w[1]); sky.ground_horizon_color = Color(w[1])
	env.fog_light_color = Color(w[1]); sun.light_energy = w[2]*0.75; wet = weather == 2
	env.fog_density = 0.006 if wet else 0.0018
