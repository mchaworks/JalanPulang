extends Node3D
# Geometry clipmap: cincin grid bersarang yang mengikuti kamera. Tinggi dan warna dibaca shader
# dari tekstur seukuran titik tanah (7,5 m). Cincin terdalam memakai segitiga yang sama persis
# dengan permukaan tabrakan, jadi jalan tidak berubah.
const STEP := 7.5
const X0 := -1350.0
const NX := 361
const NZ := 481
const TINGKAT := 5    # petak 7,5 / 15 / 30 / 60 / 120 m
const BLOK := 16      # petak per blok; tiap cincin 4x4 blok (dipotong frustum per blok)
const GESER := 120.0  # pusat meloncat kelipatan petak terbesar: lubang antar cincin selalu pas

var tinggi := Image.create_empty(NX, NZ, false, Image.FORMAT_RGBF)  # R dekat, G jauh, B sangat jauh
var warna := Image.create_empty(NX, NZ, false, Image.FORMAT_RGBA8)  # A = 0: petak belum dibangun
var tex_tinggi: ImageTexture
var tex_warna: ImageTexture
var material: ShaderMaterial
var berubah := false
var terakhir := 0

func pasang(m: ShaderMaterial) -> void:
	material = m
	warna.fill(Color(0.29, 0.38, 0.21, 0.0))
	tex_tinggi = ImageTexture.create_from_image(tinggi)
	tex_warna = ImageTexture.create_from_image(warna)
	m.set_shader_parameter("klipmap", true)
	m.set_shader_parameter("peta_tinggi", tex_tinggi)
	m.set_shader_parameter("peta_warna", tex_warna)
	var grid := _grid()
	for l in TINGKAT:
		var s := STEP*(1 << l)
		for bx in range(-2, 2):
			for bz in range(-2, 2):
				if l > 0 and bx in [-1, 0] and bz in [-1, 0]: continue  # diisi cincin lebih halus
				var o := MeshInstance3D.new()
				o.mesh = grid; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				o.transform = Transform3D(Basis.from_scale(Vector3(s, 1, s)), Vector3(bx*BLOK*s, 0, bz*BLOK*s))
				o.custom_aabb = AABB(Vector3(0, -70, 0), Vector3(BLOK, 600, BLOK))
				add_child(o)

func _grid() -> ArrayMesh:
	var v := PackedVector3Array(); var nm := PackedVector3Array(); var idx := PackedInt32Array()
	var n := BLOK+1
	for i in n:
		for j in n:
			v.append(Vector3(i, 0, j)); nm.append(Vector3.UP)
	for i in BLOK:
		for j in BLOK:
			var a := i*n+j; var b := a+n
			idx.append_array(PackedInt32Array([a, b, a+1, b, b+1, a+1]))  # diagonal sama dengan mesh_height()
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nm; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

# data satu chunk (31x31 titik): tinggi (R,G,B berurutan) dan warna
func isi(cx: int, cz: int, h: PackedFloat32Array, c: PackedColorArray) -> void:
	for i in 31:
		for j in 31:
			var k := i*31+j
			tinggi.set_pixel(cx*30+i, cz*30+j, Color(h[k*3], h[k*3+1], h[k*3+2]))
			warna.set_pixel(cx*30+i, cz*30+j, Color(c[k], 1.0))
	berubah = true

func ikuti(mata: Vector3, segera := false) -> void:
	position = Vector3(X0+roundf((mata.x-X0)/GESER)*GESER, 0, X0+roundf((mata.z-X0)/GESER)*GESER)
	material.set_shader_parameter("mata", mata)
	# unggah tekstur paling sering 4x sedetik selama dunia masih dimuat
	if berubah and (segera or Time.get_ticks_msec()-terakhir > 250):
		tex_tinggi.update(tinggi); tex_warna.update(warna)
		berubah = false; terakhir = Time.get_ticks_msec()
