extends "res://scripts/world.gd"
# Phase B: keluarga aset alam dan aturan penempatannya (semua dari hash2, sama di semua HP)

var rock_grid := {}

func slope(x: float, z: float) -> float:
	return Vector2(hgt(x+2.0,z)-hgt(x-2.0,z),hgt(x,z+2.0)-hgt(x,z-2.0)).length()/4.0

func can_place(x: float, z: float, r: float, max_slope := 0.6) -> bool:
	var p := Vector2(x,z)
	if road_dist(x,z) < 6.5+r or reserved(x,z,r+0.5) or cleared(p,r) or at_sea(x,z,6.0+r) or lake_d(p) < 62.0: return false
	if Rect2(-48,48,64,80).grow(r).has_point(p): return false  # area wisata Ranau (parkir, warung, dermaga)
	for q in ZONES:
		if p.distance_to(q[1]) < q[3]+4.0+r: return false
	var sea_dir := Vector2.from_angle(SEA_A-0.06)
	if p.dot(sea_dir) > 800.0 and absf(p.dot(sea_dir.orthogonal())) < 32.0: return false  # Pantai Senja
	return slope(x,z) <= max_slope

func solid(p: Vector2, tall := false) -> bool:
	if super.solid(p,tall): return true
	var c := Vector2i(floori(p.x/16),floori(p.y/16))
	for i in range(-1,2):
		for j in range(-1,2):
			for b in rock_grid.get(c+Vector2i(i,j),[]):
				if p.distance_to(b[0]) < b[1]: return true
	return false

func block_rock(p: Vector2, r: float) -> void:
	for i in range(-1,2):
		for j in range(-1,2):
			var k := Vector2i(floori(p.x/16)+i,floori(p.y/16)+j)
			if not rock_grid.has(k): rock_grid[k] = []
			rock_grid[k].append([p,r])

# bagian: [mesh, posisi, warna, basis]
func compose(parts: Array) -> ArrayMesh:
	var b := Merge.bucket()
	for q in parts: Merge.append(b,q[0].get_mesh_arrays(),Transform3D(q[3] if q.size() > 3 else Basis(),q[1]),Color(q[2]))
	return Merge.commit([b])

func limb(from: Vector3, to: Vector3, r: float, c: String, tip := 0.5) -> Array:
	var d := to-from
	return [cylinder(r*tip,r,d.length(),4),(from+to)*0.5,c,Basis(Quaternion(Vector3.UP,d.normalized()))]

func pine(v: int) -> ArrayMesh:
	# [tinggi batang, tebal, lebar tajuk, lapisan, alas tajuk, geser]
	var s: Array = [[5.0,0.22,1.8,6,3.6,0.1],[2.8,0.38,2.9,4,2.2,0.0],[3.4,0.26,2.2,3,2.6,0.45]][v]
	var parts := [[cylinder(s[1]*0.6,s[1],s[0]+2.0,5),Vector3(0,(s[0]+2.0)/2,0),["4f3a2a","5c4330","463526"][v]]]
	for k in s[3]:
		var t: float = float(k)/s[3]
		parts.append([cylinder(0,s[2]*(1.0-t*0.65),2.6,7),Vector3(s[5]*(k%2*2-1),s[4]+k*1.35,s[5]*0.5*(k%3-1)),["233f2d","2d5038","3a6142","44704a"][(k+v)%4]])
	return compose(parts)

func broad(v: int) -> ArrayMesh:
	var th: float = [0.3,0.55,0.18][v]; var h: float = [3.4,2.6,4.8][v]
	var parts := [[cylinder(th*0.6,th,h,6),Vector3(0,h/2,0),["5a4330","4a3a2c","8a7a62"][v]]]
	var crowns: Array = [
		[[0,4.6,0,2.0],[1.3,5.6,0.4,1.4],[-1.2,5.1,-0.6,1.2],[0.2,6.4,-0.8,1.1],[-0.3,5.0,1.4,1.0]],
		[[0,4.3,0,2.1],[2.3,4.0,0.3,1.7],[-2.2,4.2,0.5,1.6],[0.4,4.1,-2.1,1.5],[-0.5,3.9,2.0,1.4],[0.2,5.4,0.1,1.4]],
		[[0,6.0,0,1.3],[0.8,6.9,0.3,0.9],[-0.6,7.5,-0.3,0.8],[-0.9,5.3,0.6,0.7]]][v]
	for i in crowns.size():
		var c: Array = crowns[i]; var at := Vector3(c[0],c[1],c[2])
		parts.append(limb(Vector3(0,h*0.75,0),at,th*0.45,"5a4330"))
		parts.append([ball(c[3],c[3]*[1.6,1.3,1.8][v]),at,[["44602d","5a7a36","4d6b32"],["36592a","47692f","577a35"],["6d8c3c","829a44","5f7f36"]][v][i%3]])
	return compose(parts)

