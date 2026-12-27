# Gaya low poly: warna rata, tanpa tekstur permukaan. Motor (dan spion) tidak disentuh.
const AKTIF := true  # bidang bersegi dan warna medan
const RATA := false  # true = buang tekstur permukaan (tampilan Phase 9.2)
const SLOT := ["albedo_texture","normal_texture","roughness_texture","detail_albedo","detail_normal"]

static func terapkan(game) -> void:
	if not RATA: return
	await _tanah(game.ground_mat)
	_jelajah(game,game.bike,{})

# Material tanah: tekstur diganti 1 piksel warna rata-ratanya (normal map rata-rata = permukaan datar).
# Hanya tekstur dari berkas / noise; ImageTexture dibiarkan karena bisa berisi data (mis. tinggi).
static func _tanah(m: Material) -> void:
	var sm := m as ShaderMaterial
	if sm == null or sm.shader == null: return
	for u in sm.shader.get_shader_uniform_list():
		var nama: String = u["name"]
		var t = sm.get_shader_parameter(nama)
		if t is NoiseTexture2D or t is CompressedTexture2D:
			var kecil = await _rata(t)
			if kecil: sm.set_shader_parameter(nama,kecil)
			print("LOWPOLY tanah %s: %s" % [nama,"diratakan" if kecil else "GAGAL"])
		elif t is Texture:
			print("LOWPOLY tanah %s: dibiarkan (%s)" % [nama,t.get_class()])

static func _rata(t: Texture2D) -> ImageTexture:
	if t is NoiseTexture2D and t.get_image() == null: await t.changed
	var img := t.get_image()
	if img == null or (img.is_compressed() and img.decompress() != OK): return null
	img.convert(Image.FORMAT_RGBA8); img.resize(32,32,Image.INTERPOLATE_TRILINEAR)
	var jumlah := Color(0,0,0,0)
	for x in 32:
		for y in 32: jumlah += img.get_pixel(x,y)
	var satu := Image.create(1,1,false,Image.FORMAT_RGBA8); satu.fill(jumlah/1024.0)
	return ImageTexture.create_from_image(satu)

# Material lain: tekstur noise dibuang; tekstur lain hanya dilaporkan (bisa berupa papan nama dll.)
static func _jelajah(n: Node, motor: Node, sudah: Dictionary) -> void:
	if n == motor: return
	var daftar: Array = []
	if n is GeometryInstance3D: daftar.append(n.material_override)
	var mesh: Mesh = null
	if n is MeshInstance3D:
		mesh = n.mesh
		if mesh:
			for i in mesh.get_surface_count(): daftar.append(n.get_surface_override_material(i))
	elif n is MultiMeshInstance3D and n.multimesh: mesh = n.multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count(): daftar.append(mesh.surface_get_material(i))
	for m in daftar:
		if not m is BaseMaterial3D or sudah.has(m): continue
		sudah[m] = true
		for slot in SLOT:
			var t = m.get(slot)
			if t == null: continue
			if t is NoiseTexture2D:
				m.set(slot,null)
				if slot == "normal_texture": m.normal_enabled = false
			else:
				print("LOWPOLY belum dihapus: %s %s %s" % [n.get_path(),slot,t.get_class()])
	for c in n.get_children(): _jelajah(c,motor,sudah)
