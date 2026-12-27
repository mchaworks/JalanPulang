extends Node3D
# Wisata aktif: kapal + pulau + paralayang. Ditambahkan setelah dunia jadi (main.gd),
# jadi _process-nya berjalan sesudah main dan boleh menimpa posisi dan kamera.
enum {JALAN, NAIK, KAPAL, TURUN, LARI, TERBANG, GONDOLA, DUDUK}
const AIR := -2.0
const R_PULAU := 16.0
var game
var mode := JALAN
var t := 0.0
var dermaga: Vector3; var pulau: Vector3; var bukit: Vector3
var kapal := Node3D.new(); var baling := Node3D.new(); var layang := Node3D.new()
var arah := 0.0; var laju := 0.0; var belok := 0.0
var dari: Vector3; var ke: Vector3
var di_pulau := false
var tombol := Button.new(); var pergi := Button.new(); var info := Label.new()
var tujuan := 0
var kam := Vector3.ZERO
var _mat := {}
const Orang := preload("res://scripts/karakter.gd")
var pose_mode := JALAN
var mesin_suara: AudioStreamPlayer; var angin_suara: AudioStreamPlayer; var api_suara: AudioStreamPlayer
var kabel: Array[Vector3] = []; var gondola := Node3D.new(); var jarak_g := 0.0; var arah_g := 1.0; var panjang := 0.0
var api := Node3D.new(); var lampu := OmniLight3D.new(); var menyala := false

func mat(warna: String) -> StandardMaterial3D:
	if not _mat.has(warna):
		var m := StandardMaterial3D.new(); m.albedo_color = Color(warna); m.roughness = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED; _mat[warna] = m
	return _mat[warna]

func benda(induk: Node3D, mesh: Mesh, at: Vector3, warna: String, rot := Vector3.ZERO) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = rata(mesh) if mesh is PrimitiveMesh else mesh; o.material_override = mat(warna)
	o.position = at; o.rotation = rot; induk.add_child(o); return o

func kotak(induk: Node3D, ukuran: Vector3, at: Vector3, warna: String, rot := Vector3.ZERO) -> void:
	var m := BoxMesh.new(); m.size = ukuran; benda(induk,m,at,warna,rot)

func silinder(r: float, h: float, sisi := 8, atas := -1.0) -> CylinderMesh:
	var m := CylinderMesh.new(); m.bottom_radius = r; m.top_radius = r if atas < 0.0 else atas
	m.height = h; m.radial_segments = sisi; m.rings = 0; return m

func baut(induk: Node3D, at: Vector3) -> void:  # ring + kepala segi enam
	for d in [[0.028,0.006,12,0.0,"8d9094"],[0.018,0.016,6,0.01,"55585c"]]:
		var o := benda(induk,silinder(d[0],d[1],d[2]),at+Vector3.UP*d[3],d[4])
		o.visibility_range_end = 25.0

func tali(induk: Node3D, a: Vector3, b: Vector3, r := 0.008, warna := "d9d4c2") -> void:
	var o := benda(induk,silinder(r,a.distance_to(b),4),(a+b)*0.5,warna)
	o.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

func _ready() -> void:
	var d := 75.0
	var p: Vector2 = game.lake_point(0.0,d)
	while d > 20.0 and game.hgt(p.x,p.y) > AIR-0.6:
		d -= 1.0; p = game.lake_point(0.0,d)
	dermaga = Vector3(p.x,AIR+0.45,p.y)
	pulau = Vector3(game.LAKE.x,AIR,game.LAKE.y-60.0)
	var tinggi := -INF
	for i in 36:
		for j in 36:
			var x := -520.0+i*20.0; var z := -260.0+j*20.0
			var h: float = game.hgt(x,z)
			if h > tinggi: tinggi = h; bukit = Vector3(x,h,z)
	_bangun_dermaga(); _bangun_pulau(); _bangun_kapal(); _bangun_layang()
	_bangun_camp(); _bangun_gondola()
	mesin_suara = _suara("motor_mid"); angin_suara = _suara("angin"); api_suara = _suara("unggun")
	var lapis := CanvasLayer.new(); add_child(lapis)
	for b in [[tombol,0.42],[pergi,0.04]]:
		var n: Button = b[0]; lapis.add_child(n)
		n.anchor_left = 0.5; n.anchor_right = 0.5; n.anchor_top = b[1]; n.anchor_bottom = b[1]
		n.offset_left = -130; n.offset_right = 130; n.offset_bottom = 56
	lapis.add_child(info); info.anchor_left = 0.3; info.anchor_top = 0.14
	tombol.pressed.connect(_aksi); pergi.pressed.connect(_pindah)
	pergi.text = "Wisata: ke Dermaga"

var _rata := {}
func rata(m: PrimitiveMesh) -> ArrayMesh:  # normal per bidang, mesh yang sama dipakai ulang
	var a := m.get_mesh_arrays()
	var kunci := hash(a)
	if not _rata.has(kunci):
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var titik := []
		for i in a[Mesh.ARRAY_INDEX]: titik.append(v[i])
		_rata[kunci] = _jala(titik)
	return _rata[kunci]

