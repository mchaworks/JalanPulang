extends RefCounted
# Menggabungkan ratusan mesh kecil jadi beberapa surface (= jauh lebih sedikit draw call).
# Warna material dipindah ke vertex color; node yang bergerak tetap terpisah.

const MOVING := ["fw","bw","front","rider","needle","tangan","spion_l","spion_r","tangan_l","tangan_r"]
static var cache := {}
static var bahan := {}

static func optimize(root: Node3D, key: String) -> void:
	var groups: Array[Node] = [root]
	for n in MOVING:
		var g := root.find_child(n,true,false)
		if g: groups.append(g)
	for g in groups:
		var id := key+"/"+str(root.get_path_to(g))
		var found: Array = []
		_collect(g,g,Transform3D(),groups,found)
		if found.is_empty(): continue
		if not cache.has(id): cache[id] = _merge(found)
		for f in found: f[0].mesh = null
		var o := MeshInstance3D.new(); o.mesh = cache[id]; o.visibility_range_end = 600.0
		g.add_child(o)

static func _collect(n: Node, group: Node, xf: Transform3D, groups: Array[Node], out: Array) -> void:
	if n is MeshInstance3D and n.mesh: out.append([n,xf])
	for c in n.get_children():
		if c in groups or not c is Node3D: continue
		_collect(c,group,xf*c.transform,groups,out)

static func _merge(found: Array) -> ArrayMesh:
	var buckets := {}
	for f in found:
		var mi: MeshInstance3D = f[0]
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			var color := m.albedo_color if m else Color.WHITE
			var metal := snappedf(m.metallic,0.5) if m else 0.0
			var rough := snappedf(m.roughness,0.2) if m else 0.8
			var tex: Texture2D = m.albedo_texture if m else null
			var k := "%s|%s|%s" % [metal,rough,tex.get_rid().get_id() if tex else 0]
			if not buckets.has(k): buckets[k] = bucket(metal,rough,tex)
			append(buckets[k],mi.mesh.surface_get_arrays(s),f[1],color)
	return commit(buckets.values())

static func bucket(metal := 0.0, rough := 0.95, tex: Texture2D = null) -> Dictionary:
	return {"v":PackedVector3Array(),"n":PackedVector3Array(),"c":PackedColorArray(),"u":PackedVector2Array(),"i":PackedInt32Array(),"metal":metal,"rough":rough,"tex":tex}

static func append(b: Dictionary, a: Array, xf: Transform3D, color: Color) -> void:
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var base: int = b["v"].size()
	var nb := xf.basis.inverse().transposed()
	var has_n: bool = a[Mesh.ARRAY_NORMAL] != null
	var has_u: bool = a[Mesh.ARRAY_TEX_UV] != null
	for k in verts.size():
		b["v"].append(xf*verts[k])
		b["n"].append((nb*a[Mesh.ARRAY_NORMAL][k]).normalized() if has_n else Vector3.UP)
		b["c"].append(color)
		b["u"].append(a[Mesh.ARRAY_TEX_UV][k] if has_u else Vector2.ZERO)
	var idx := PackedInt32Array()
	if a[Mesh.ARRAY_INDEX] != null: idx = a[Mesh.ARRAY_INDEX]
	if idx.is_empty(): idx = PackedInt32Array(range(verts.size()))
	var flip := xf.basis.determinant() < 0
	for t in range(0,idx.size(),3):
		b["i"].append(base+idx[t])
		b["i"].append(base+idx[t+2 if flip else t+1])
		b["i"].append(base+idx[t+1 if flip else t+2])

static func commit(list: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for b in list:
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b["v"]; a[Mesh.ARRAY_NORMAL] = b["n"]; a[Mesh.ARRAY_COLOR] = b["c"]
		a[Mesh.ARRAY_INDEX] = b["i"]
		if b["tex"]: a[Mesh.ARRAY_TEX_UV] = b["u"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		var k := [b["metal"],b["rough"],b["tex"]]
		if not bahan.has(k):
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
			m.metallic = b["metal"]; m.roughness = b["rough"]; m.albedo_texture = b["tex"]
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			bahan[k] = m
		mesh.surface_set_material(mesh.get_surface_count()-1,bahan[k])
	return mesh