# palem segaya pohon lain: batang gemuk melengkung, pelepah tebal melengkung turun, hijau yang sama
func palm(v: int) -> ArrayMesh:
	var top := Vector3(0.3,5.8,0) if v == 0 else Vector3(1.5,5.1,0)
	var bend := Vector3(-0.15-0.25*v,0,0)
	var p1 := top*0.34+bend; var p2 := top*0.68+bend
	var parts := [limb(Vector3.ZERO,p1,0.38,"5a4330",0.82),limb(p1,p2,0.32,"5a4330",0.85),limb(p2,top,0.28,"5a4330",0.82),
		[ball(0.6,0.95),top,"44602d",Basis()]]
	for k in 3: parts.append([ball(0.22,0.4),top+Vector3(cos(k*2.1)*0.38,-0.42,sin(k*2.1)*0.38),"6b4a22",Basis()])
	var b := Merge.bucket()
	for q in parts: Merge.append(b,q[0].get_mesh_arrays(),Transform3D(q[3],q[1]),Color(q[2]))
	var greens := ["44602d","5a7a36","4d6b32"]
	var n := 9+v
	for k in n:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var d := Vector3(cos(k*TAU/n+v),0,sin(k*TAU/n+v)); var side := Vector3(-d.z,0,d.x)
		var lift := 1.3 if k%3 == 0 else 0.8
		var reach := 2.6+hash2(k,v)*0.6
		var rib := []; var left := []; var right := []
		for s in 6:
			var t := s/5.0
			var at := top+d*reach*t+Vector3.UP*(0.2+lift*sin(t*PI)-1.5*t*t)
			var w := 0.62*sin(minf(1.0,t*0.9+0.08)*PI)
			rib.append(at+Vector3.UP*0.14*(1.0-t))
			left.append(at+side*w-Vector3.UP*w*0.35); right.append(at-side*w-Vector3.UP*w*0.35)
		for s in 5:
			for quad_ in [[left[s],rib[s],rib[s+1],left[s+1]],[rib[s],right[s],right[s+1],rib[s+1]]]:
				for t in [[0,1,2],[0,2,3]]:
					var a: Vector3 = quad_[t[0]]; var e: Vector3 = quad_[t[1]]; var c: Vector3 = quad_[t[2]]
					if (e-a).cross(c-a).y > 0.0:
						var swap := e; e = c; c = swap
					var normal := (c-a).cross(e-a).normalized()
					for p in [a,e,c]:
						st.set_normal(normal); st.add_vertex(p)
		Merge.append(b,st.commit_to_arrays(),Transform3D(),Color(greens[k%3]))
	return Merge.commit([b])