func _jala(titik: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for v in titik: st.add_vertex(v)
	st.generate_normals(); return st.commit()

func segi4(d: Array, a: Vector3, b: Vector3, c: Vector3, e: Vector3) -> void:
	d.append_array([a,b,c,a,c,e])

func gabung(n: Node3D) -> void:  # satu mesh per warna
	var alat := {}
	for o in n.get_children():
		if not o is MeshInstance3D: continue
		var m: Material = o.material_override
		if not alat.has(m):
			alat[m] = SurfaceTool.new(); alat[m].begin(Mesh.PRIMITIVE_TRIANGLES)
		alat[m].append_from(o.mesh,0,o.transform); o.free()
	for m in alat:
		var h := MeshInstance3D.new(); h.mesh = alat[m].commit(); h.material_override = m; n.add_child(h)
		if m in [mat("8d9094"),mat("55585c")] and h.mesh.get_aabb().size.length() < 30.0: h.visibility_range_end = 40.0

func cincin(induk: Node3D, r: float, tebal: float, at: Vector3, warna: String, rot := Vector3.ZERO) -> void:
	var m := TorusMesh.new(); m.inner_radius = r-tebal; m.outer_radius = r+tebal; m.rings = 10; m.ring_segments = 5
	benda(induk,m,at,warna,rot)

func batu(induk: Node3D, at: Vector3, r: float, warna: String) -> void:
	var m := SphereMesh.new(); m.radius = r; m.height = r*1.3; m.radial_segments = 6; m.rings = 2
	benda(induk,m,at,warna,Vector3(0,at.x*3.0,0.15))

func _bangun_dermaga() -> void:
	var ke_air: Vector3 = Vector3(game.LAKE.x,dermaga.y,game.LAKE.y)-dermaga
	var n := Node3D.new(); add_child(n); n.position = dermaga; n.rotation.y = atan2(ke_air.x,ke_air.z)
	for i in 36:
		var z := -4.0+i*0.34
		kotak(n,Vector3(2.4+(i%2)*0.08,0.09,0.3),Vector3(0,0,z),["8a6440","7a5636","96704a"][i%3])
		for x in [-1.05,1.05]:
			for dz in [-0.08,0.08]: baut(n,Vector3(x,0.05,z+dz))
	for x in [-1.0,1.0]: kotak(n,Vector3(0.14,0.18,12.1),Vector3(x,-0.14,1.9),"5a4330")
	for i in 5:
		var z := -3.6+i*2.8
		for x in [-1.25,1.25]:
			benda(n,silinder(0.11,3.2,7),Vector3(x,-1.2,z),"5a4330")
			cincin(n,0.12,0.02,Vector3(x,-0.3,z),"3c4038")
			benda(n,silinder(0.14,0.1,7,0.05),Vector3(x,0.45,z),"3c4038")
		tali(n,Vector3(-1.25,-0.2,z),Vector3(1.25,-1.4,z),0.05,"6b5034")
		tali(n,Vector3(1.25,-0.2,z),Vector3(-1.25,-1.4,z),0.05,"6b5034")
	for i in 7:  # pagar sisi kiri
		var z := -3.9+i*1.7
		kotak(n,Vector3(0.09,0.95,0.09),Vector3(-1.2,0.5,z),"7a5636"); baut(n,Vector3(-1.2,1.0,z))
		if i < 6:
			for y in [0.55,0.95]: tali(n,Vector3(-1.2,y,z),Vector3(-1.2,y-0.06,z+1.7),0.025,"d9c9a0")
	for z in [2.0,5.0,7.6]:  # ban peredam dan tambatan
		cincin(n,0.3,0.09,Vector3(1.32,-0.2,z),"222222",Vector3(0,0,PI/2))
		benda(n,silinder(0.08,0.3,8),Vector3(1.0,0.2,z),"2f3438"); cincin(n,0.11,0.025,Vector3(1.0,0.27,z),"d9c9a0")
	kotak(n,Vector3(0.1,2.4,0.1),Vector3(-1.2,1.2,-4.2),"2f3438")
	benda(n,silinder(0.2,0.3,6,0.12),Vector3(-1.2,2.5,-4.2),"ffe27a"); benda(n,silinder(0.28,0.16,6,0.02),Vector3(-1.2,2.74,-4.2),"2f3438")
	dari = dermaga+n.basis.z*8.0+n.basis.x*2.4
	kapal.position = Vector3(dari.x,AIR,dari.z); arah = n.rotation.y
	gabung(n)

func _bangun_pulau() -> void:
	var n := Node3D.new(); add_child(n); n.position = pulau
	benda(n,silinder(R_PULAU+4.0,2.0,14,R_PULAU),Vector3(0,-0.6,0),"d8c393")
	benda(n,silinder(R_PULAU-4.0,0.5,12,R_PULAU-7.0),Vector3(0,0.55,0),"71893c")
	for i in 24:
		var a := i*TAU/24.0
		batu(n,Vector3(cos(a),0,sin(a))*(R_PULAU+0.5+(i%3))+Vector3.UP*0.3,0.3+(i%4)*0.18,["77736a","8d8778","6f6a5e"][i%3])
		if i%2: batu(n,Vector3(cos(a),0,sin(a))*(8.5+i%3)+Vector3.UP*0.9,0.45,["3f6b32","567d38"][i%4/2])
	for i in 6:  # nyiur: batang beruas, pelepah menekuk, kelapa
		var at := Vector3(cos(i*1.9),0,sin(i*1.9))*(5.0+i%3)
		var condong := at.normalized()*0.12
		for k in 9:
			benda(n,silinder(0.24-k*0.011,0.6,6,0.18-k*0.009),at+condong*(k*k*0.12)+Vector3.UP*(1.0+k*0.56),"72543d" if k%2 else "86654a")
		var puncak := at+condong*7.7+Vector3.UP*5.9
		for k in 7:
			var h := Vector3(sin(k*0.9),0,cos(k*0.9)); var sm := Vector3(h.z,0,-h.x)*0.42
			var tengah := puncak+h*1.3+Vector3.UP*0.35; var ujung := puncak+h*2.7-Vector3.UP*0.6
			benda(n,_jala([puncak,tengah+sm,tengah,puncak,tengah,tengah-sm,tengah+sm,ujung,tengah,tengah,ujung,tengah-sm]),Vector3.ZERO,"3f6b32" if k%2 else "4f8a3a")
		for k in 3: batu(n,puncak+Vector3(cos(k*2.1)*0.2,-0.25,sin(k*2.1)*0.2),0.17,"6b5034")
	gabung(n)

func _bangun_kapal() -> void:
	add_child(kapal)
	var irisan := []  # z, setengah lebar, lunas
	for d in [[-2.4,0.8,0.0],[-1.8,0.96,-0.1],[-0.8,1.08,-0.16],[0.4,1.07,-0.16],[1.3,0.86,-0.08],[2.1,0.5,0.08],[2.8,0.03,0.45]]:
		var z: float = d[0]; var w: float = d[1]; var y: float = d[2]
		irisan.append([Vector3(-w,0.62,z),Vector3(-w*0.9,0.34,z),Vector3(-w*0.55,y,z),Vector3(w*0.55,y,z),Vector3(w*0.9,0.34,z),Vector3(w,0.62,z)])
	var atas := []; var bawah := []
	for i in 6:
		for k in 5:
			segi4(atas if k == 0 or k == 4 else bawah,irisan[i][k],irisan[i+1][k],irisan[i+1][k+1],irisan[i][k+1])
	for k in range(1,5): bawah.append_array([irisan[0][0],irisan[0][k],irisan[0][k+1]])
	benda(kapal,_jala(atas),Vector3.ZERO,"f0e6d0"); benda(kapal,_jala(bawah),Vector3.ZERO,"b9472f")
	for i in 6:
		for k in [0,5]:
			var a: Vector3 = irisan[i][k]; var b: Vector3 = irisan[i+1][k]
			tali(kapal,a,b,0.065,"8a6440")
			for j in 3: baut(kapal,a.lerp(b,j/3.0)+Vector3.UP*0.065)
		for k in 5: tali(kapal,irisan[i][k]*Vector3(0.96,1,1),irisan[i][k+1]*Vector3(0.96,1,1),0.025,"7a5636")  # gading
	for x in [-0.36,-0.12,0.12,0.36]: kotak(kapal,Vector3(0.22,0.04,3.6),Vector3(x,0.06,-0.4),"96704a")
	for z in [-1.5,0.0,1.3]:
		kotak(kapal,Vector3(1.9,0.08,0.34),Vector3(0,0.45,z),"8a6440")
		for x in [-0.82,0.82]:
			baut(kapal,Vector3(x,0.5,z)); kotak(kapal,Vector3(0.08,0.4,0.2),Vector3(x,0.25,z),"5a4330")
	cincin(kapal,0.28,0.08,Vector3(-1.1,0.4,0.0),"e4572e",Vector3(0,0,PI/2))
	for k in 4: kotak(kapal,Vector3(0.19,0.11,0.11),Vector3(-1.1,0.4+sin(k*PI/2)*0.28,cos(k*PI/2)*0.28),"f0e6d0")
	for x in [-0.6,0.65]:  # dayung
		tali(kapal,Vector3(x,0.55,-1.0),Vector3(x,0.55,0.9),0.035,"c9a24a"); kotak(kapal,Vector3(0.2,0.04,0.5),Vector3(x,0.55,1.1),"c9a24a")
	for i in 3: cincin(kapal,0.2-i*0.02,0.028,Vector3(0,0.12+i*0.05,1.9),"d9c9a0")
	kotak(kapal,Vector3(0.4,0.3,0.32),Vector3(0.4,0.24,0.6),"a0784c")
	tali(kapal,Vector3(0,0.6,2.75),Vector3(0,1.5,2.75),0.025,"6b5034")
	benda(kapal,_jala([Vector3(0,1.5,2.75),Vector3(0,1.15,2.75),Vector3(0,1.32,2.2)]),Vector3.ZERO,"e4572e")
	kotak(kapal,Vector3(0.4,0.22,0.5),Vector3(0,0.86,-2.6),"2f3438"); benda(kapal,silinder(0.26,0.2,8,0.14),Vector3(0,1.07,-2.6),"b9472f")
	kotak(kapal,Vector3(0.5,0.18,0.14),Vector3(0,0.64,-2.45),"6b7075")
	benda(kapal,silinder(0.07,0.9,8),Vector3(0,0.25,-2.65),"6b7075")
	kotak(kapal,Vector3(0.36,0.03,0.26),Vector3(0,-0.05,-2.68),"6b7075")
	tali(kapal,Vector3(0,0.9,-2.35),Vector3(0.3,0.95,-1.8),0.03,"222222")
	for x in [-0.18,0.18]:
		for z in [-2.8,-2.42]: baut(kapal,Vector3(x,0.98,z))
	kapal.add_child(baling); baling.position = Vector3(0,-0.25,-2.78)
	for k in 3:
		var sudu := Node3D.new(); baling.add_child(sudu); sudu.rotation.z = k*TAU/3.0
		kotak(sudu,Vector3(0.11,0.22,0.02),Vector3(0,0.14,0),"c9a24a",Vector3(0,0.5,0))
	gabung(kapal)

func _sayap(u: float, k: int) -> Vector3:  # titik pada profil sayap
	var p: Vector2 = [Vector2(0.5,0),Vector2(0.28,0.2),Vector2(-0.1,0.15),Vector2(-0.5,0),Vector2(0.0,-0.02),Vector2(0.36,-0.07)][k%6]
	return Vector3(u*5.2,6.2-u*u*1.8+p.y*(1.0-absf(u)*0.5),p.x*(2.0-absf(u)*0.9))

func _bangun_layang() -> void:
	add_child(layang); layang.visible = false
	for i in 18:
		var u := -1.0+i/9.0; var v := u+1.0/9.0
		var kain := []; var mulut := []
		for k in 6: segi4(mulut if k == 5 else kain,_sayap(u,k),_sayap(v,k),_sayap(v,k+1),_sayap(u,k+1))
		benda(layang,_jala(kain),Vector3.ZERO,["e4572e","f3a712","f0e6d0"][(i/2)%3]); benda(layang,_jala(mulut),Vector3.ZERO,"333333")
		for k in 6: tali(layang,_sayap(u,k),_sayap(u,k+1),0.012,"333333")
	for x in [-0.28,0.28]:
		var riser := Vector3(x,1.55,0)
		for j in 4:
			var u := signf(x)*(0.12+j*0.27)
			for k in [5,4]:
				var simpul := riser.lerp(_sayap(u,k),0.6)
				tali(layang,riser,simpul,0.009,"d9d4c2")
				for du in [-0.1,0.1]: tali(layang,simpul,_sayap(u+du,k),0.005,"d9d4c2")
		cincin(layang,0.048,0.013,Vector3(x,1.52,0),"aab0b6",Vector3(PI/2,0,0))
		tali(layang,riser,Vector3(x*0.8,0.8,-0.1),0.025,"222222")
		tali(layang,Vector3(x*0.8,0.75,-0.1),Vector3(x*0.7,0.7,0.3),0.022,"222222")
		for y in [0.82,1.2]: baut(layang,Vector3(x*0.85,y,-0.05))
	kotak(layang,Vector3(0.5,0.1,0.42),Vector3(0,0.7,-0.1),"222222")
	kotak(layang,Vector3(0.46,0.66,0.14),Vector3(0,1.05,-0.32),"2d4a6b",Vector3(-0.15,0,0))
	kotak(layang,Vector3(0.36,0.24,0.14),Vector3(0,0.85,-0.45),"e4572e")
	tali(layang,Vector3(-0.22,1.15,0.08),Vector3(0.22,1.15,0.08),0.018,"222222"); kotak(layang,Vector3(0.07,0.05,0.03),Vector3(0,1.15,0.1),"aab0b6")
	tali(layang,Vector3(-0.2,0.3,0.6),Vector3(0.2,0.3,0.6),0.018,"aab0b6")  # pedal gas
	gabung(layang)

func _suara(nama: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var st = load("res://audio/%s.ogg" % nama); st.loop = true
	p.stream = st; add_child(p); return p

func _putar(p: AudioStreamPlayer, on: bool, db: float, nada := 1.0) -> void:
	p.volume_db = db; p.pitch_scale = nada
	if on != p.playing: p.playing = on

func _bangun_camp() -> void:
	var n := Node3D.new(); add_child(n); n.position = pulau+Vector3(0,0.8,0)
	var o := Vector3(-4,0,0); var depan := Vector3(0,0,1.2)
	var kain := []
	for sisi in [-1.0,1.0]:
		var kaki := o+Vector3(sisi*1.15,0.03,0); var puncak := o+Vector3(0,1.35,0)
		segi4(kain,puncak-depan,puncak+depan,kaki+depan,kaki-depan)
		benda(n,_jala([puncak+depan*1.01,kaki+depan*1.01,kaki+depan+Vector3(sisi*0.25,0,0.35)]),Vector3.ZERO,"f3a712")  # pintu tersingkap
		for z in [-1.2,1.2]:
			var pasak := o+Vector3(sisi*2.0,0.05,z*1.5)
			tali(n,o+Vector3(0,1.35,z),pasak); tali(n,pasak-Vector3.UP*0.1,pasak+Vector3(sisi*0.08,0.14,0),0.02,"aab0b6"); baut(n,pasak+Vector3.UP*0.14)
	kain.append_array([o+Vector3(0,1.35,-1.2),o+Vector3(-1.15,0.03,-1.2),o+Vector3(1.15,0.03,-1.2)])
	benda(n,_jala(kain),Vector3.ZERO,"d9622b")
	kotak(n,Vector3(2.3,0.04,2.4),o+Vector3(0,0.02,0),"2d4a6b")
	tali(n,o+Vector3(0,1.37,-1.25),o+Vector3(0,1.37,1.25),0.03,"6b7075")
	for i in 12:
		var a := i*TAU/12.0
		batu(n,Vector3(cos(a)*0.68,0.07,sin(a)*0.68),0.15+(i%3)*0.03,"77736a")
	for i in 5:
		var h := Vector3(sin(i*TAU/5.0),0,cos(i*TAU/5.0))
		tali(n,h*0.55+Vector3.UP*0.05,h*0.05+Vector3.UP*0.4,0.07,"5a4330")
	var tiga := []
	for i in 3:
		tiga.append(Vector3(sin(i*TAU/3.0)*0.9,0,cos(i*TAU/3.0)*0.9)); tali(n,tiga[i],Vector3.UP*1.7,0.025,"2f3438")
	baut(n,Vector3.UP*1.7); tali(n,Vector3.UP*1.7,Vector3.UP*1.2,0.008,"6b7075")
	benda(n,silinder(0.2,0.24,8,0.24),Vector3.UP*1.08,"2f3438"); cincin(n,0.24,0.015,Vector3.UP*1.2,"6b7075")
	benda(n,silinder(0.2,1.6,7),Vector3(0,0.2,2.0),"6b5034",Vector3(0,0,PI/2))
	for x in [-0.81,0.81]:
		benda(n,silinder(0.17,0.03,7),Vector3(x,0.2,2.0),"c9a06a",Vector3(0,0,PI/2)); cincin(n,0.09,0.008,Vector3(x*1.02,0.2,2.0),"8a6440",Vector3(0,0,PI/2))
	var t0 := Vector3(-2.4,0,1.7)  # ransel dan lentera
	kotak(n,Vector3(0.45,0.55,0.3),t0+Vector3(0,0.28,0),"3f6b32"); kotak(n,Vector3(0.32,0.2,0.1),t0+Vector3(0,0.2,0.19),"567d38")
	benda(n,silinder(0.11,0.5,8),t0+Vector3(0,0.66,0),"b9472f",Vector3(0,0,PI/2))
	benda(n,silinder(0.1,0.2,6),t0+Vector3(0.6,0.14,0),"ffe27a"); benda(n,silinder(0.14,0.08,6,0.03),t0+Vector3(0.6,0.28,0),"2f3438")
	cincin(n,0.1,0.01,t0+Vector3(0.6,0.36,0),"2f3438",Vector3(PI/2,0,0))
	n.add_child(api)
	for i in 6:
		var lidah := benda(api,silinder(0.2-i*0.022,0.75-i*0.08,4,0.0),Vector3(sin(i*2.4)*0.14,0.45,cos(i*2.4)*0.14),["e4572e","f3a712","ffe27a"][i/2])
		var m: StandardMaterial3D = lidah.material_override.duplicate(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lidah.material_override = m
	lampu.light_color = Color("ff9a3c"); lampu.omni_range = 11.0; lampu.position.y = 0.9; api.add_child(lampu)
	api.visible = false
	gabung(n)

func _bangun_gondola() -> void:
	var arah_darat := Vector3(dermaga.x-game.LAKE.x,0,dermaga.z-game.LAKE.y).normalized()
	var a := dermaga+arah_darat*12.0; var b := bukit+Vector3(8,0,8)
	var hull: Array[Vector2] = []  # selubung atas: kabel selalu di atas tanah
	for i in 101:
		var p := a.lerp(b,i/100.0)
		var q := Vector2(i/100.0,game.hgt(p.x,p.z)+(3.2 if i == 0 or i == 100 else 14.0))
		while hull.size() > 1 and (hull[-1]-hull[-2]).cross(q-hull[-2]) >= 0.0: hull.pop_back()
		hull.append(q)
	for q in hull:
		var p := a.lerp(b,q.x); p.y = q.y
		var dasar: float = game.hgt(p.x,p.z)
		if kabel.size() > 0: tali(self,kabel[-1],p,0.05,"333333"); panjang += kabel[-1].distance_to(p)
		kabel.append(p)
		var yaw := atan2(b.x-a.x,b.z-a.z); var samping := Vector3(cos(yaw),0,-sin(yaw))
		for x in [-1.8,1.8]:
			var kaki: Vector3 = p+samping*x
			benda(self,silinder(0.2,p.y-dasar+0.3,6,0.11),Vector3(kaki.x,(p.y+dasar)*0.5,kaki.z),"6b7075")
			kotak(self,Vector3(0.7,0.25,0.7),Vector3(kaki.x,dasar+0.1,kaki.z),"8d8778",Vector3(0,yaw,0))
			for k in 4: baut(self,Vector3(kaki.x+cos(k*PI/2)*0.25,dasar+0.24,kaki.z+sin(k*PI/2)*0.25))
			cincin(self,0.22,0.07,p+samping*signf(x)*0.25,"2f3438",Vector3(0,yaw,PI/2))
		kotak(self,Vector3(3.8,0.18,0.18),p+Vector3.UP*0.3,"b9472f",Vector3(0,yaw,0))
	var yaw_s := atan2(b.x-a.x,b.z-a.z)
	for p in [kabel[0],kabel[-1]]:  # stasiun beratap
		var st := Node3D.new(); add_child(st); st.position = p-Vector3.UP*3.0; st.rotation.y = yaw_s
		for i in 14: kotak(st,Vector3(5.0,0.12,0.33),Vector3(0,-0.1,-2.3+i*0.35),"8a6440" if i%2 else "96704a")
		for x in [-2.3,2.3]:
			for z in [-2.0,2.0]:
				kotak(st,Vector3(0.18,4.0,0.18),Vector3(x,1.9,z),"5a4330")
				for y in [0.1,3.7]: baut(st,Vector3(x,y,z+0.1))
			segi4_atap(st,x)
		gabung(st)
	gabung(self)
	add_child(gondola)
	kotak(gondola,Vector3(1.7,0.12,1.7),Vector3(0,0,0),"2f3438")
	kotak(gondola,Vector3(1.9,0.14,1.9),Vector3(0,2.25,0),"b9472f")
	for x in [-0.8,0.8]:
		for z in [-0.8,0.8]:
			kotak(gondola,Vector3(0.08,2.2,0.08),Vector3(x,1.15,z),"f0e6d0")
			for y in [0.08,1.0,2.34]: baut(gondola,Vector3(x,y,z))
		kotak(gondola,Vector3(0.06,0.08,1.6),Vector3(x,1.0,0),"f0e6d0")
	for x in [-0.82,0.82]:
		kotak(gondola,Vector3(0.05,0.85,1.6),Vector3(x,0.5,0),"b9472f")
		kotak(gondola,Vector3(0.34,0.08,1.4),Vector3(x*0.75,0.5,0),"8a6440")
		for z in [-0.4,0.4]: tali(gondola,Vector3(x,1.0,z),Vector3(x,2.2,z),0.02,"f0e6d0")
	kotak(gondola,Vector3(1.5,0.85,0.05),Vector3(0,0.5,-0.82),"b9472f")
	benda(gondola,silinder(1.25,0.3,4,0.4),Vector3(0,2.46,0),"f0e6d0",Vector3(0,PI/4,0))
	tali(gondola,Vector3(0,2.5,0),Vector3(0,3.0,0),0.06,"6b7075")
	benda(gondola,silinder(0.16,0.1,10),Vector3(0,3.0,0),"222222",Vector3(0,0,PI/2))
	for k in 3: tali(gondola,Vector3(0,3.0,0),Vector3(0,3.0+cos(k*TAU/3)*0.15,sin(k*TAU/3)*0.15),0.015,"aab0b6")
	gabung(gondola); gondola.position = kabel[0]-Vector3.UP*3.0

func segi4_atap(st: Node3D, x: float) -> void:
	var d := []
	segi4(d,Vector3(0,4.5,-2.4),Vector3(0,4.5,2.4),Vector3(x*1.2,3.8,2.4),Vector3(x*1.2,3.8,-2.4))
	benda(st,_jala(d),Vector3.ZERO,"b9472f")

func _titik_kabel(j: float) -> Vector3:
	for i in kabel.size()-1:
		var l := kabel[i].distance_to(kabel[i+1])
		if j <= l: return kabel[i].lerp(kabel[i+1],j/l)
		j -= l
	return kabel[-1]

func _pindah() -> void:
	if mode != JALAN or not game.foot: return
	var ke_bukit := tujuan == 1
	game.ppos = bukit if ke_bukit else dermaga
	di_pulau = false
	tujuan = 1-tujuan
	pergi.text = "Wisata: ke Bukit Paralayang" if tujuan == 1 else "Wisata: ke Dermaga"

func _pilihan() -> String:
	if mode == KAPAL:
		if kapal.position.distance_to(pulau) < R_PULAU+8.0: return "Turun di Pulau"
		if kapal.position.distance_to(dermaga) < 14.0: return "Turun di Dermaga"
		return ""
	if mode == DUDUK: return "Berdiri"
	if mode != JALAN or not game.foot: return ""
	if di_pulau and game.ppos.distance_to(pulau+Vector3.UP*0.8) < 2.0: return "Matikan Api" if menyala else "Nyalakan Api Unggun"
	if di_pulau and game.ppos.distance_to(pulau+Vector3(0,0.8,2.0)) < 3.0: return "Duduk Santai"
	var g := Vector2(gondola.position.x,gondola.position.z)
	if Vector2(game.ppos.x,game.ppos.z).distance_to(g) < 6.0: return "Naik Kereta Gantung"
	if game.ppos.distance_to(kapal.position) < (9.0 if di_pulau else 7.0): return "Naik Kapal"
	if Vector2(game.ppos.x-bukit.x,game.ppos.z-bukit.z).length() < 14.0: return "Terbang Paralayang"
	return ""

func _aksi() -> void:
	match _pilihan():
		"Nyalakan Api Unggun", "Matikan Api": menyala = not menyala; api.visible = menyala
		"Duduk Santai": mode = DUDUK; arah = PI; game.ppos = pulau+Vector3(0,0.55,2.0)
		"Berdiri": mode = JALAN
		"Naik Kereta Gantung":
			arah_g = 1.0 if jarak_g < panjang*0.5 else -1.0
			var tuju := (kabel[-1]-kabel[0])*arah_g
			arah = atan2(tuju.x,tuju.z); mode = GONDOLA
		"Naik Kapal": dari = game.ppos; mode = NAIK; t = 0.0; di_pulau = false
		"Turun di Pulau":
			di_pulau = true
			var keluar := (kapal.position-pulau).normalized()
			ke = pulau+keluar*(R_PULAU-2.0)+Vector3.UP*0.45; mode = TURUN; t = 0.0
		"Turun di Dermaga": ke = dermaga; mode = TURUN; t = 0.0
		"Terbang Paralayang":
			# menghadap ke arah danau
			arah = atan2(game.LAKE.x-bukit.x,game.LAKE.y-bukit.z)
			mode = LARI; t = 0.0; laju = 0.0; layang.visible = true

func _process(dt: float) -> void:
	if game.in_menu or game.photo:
		tombol.visible = false; pergi.visible = false
		for p in [mesin_suara,angin_suara,api_suara]: p.stop()
		return
	dt = minf(dt,0.05)
	var s: Vector2 = game.hud.stick.limit_length(1.0)
	var waktu := Time.get_ticks_msec()*0.001
	var maju := Vector3(sin(arah),0,cos(arah))
	match mode:
		GONDOLA:
			jarak_g = clampf(jarak_g+arah_g*12.0*dt,0.0,panjang)
			gondola.position = _titik_kabel(jarak_g)-Vector3.UP*3.0
			gondola.rotation = Vector3(sin(waktu*1.4)*0.02,arah,sin(waktu*1.1)*0.025)
			game.ppos = gondola.position+Vector3.UP*0.06
			if jarak_g == (panjang if arah_g > 0.0 else 0.0):
				mode = JALAN; game.ppos.y = game.ground(game.ppos.x,game.ppos.z)
		NAIK, TURUN:  # loncat melengkung
			t = minf(t+dt/0.8,1.0)
			var a: Vector3 = dari if mode == NAIK else kapal.position+Vector3.UP*0.2
			var b: Vector3 = kapal.position+Vector3.UP*0.2 if mode == NAIK else ke
			game.ppos = a.lerp(b,smoothstep(0.0,1.0,t))+Vector3.UP*sin(t*PI)*0.9
			if t >= 1.0: mode = KAPAL if mode == NAIK else JALAN
		KAPAL:
			laju = move_toward(laju,-s.y*9.0,dt*(3.0 if absf(s.y) > 0.1 else 1.5))
			belok = lerpf(belok,-s.x,dt*3.0)
			arah += belok*dt*clampf(laju/5.0,-1.0,1.0)
			var baru := kapal.position+maju*laju*dt
			var ujung := baru+maju*2.8*signf(laju)
			if game.hgt(ujung.x,ujung.z) < AIR-0.3 and ujung.distance_to(pulau) > R_PULAU+2.0: kapal.position = baru
			else: laju = 0.0
			game.ppos = kapal.position-maju*1.5-Vector3.UP*0.05  # duduk di bangku belakang
			game.pyaw = arah
			baling.rotate_z(laju*dt*8.0)
			game.splash_at(kapal.position-maju*2.8,absf(laju) > 2.0)
		LARI:  # sayap mengembang dari belakang sambil berlari
			t += dt/2.5; laju = minf(laju+dt*3.5,8.0)
			game.ppos += maju*laju*dt
			game.ppos.y = game.ground(game.ppos.x,game.ppos.z)
			if t >= 1.0: mode = TERBANG
		TERBANG:
			belok = lerpf(belok,-s.x,dt*1.8)
			arah += belok*dt*0.7
			laju = lerpf(laju,9.0-s.y*4.0,dt)
			var naik := -1.0-absf(belok)*0.7-maxf(0.0,laju-9.0)*0.35
			if game.ppos.distance_to(Vector3(game.LAKE.x,game.ppos.y,game.LAKE.y+170.0)) < 60.0: naik += 2.6  # termal
			game.ppos += (maju*laju+Vector3.UP*naik)*dt
			var alas: float = maxf(game.ground(game.ppos.x,game.ppos.z),game.water_level(game.ppos.x,game.ppos.z))
			t += dt
			if game.ppos.y <= alas and t > 2.0:
				game.ppos.y = alas; mode = JALAN; layang.visible = false
				var halus := laju < 7.0
				game.call("toast","Mendarat mulus!" if halus else "Mendarat keras. Tarik stik ke bawah sebelum menyentuh tanah")
	# goyangan kapal di air
	if mode != KAPAL: laju = laju if mode in [LARI,TERBANG] else 0.0
	kapal.position.y = AIR+sin(waktu*1.6)*0.05
	kapal.rotation = Vector3(sin(waktu*1.3)*0.025-(laju*0.008 if mode == KAPAL else 0.0),arah if mode == KAPAL else kapal.rotation.y,sin(waktu*1.1)*0.04+(belok*0.12 if mode == KAPAL else 0.0))
	game.wisata_aktif = mode != JALAN
	if mode == JALAN and game.foot:  # lantai dermaga dan pulau
		var lokal: Vector3 = (game.ppos-dermaga).rotated(Vector3.UP,-atan2(game.LAKE.x-dermaga.x,game.LAKE.y-dermaga.z))
		var di_dermaga := absf(lokal.x) < 1.6 and lokal.z > -4.5 and lokal.z < 8.3
		if di_pulau or di_dermaga:
			var lantai := dermaga.y+0.05
			if di_pulau:
				var geser := Vector2(game.ppos.x-pulau.x,game.ppos.z-pulau.z).limit_length(R_PULAU-1.0)
				game.ppos.x = pulau.x+geser.x; game.ppos.z = pulau.z+geser.y
				lantai = AIR+(0.8 if geser.length() < R_PULAU-6.0 else 0.4)
			# walk() menganggap ini berenang (2,5 m/s): tambah sampai kecepatan jalan
			var st: Vector2 = game.hud.stick.limit_length(1.0)
			var depan := Vector3(sin(game.pyaw),0,cos(game.pyaw)); var kanan := Vector3(-depan.z,0,depan.x)
			game.ppos += (depan*-st.y+kanan*st.x)*3.5*dt
			game.cam.position.y += lantai-game.ppos.y
			game.ppos.y = lantai; game.ped.position = game.ppos
	if mode == JALAN: kam = game.cam.position
	else:
		game.ped.visible = true
		game.ped.position = game.ppos; game.ped.rotation.y = arah
		var jauh := 9.0 if mode == TERBANG else 7.0
		var mau: Vector3 = game.ppos-maju*jauh+Vector3.UP*(3.8 if mode in [LARI,TERBANG] else 3.0)
		kam = kam.lerp(mau,minf(1.0,dt*5.0)); game.cam.position = kam
		game.cam.look_at(game.ppos+Vector3.UP*(2.6 if mode in [LARI,TERBANG] else 1.0))
	if layang.visible:
		var buka := smoothstep(0.0,1.0,minf(t,1.0)) if mode == LARI else 1.0
		var ayun := sin(waktu*1.7)*0.03
		layang.position = game.ppos
		layang.rotation = Vector3(lerpf(-1.4,0.0,buka)+ayun,arah,-belok*0.35+ayun)
		game.ped.rotation = Vector3(0,arah,-belok*0.25)
	else: game.ped.rotation.x = 0.0; game.ped.rotation.z = 0.0
	if mode != pose_mode:  # ganti pose sekali saat mode berubah
		pose_mode = mode
		game.ped.set_process(not mode in [KAPAL,TERBANG,DUDUK,GONDOLA])
		if mode in [KAPAL,DUDUK]: game.ped.atur(Orang.duduk())
		elif mode == GONDOLA: game.ped.atur(Orang.berdiri())
		elif mode == TERBANG:
			var p := Orang.berdiri()
			p["pinggul"] = Vector3(0,0.82,-0.1); p["bungkuk"] = -0.12; p["lutut"] = Vector3.UP
			p["kaki"] = [Vector3(0.12,0.4,0.55),Vector3(-0.12,0.4,0.55)]
			p["tangan"] = [Vector3(0.28,1.45,0.02),Vector3(-0.28,1.45,0.02)]
			game.ped.atur(p)
	_putar(mesin_suara,mode == KAPAL,-12.0+absf(laju)*0.6,0.6+absf(laju)*0.07)
	_putar(angin_suara,mode in [TERBANG,GONDOLA],-6.0 if mode == TERBANG else -16.0,0.8+laju*0.04)
	_putar(api_suara,menyala and game.ppos.distance_to(pulau) < 30.0,-4.0)
	lampu.light_energy = 1.6+sin(waktu*13.0)*0.25+sin(waktu*7.3)*0.2
	api.scale.y = 1.0+sin(waktu*9.0)*0.12
	var teks := _pilihan()
	tombol.visible = teks != ""; tombol.text = teks
	pergi.visible = mode == JALAN and game.foot
	info.visible = mode == TERBANG
	if info.visible:
		info.text = "Tinggi %d m  |  %d km/j" % [int(game.ppos.y-AIR),int(laju*3.6)]
