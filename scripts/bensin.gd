extends Node
# Bensin: konsumsi, simpan, SPBU (layar pompa, jalur isi, lampu kanopi), dan animasi pengisian.
const TANGKI := 12.0            # liter
const JARAK_PENUH := 30000.0    # meter per tangki penuh
const JENIS := [["Pertalite",10000],["Pertamax",12500]]
const TUTUP := Vector3(0,1.112,0.32)  # lubang tangki, koordinat badan motor

var game
var pompa := []                 # {pos, basis, layar:[Label3D]}
var ui: CanvasLayer; var buka: Button; var panel: PanelContainer; var isi_panel: VBoxContainer
var cam: Camera3D
const Nozel := preload("res://scripts/nozel.gd")
const WARNA := ["2f8a4e","2c62b0"]  # Pertalite, Pertamax
var gantung := {}  # [pompa, sisi, jenis] -> {nozel, selang, jangkar, rumah}
var petugas; var tutup: Node3D; var engsel: Node3D; var ajakan: Label3D
var aktif := {}; var tujuan := Vector3.ZERO; var arah_tuju := 0.0; var d := 1.0; var jalan := 1.0
var sentuh := {}
var tahap := ""                 # "", "pilih", "ambil", "isi", "simpan"
var jenis := 0; var waktu := 0.0; var target := 0.0; var masuk := 0.0; var dekat := -1
var info: Label; var bar: ProgressBar; var t_simpan := 0.0; var sudah_ingat := false

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://bensin.cfg") == OK: game.fuel = clampf(cfg.get_value("motor","fuel",0.6),0.0,1.0)
	_bangun_spbu()
	ui = CanvasLayer.new(); ui.layer = 4; add_child(ui)
	buka = _tombol("",_buka); ui.add_child(buka); buka.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); buka.offset_top = 70
	buka.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel = PanelContainer.new(); ui.add_child(panel); panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; panel.grow_vertical = Control.GROW_DIRECTION_BEGIN; panel.offset_bottom = -12
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.05,0.06,0.09,0.92); sb.set_corner_radius_all(18); sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel",sb)
	isi_panel = VBoxContainer.new(); isi_panel.add_theme_constant_override("separation",10); panel.add_child(isi_panel)
	panel.visible = false; buka.visible = false
	cam = Camera3D.new(); cam.fov = 50; add_child(cam)
	petugas = preload("res://scripts/petugas.gd").new(); add_child(petugas); petugas.visible = false
	tutup = Node3D.new(); add_child(tutup); tutup.visible = false
	engsel = Node3D.new(); engsel.position = Vector3(0,0.012,-0.032); tutup.add_child(engsel)
	for k in [[tutup,Vector3(0,0.006,0),0.028,"0b0b0c"],[engsel,Vector3(0,0,0.032),0.034,"c9ced3"]]:
		var m := CylinderMesh.new(); m.top_radius = k[2]; m.bottom_radius = k[2]; m.height = 0.008
		var i := MeshInstance3D.new(); i.mesh = m; i.position = k[1]; i.material_override = Nozel.bahan(k[3],0.6,0.3); k[0].add_child(i)
	ajakan = Label3D.new(); ajakan.text = "KETUK POMPA\nuntuk isi bensin"; ajakan.font_size = 48; ajakan.pixel_size = 0.0032
	ajakan.billboard = BaseMaterial3D.BILLBOARD_ENABLED; ajakan.no_depth_test = true; ajakan.outline_size = 14
	ajakan.modulate = Color("ffe27a"); add_child(ajakan); ajakan.visible = false