# helai daun/rumput: dipakai untuk rumput tinggi, pakis, rumput kering, penutup tanah
func tuft(n: int, h: float, spread: float, w: float, low: String, high: String, droop := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	for k in n:
		var a := k*2.4; var d := Vector3(cos(a),0,sin(a)); var side := Vector3(-d.z,0,d.x)*w
		var base := d*spread*0.2*(k%3); var mid := base+d*spread*0.6+Vector3.UP*h*(0.6+0.4*hash2(k,n))
		var tip := base+d*spread*1.2+Vector3.UP*(mid.y*(1.3-droop))
		for q in [[base-side*0.4,low],[base+side*0.4,low],[mid+side,high],[base-side*0.4,low],[mid+side,high],[mid-side,high],[mid-side,high],[mid+side,high],[tip,high]]:
			st.set_color(Color(q[1])); st.add_vertex(q[0])
		for t in [[0,2,1],[3,5,4],[6,8,7]]:  # sisi belakang, normal tetap ke atas
			for j in t:
				var v: Array = [[base-side*0.4,low],[base+side*0.4,low],[mid+side,high],[base-side*0.4,low],[mid+side,high],[mid-side,high],[mid-side,high],[mid+side,high],[tip,high]][j]
				st.set_color(Color(v[1])); st.add_vertex(v[0])
	return st.commit()

func flower_clump(petal: String) -> ArrayMesh:
	var parts := []
	for k in 7:
		var p := Vector3(cos(k*2.4)*0.09*k,0,sin(k*2.4)*0.09*k); var h := 0.22+0.2*hash2(k,3)
		parts.append([cylinder(0.01,0.015,h,3),p+Vector3.UP*h*0.5,"4f7a2c"])
		parts.append([ball(0.07,0.09),p+Vector3.UP*h,petal])
	return compose(parts)

func bush(v: int) -> ArrayMesh:
	var cols: Array = [["55702f","6c8236","48632a"],["3f6b2c","55802f","6d9438"]][v]
	var parts := []
	for k in 6:
		var a := k*2.4; var r := 0.55-k*0.05
		parts.append([ball(r,r*(1.5+v*0.5)),Vector3(cos(a)*0.4*(k%3),r*0.6+v*0.15*(k%2),sin(a)*0.4*(k%3)),cols[k%3]])
	return compose(parts)

func stone(seed_: int, jag: float, tall: float) -> ArrayMesh:
	var a := ball(0.7,1.3).get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in a[Mesh.ARRAY_INDEX]:
		var p := v[i]
		var k := 1.0-jag*0.5+hash2(snappedf(p.x,0.01)+p.y*3.0+seed_,snappedf(p.z,0.01))*jag
		st.set_color(Color.WHITE); st.add_vertex(p*k*Vector3(1,tall,1))
	st.generate_normals()
	return st.commit()

func tree_near(p: Vector2, r: float) -> bool:
	var reach := ceili(r/4.0)
	var c := Vector2i(floori(p.x/4),floori(p.y/4))
	for i in range(-reach,reach+1):
		for j in range(-reach,reach+1):
			var key := c+Vector2i(i,j)
			if trees.has(key) and p.distance_to(trees[key]) < r: return true
	return false

func build_undergrowth() -> void:
	# nama: [mesh, warna instance]
	var lib := {
		"kerikil":[stone(1,0.5,0.6),"8a8478"], "batu":[stone(2,0.7,0.8),"7d776c"], "landmark":[stone(3,0.8,1.1),"767066"],
		"tepi":[stone(4,0.3,0.5),"6a665c"], "gunung":[stone(5,1.0,1.4),"6d6a66"],
		"tinggi":[tuft(14,1.0,0.35,0.04,"3d5a22","a3b354",0.2),"ffffff"], "kering":[tuft(11,0.6,0.3,0.03,"7a6a38","d0b870"),"ffffff"],
		"pakis":[tuft(9,0.45,0.65,0.16,"254a22","5f9440",0.6),"ffffff"], "penutup":[tuft(12,0.08,0.55,0.13,"36561f","6f8f38",0.5),"ffffff"],
		"semak0":[bush(0),"ffffff"], "semak1":[bush(1),"ffffff"],
		"bunga0":[flower_clump("f4e04d"),"ffffff"], "bunga1":[flower_clump("f08a9b"),"ffffff"], "bunga2":[flower_clump("ffffff"),"ffffff"]}
	var cells := {}
	for ix in range(-92,93):
		if work_full():  # dicicil sesuai jatah frame, bukan tiap 4 kolom
			await get_tree().process_frame
			work_begin()
		for iz in range(-92,93):
			var x := ix*12.0+hash2(ix+3,iz)*11.0; var z := iz*12.0+hash2(iz,ix+9)*11.0
			var roll := hash2(ix+71,iz+13); var pick := hash2(ix+19,iz+47)
			var shore := lake_d(Vector2(x,z))
			if Vector2(x,z).length() > 1100 or roll > (0.9 if shore < 105 else 0.55): continue
			var y := hgt(x,z)
			if y > 135: continue
			var kind := ""; var size := 0.7+hash2(ix,iz+21)*0.7
			if shore < 100: kind = "tepi" if pick < 0.4 else "tinggi"
			elif y > 25 or slope(x,z) > 0.25: kind = "gunung" if pick < 0.2 else "kering"
			elif forest(x,z): kind = "pakis" if pick < 0.45 else "penutup" if pick < 0.75 else "semak0"
			elif road_dist(x,z) < 20: kind = "bunga0" if pick < 0.35 else "semak0" if pick < 0.5 else "batu" if pick < 0.6 else "penutup"
			else: kind = "tinggi" if noise(x/60,z/60) > 0.55 else "kering" if pick < 0.5 else "semak0" if pick < 0.62 else "batu" if pick < 0.66 else "penutup"
			if roll < 0.004 and shore > 105: kind = "landmark"; size = 2.6+pick*1.8
			var rocky := kind in ["batu","landmark","gunung"]
			var r := size*(0.8 if rocky else 0.4)
			if not can_place(x,z,r if kind != "landmark" else r+5.0,1.2 if rocky else 0.6): continue
			# batu tidak boleh menembus batang pohon
			if rocky and tree_near(Vector2(x,z),size*0.7+0.4): continue
			var base_y: float = footing(x,z,size*0.5)-0.2*size if rocky or kind == "tepi" else y-0.05
			if (rocky and size > 0.95): block_rock(Vector2(x,z),size*0.6)
			var key := [kind,floori(x/150),floori(z/150)]
			if not cells.has(key): cells[key] = []
			var basis_t := Basis(Vector3.UP,pick*TAU*7.0).scaled(Vector3.ONE*size)
			cells[key].append([Transform3D(basis_t,Vector3(x,base_y,z)),kind])
	# rumpun rapat tepi jalan: berkelompok, ada celah pandang
	var paths := road_net()
	var seg := 0
	for path: PackedVector2Array in paths:
		for i in path.size()-1:
			seg += 1
			if work_full():
				await get_tree().process_frame
				work_begin()
			var a: Vector2 = path[i]; var side := (path[i+1]-a).normalized().orthogonal()
			for s: float in [-1.0,1.0]:
				var n := hash2(a.x+s,a.y)
				if noise(a.x/35.0+s*9.0,a.y/35.0) < 0.5: continue
				var q: Vector2 = a+side*s*(7.2+n*4.0)
				var size := 0.9+hash2(a.y,a.x+s)*0.7
				var kind: String = "pakis" if forest(q.x,q.y) else ["tinggi","semak0","tinggi","bunga0"][int(noise(q.x/20.0,q.y/20.0)*7.9)%4]
				if not can_place(q.x,q.y,size*0.4): continue
				var key := [kind,floori(q.x/150),floori(q.y/150)]
				if not cells.has(key): cells[key] = []
				cells[key].append([Transform3D(Basis(Vector3.UP,n*40.0).scaled(Vector3.ONE*size),Vector3(q.x,hgt(q.x,q.y)-0.05,q.y)),kind])
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.roughness = 1.0
	# batch kecil digabung per petak 150 m: node MultiMesh jauh lebih sedikit, culling tetap jalan
	var packed := {}
	for key in cells:
		var k := Vector2i(key[1],key[2])
		if not packed.has(k): packed[k] = []
		packed[k].append_array(cells[key])
	cells = packed
	for key in cells:
		var list: Array = cells[key]
		# satu mesh per jenis, dikelompokkan: warna instance dibagi rata, jadi bisa digabung
		var groups := {}
		for e in list:
			if not groups.has(e[1]): groups[e[1]] = []
			groups[e[1]].append(e[0])
		for kind in groups:
			var sub: Array = groups[kind]; var e2: Array = lib[kind]
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
			mm.mesh = e2[0]; mm.instance_count = sub.size()
			for i in sub.size():
				var o: Vector3 = sub[i].origin; var t := 0.85+hash2(o.x,o.z)*0.3
				mm.set_instance_transform(i,sub[i]); mm.set_instance_color(i,Color(e2[1])*Color(t,t,t))
			var node := MultiMeshInstance3D.new(); node.multimesh = mm; node.material_override = m; node.cast_shadow = 0
			var lo := Vector2(sub[0].origin.x,sub[0].origin.z); var hi := lo
			for t in sub:
				lo = lo.min(Vector2(t.origin.x,t.origin.z)); hi = hi.max(Vector2(t.origin.x,t.origin.z))
			node.set_meta("r",lo.distance_to(hi)*0.5)
			add_child(node); node.add_to_group("detail" if kind == "landmark" else "clutter")