func _bahan(warna: String, nyala := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(warna); m.roughness = 0.6
	if nyala > 0.0: m.emission_enabled = true; m.emission = Color(warna); m.emission_energy_multiplier = nyala
	return m

func _kotak(induk: Node, p: Vector3, u: Vector3, warna: String, nyala := 0.0) -> void:
	var m := BoxMesh.new(); m.size = u
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = _bahan(warna,nyala); i.position = p
	i.visibility_range_end = 120.0; induk.add_child(i)

func _label(induk: Node, p: Vector3, putar: float, teks: String, px: float, warna: Color) -> Label3D:
	var l := Label3D.new(); l.text = teks; l.position = p; l.rotation.y = putar; l.pixel_size = px
	l.font_size = 48; l.modulate = warna; l.outline_size = 0; l.visibility_range_end = 60.0; induk.add_child(l)
	return l

func _bangun_spbu() -> void:
	for s in game.sites():
		if s["kind"] != "spbu": continue
		var akar := Node3D.new(); akar.position = game.road_point(s["a"],s["off"]); akar.rotation.y = s["h"]; add_child(akar)
		for x: float in [-2.6,0.0,2.6]: _kotak(akar,Vector3(x,4.38,0),Vector3(0.18,0.03,8.6),"fff6d8",2.0)  # lampu kanopi
		for x: float in [-4.08,4.08]:
			_kotak(akar,Vector3(x,4.62,0),Vector3(0.04,0.12,10.14),"d8342a",0.5)
		for z: float in [-2.0,2.0]:
			for dz: float in [-0.4,0.4]: _kotak(akar,Vector3(0,1.55,z+dz),Vector3(0.07,0.72,0.07),"9aa0a8")  # tiang layar
			_kotak(akar,Vector3(0,2.15,z),Vector3(0.36,0.52,1.1),"1b1d22")
			_kotak(akar,Vector3(0,2.45,z),Vector3(0.4,0.08,1.16),"d8342a",0.6)
			var layar := []
			for sisi: float in [-1.0,1.0]:
				layar.append(_label(akar,Vector3(sisi*0.186,2.15,z),sisi*PI/2,"0,00 L\nRp0",0.0036,Color("7dffb0")))
				for dz: float in [-1.15,1.15]: _kotak(akar,Vector3(sisi*1.35,0.212,z+dz),Vector3(1.5,0.006,0.08),"f4c430")
				var l := _label(akar,Vector3(sisi*2.35,0.215,z),sisi*PI/2,"ISI DI SINI",0.006,Color("f4c430")); l.rotation.x = -PI/2
			pompa.append({"pos":akar.transform*Vector3(0,0,z),"akar":akar,"z":z,"layar":layar})
			for sisi: float in [-1.0,1.0]:
				for j in 2:
					var oz := z+(0.3 if j == 0 else -0.3)
					_kotak(akar,Vector3(sisi*0.33,1.16,oz),Vector3(0.06,0.2,0.12),"2a2a2c")
					var n := Nozel.buat(WARNA[j]); add_child(n); n.global_transform = _di_tempat(akar,sisi,oz)
					var pipa := MeshInstance3D.new(); pipa.material_override = Nozel.bahan("141414",0.0,0.5); pipa.visibility_range_end = 60.0; add_child(pipa)
					var jangkar: Vector3 = akar.to_global(Vector3(sisi*0.34,0.62,oz))
					Nozel.selang(pipa,jangkar,n.global_transform,akar.global_position.y+0.21)
					gantung[[pompa.size()-1,sisi,j]] = {"nozel":n,"selang":pipa,"jangkar":jangkar,"rumah":n.global_transform}

func _di_tempat(akar: Node3D, sisi: float, z: float) -> Transform3D:
	var b := Basis(Vector3.UP,akar.rotation.y-sisi*PI/2)*Basis(Vector3.RIGHT,0.3)
	return Transform3D(b.scaled(Vector3.ONE*1.15),akar.to_global(Vector3(sisi*0.52,1.2,z)))

func _rp(n: int) -> String:
	var s := str(n); var h := ""
	while s.length() > 3: h = "."+s.right(3)+h; s = s.left(-3)
	return "Rp"+s+h

func _tombol(teks: String, aksi: Callable) -> Button:
	var b := Button.new(); b.text = teks; b.custom_minimum_size = Vector2(108,40); b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(aksi)
	return b

func _baris(isi: Array) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation",8); h.alignment = BoxContainer.ALIGNMENT_CENTER
	for n in isi: h.add_child(n)
	isi_panel.add_child(h)

func _judul(teks: String) -> Label:
	var l := Label.new(); l.text = teks; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; isi_panel.add_child(l)
	return l

func _kosongkan() -> void:
	for n in isi_panel.get_children(): isi_panel.remove_child(n); n.queue_free()

func _buka() -> void:
	if dekat < 0:  # motor mogok jauh dari SPBU
		game.fuel = minf(1.0,game.fuel+1.0/TANGKI); _simpan(); game.toast("Beli bensin eceran 1 L, "+_rp(13000)); return
	game.matikan_mesin(); game.vel = Vector2.ZERO; game.mengisi = true; buka.visible = false; game.hud.visible = false; game.hud.set_process_input(false); game.hud.touches.clear(); game.hud.stick = Vector2.ZERO
	game.hud.stick_id = -1; game.hud.look_id = -1; game.lean = 0; ajakan.visible = false
	# rapikan motor ke jalur isi, sejajar pompa, tangki pas di depan pompa
	var p: Dictionary = pompa[dekat]; var akar: Node3D = p["akar"]
	var lokal: Vector3 = akar.to_local(game.pos)
	var sisi := 1.0 if lokal.x >= 0.0 else -1.0
	var maju := 1.0 if cos(game.yaw-akar.rotation.y) >= 0.0 else -1.0
	arah_tuju = akar.rotation.y+(0.0 if maju > 0.0 else PI)
	tujuan = akar.to_global(Vector3(sisi*1.25,lokal.y,p["z"]-0.32*maju))
	d = 1.0 if (p["pos"]-tujuan).dot(Vector3(cos(arah_tuju),0,-sin(arah_tuju))) >= 0.0 else -1.0
	aktif = {"sisi":sisi}
	cam.global_transform = game.cam.global_transform; cam.current = true
	_menu_pilih()

func _menu_pilih() -> void:
	tahap = "pilih"; _kosongkan(); panel.visible = true
	_judul("Tangki %.1f dari %.0f L" % [game.fuel*TANGKI,TANGKI])
	var pilih := []
	for i in JENIS.size():
		var b := _tombol("%s  %s" % [JENIS[i][0],_rp(JENIS[i][1])], func(): jenis = i; _menu_pilih())
		b.modulate = Color.WHITE if i == jenis else Color(1,1,1,0.45); pilih.append(b)
	_baris(pilih)
	var sisa: float = (1.0-game.fuel)*TANGKI
	var jumlah := []
	for n in [20000,50000]: jumlah.append(_tombol(_rp(n), func(): _mulai(minf(sisa,float(n)/JENIS[jenis][1]))))
	jumlah.append(_tombol("Isi penuh", func(): _mulai(sisa)))
	jumlah.append(_tombol("Batal", _selesai))
	_baris(jumlah)

func _mulai(liter: float) -> void:
	if liter < 0.05: game.toast("Tangki sudah penuh"); return
	target = liter; masuk = 0.0; waktu = 0.0; tahap = "ambil"; _kosongkan()
	info = _judul(""); info.add_theme_font_size_override("font_size",30)
	bar = ProgressBar.new(); bar.custom_minimum_size = Vector2(360,14); bar.show_percentage = false; bar.max_value = 1.0; isi_panel.add_child(bar)
	_baris([_tombol("Stop", func(): if tahap == "isi": tahap = "simpan"; waktu = 0.0)])
	aktif["j"] = jenis; aktif.merge(gantung[[dekat,aktif["sisi"],jenis]],true)

func _selesai() -> void:
	if masuk > 0.0: game.toast("Terisi %.2f L %s, %s" % [masuk,JENIS[jenis][0],_rp(int(masuk*JENIS[jenis][1]))])
	tahap = ""; masuk = 0.0; panel.visible = false; tutup.visible = false
	if aktif.has("nozel"): _taruh(aktif["rumah"])
	aktif = {}
	game.mengisi = false; game.hud.visible = true; game.cam.current = true; game.hud.set_process_input(true); _simpan()

func _simpan() -> void:
	var cfg := ConfigFile.new(); cfg.set_value("motor","fuel",game.fuel); cfg.save("user://bensin.cfg")

func _taruh(t: Transform3D) -> void:
	var n: Node3D = aktif["nozel"]
	n.global_transform = t
	# selang dilewatkan di sisi kanan petugas supaya tidak menembus badannya
	var rumah: Transform3D = aktif["rumah"]
	var samping: Vector3 = -petugas.global_transform.basis.x*0.45*minf(1.0,t.origin.distance_to(rumah.origin))
	Nozel.selang(aktif["selang"],aktif["jangkar"],t,pompa[dekat]["akar"].global_position.y+0.21,samping)

func _hadap(v: Vector3) -> float: return atan2(v.x,v.z)
func _siaga(p: Dictionary) -> Vector3:  # tempat petugas menunggu, di ujung pulau pompa
	return p["akar"].to_global(Vector3(0,0.37,p["z"]-0.72*signf(p["z"])))

# satu garis waktu: 0 = petugas menunggu, habis = corong di dalam tangki. Menyimpan = diputar mundur.
func _adegan(t: float, mundur: bool) -> void:
	var p: Dictionary = pompa[dekat]; var akar: Node3D = p["akar"]
	var motor: Transform3D = game.body.global_transform
	var tangki: Vector3 = motor*TUTUP
	var sisi: float = aktif["sisi"]
	var rumah: Transform3D = aktif["rumah"]
	var siaga := _siaga(p)
	var ambil: Vector3 = akar.to_global(Vector3(sisi*0.72,0.21,akar.to_local(rumah.origin).z+0.22))
	var kerja: Vector3 = motor*Vector3(d*0.66,0,0.62); kerja.y = motor.origin.y
	var ke_tangki := tangki-kerja; ke_tangki.y = 0.0; ke_tangki = ke_tangki.normalized()
	var hadap := _hadap(ke_tangki)
	var pos := siaga; var putar := _hadap(ambil-siaga); var ayun := 0.0; var bungkuk := 0.05
	var kanan := Vector3.INF; var kiri := Vector3.INF; var buka_tutup := 0.0; var fase := 0.0
	var di_tangan := t >= 0.9
	if t < 0.6:
		var k := smoothstep(0.0,0.6,t)
		pos = siaga.lerp(ambil,k); ayun = sin(k*PI); fase = k*siaga.distance_to(ambil)*5.0
		if mundur: putar += PI
	elif t < 1.1:
		pos = ambil; putar = _hadap(rumah.origin-ambil)
		kanan = ambil.lerp(rumah.origin,sin(clampf((t-0.6)/0.5,0.0,1.0)*PI*0.5) if t < 0.9 else 1.0)
		kanan.y = lerpf(0.9+ambil.y,rumah.origin.y,smoothstep(0.6,0.9,t))
	elif t < 1.1+jalan:
		var k := smoothstep(0.0,1.0,(t-1.1)/jalan)
		pos = ambil.lerp(kerja,k); putar = _hadap(kerja-ambil)+(PI if mundur else 0.0)
		ayun = minf(1.0,sin(k*PI)*2.0); fase = k*ambil.distance_to(kerja)*5.0
		putar = lerp_angle(putar,hadap,smoothstep(0.75,1.0,k))
	else:
		pos = kerja; putar = hadap
		var u := t-1.1-jalan
		buka_tutup = smoothstep(0.1,0.5,u)
		bungkuk = 0.05+0.3*smoothstep(0.0,0.6,u)
		if u < 0.7: kiri = (kerja+Vector3.UP*0.95).lerp(tangki+Vector3.UP*0.04,sin(clampf(u/0.7,0.0,1.0)*PI))
	petugas.global_position = pos; petugas.rotation.y = putar
	var bawa := Basis(Vector3.UP,putar)
	if di_tangan and t >= 0.9 and t < 1.1+jalan:
		kanan = pos+bawa*Vector3(-0.26,0.96,0.18)
		if t < 1.3: kanan = rumah.origin.lerp(kanan,smoothstep(0.9,1.3,t))
	var masuk_k := smoothstep(0.5,1.3,t-1.1-jalan)
	var pose_bawa := Transform3D(bawa*Basis(Vector3.RIGHT,0.9),pos+bawa*Vector3(-0.26,0.96,0.18))
	var miring := Basis(Vector3.UP,hadap)*Basis(Vector3.RIGHT,0.55)
	var pose_isi := Transform3D(miring,tangki+Vector3.DOWN*0.02-miring*(Nozel.UJUNG*1.15))
	if tahap == "isi": pose_isi.origin.y += sin(Time.get_ticks_msec()*0.035)*0.0025
	var nt := pose_bawa.interpolate_with(pose_isi,masuk_k)
	nt.origin.y += sin(masuk_k*PI)*0.14
	if t >= 1.1+jalan: kanan = nt.origin
	petugas.pose(fase,ayun,bungkuk,kanan,kiri)
	if not di_tangan: _taruh(rumah)
	else:
		if t < 1.1+jalan: nt.origin = petugas.tangan_kanan()
		if t < 1.3: nt = rumah.interpolate_with(Transform3D(nt.basis.orthonormalized(),nt.origin),smoothstep(0.9,1.3,t))
		_taruh(Transform3D(nt.basis.orthonormalized().scaled(Vector3.ONE*1.15),nt.origin))
	tutup.visible = buka_tutup > 0.0
	tutup.global_transform = Transform3D(motor.basis,tangki)
	engsel.rotation.x = -2.0*buka_tutup

func _animasi(dt: float) -> void:
	var p: Dictionary = pompa[dekat]
	var akar: Node3D = p["akar"]
	var ambil: Vector3 = akar.to_global(Vector3(aktif["sisi"]*0.72,0.21,p["z"]+0.5))
	jalan = clampf(ambil.distance_to(game.body.global_transform*Vector3(d*0.66,0,0.62))/1.4,0.7,1.8)
	var penuh := 2.4+jalan
	waktu += dt
	if tahap == "ambil":
		_adegan(minf(waktu,penuh),false)
		if waktu >= penuh: tahap = "isi"; waktu = 0.0
	elif tahap == "isi":
		var tambah := minf(1.4*dt*smoothstep(0.0,0.5,waktu),target-masuk)
		masuk += tambah; game.fuel = minf(1.0,game.fuel+tambah/TANGKI)
		_adegan(penuh,false)
		if target-masuk < 0.001: tahap = "simpan"; waktu = 0.0
	else:
		_adegan(maxf(0.0,penuh-waktu*1.15),true)
	var teks := "%s L   %s" % [("%.2f" % masuk).replace(".",","),_rp(int(masuk*JENIS[jenis][1]))]
	info.text = teks; bar.value = game.fuel
	for l: Label3D in p["layar"]: l.text = teks.replace("   ","\n")
	if tahap == "simpan" and waktu*1.15 >= penuh: _selesai()

func _kamera(dt: float) -> void:
	var motor: Transform3D = game.body.global_transform
	var goal: Vector3 = motor*Vector3(-d*2.3,1.75,1.45)
	cam.global_position = cam.global_position.lerp(goal,minf(1.0,dt*3.0))
	cam.look_at(motor*Vector3(d*0.25,0.82,0.2))

# ketuk pompa (atau kantor SPBU) untuk membuka menu
func _kena(p: Dictionary, titik: Vector2, tengah: Vector3, u: Vector3) -> bool:
	var kotak := Rect2()
	for i in 8:
		var q: Vector3 = p["akar"].to_global(tengah+u*0.5*Vector3(1 if i & 1 else -1,1 if i & 2 else -1,1 if i & 4 else -1))
		if game.cam.is_position_behind(q): return false
		var l: Vector2 = game.cam.unproject_position(q)
		kotak = Rect2(l,Vector2.ZERO) if i == 0 else kotak.expand(l)
	return kotak.grow(18.0).has_point(titik)

func _input(e: InputEvent) -> void:
	if not e is InputEventScreenTouch or tahap != "" or game.in_menu or game.photo or game.foot or not game.hud.visible: return
	if e.pressed:
		if game.hud.big or game.ui_blocks(e.position) or e.position.distance_to(game.hud.joy_center()) < 100*game.btn_scale: return
		for r: Rect2 in game.hud.buttons().values():
			if r.has_point(e.position): return
		sentuh[e.index] = [e.position,Time.get_ticks_msec()]
		return
	if not sentuh.has(e.index): return
	var awal: Array = sentuh[e.index]; sentuh.erase(e.index)
	if e.position.distance_to(awal[0]) > 24.0 or Time.get_ticks_msec()-awal[1] > 450: return  # geser = menoleh
	for p: Dictionary in pompa:
		if game.cam.global_position.distance_to(p["pos"]) > 16.0: continue
		if _kena(p,e.position,Vector3(0,1.4,p["z"]),Vector3(0.7,2.2,1.2)) or _kena(p,e.position,Vector3(0,1.6,8.0),Vector3(5.0,3.2,3.5)):
			if dekat >= 0: _buka.call_deferred()
			else: game.toast("Berhentikan motor di samping pompa")
			return

func _process(dt: float) -> void:
	if game.in_menu:
		ui.visible = false; ajakan.visible = false; return
	ui.visible = true
	if tahap != "":
		game.parts["rider"].visible = true; game.parts["tangan"].visible = false  # tetap duduk di motor
		var k := minf(1.0,dt*5.0)
		game.pos.x = lerpf(game.pos.x,tujuan.x,k); game.pos.z = lerpf(game.pos.z,tujuan.z,k)
		game.yaw = lerp_angle(game.yaw,arah_tuju,k)
		_kamera(dt)
		if tahap != "pilih": _animasi(dt)
		else:
			var p: Dictionary = pompa[dekat]
			petugas.visible = true; petugas.global_position = _siaga(p)
			petugas.rotation.y = _hadap(game.pos-petugas.global_position); petugas.pose(0.0,0.0,0.05,Vector3.INF,Vector3.INF)
		return
	var laju: float = game.vel.length()
	if game.mesin and not game.foot:
		game.fuel = maxf(0.0,game.fuel-(laju/JARAK_PENUH+0.00003)*dt)
		if game.fuel <= 0.0: game.matikan_mesin(); game.toast("Bensin habis")
	if game.fuel < 0.2 and not sudah_ingat: sudah_ingat = true; game.toast("Bensin menipis, cari SPBU")
	elif game.fuel > 0.3: sudah_ingat = false
	dekat = -1
	if not game.foot and laju < 1.0 and game.naik_arah == 0:
		for i in pompa.size():
			var q: Vector3 = pompa[i]["pos"]
			if Vector2(q.x-game.pos.x,q.z-game.pos.z).length() < 2.6: dekat = i; break
	var mogok: bool = game.fuel <= 0.0 and not game.foot and laju < 1.0
	buka.visible = mogok and dekat < 0
	buka.text = "Beli eceran 1 L"
	ajakan.visible = dekat >= 0
	if dekat >= 0: ajakan.global_position = pompa[dekat]["pos"]+Vector3.UP*2.85
	# petugas berjaga di pompa terdekat
	petugas.visible = false
	for i in pompa.size():
		if (dekat < 0 or dekat == i) and game.pos.distance_to(pompa[i]["pos"]) < 45.0:
			petugas.visible = true; petugas.global_position = _siaga(pompa[i])
			petugas.rotation.y = _hadap(game.pos-petugas.global_position); petugas.pose(0.0,0.0,0.05,Vector3.INF,Vector3.INF)
			break
	t_simpan += dt
	if t_simpan > 10.0: t_simpan = 0.0; _simpan()
