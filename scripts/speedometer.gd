# Speedometer bulat 1:1 dengan panel aslinya. Koordinat gambar = piksel foto referensi yang diluruskan.
extends Node3D
# Speedometer bulat. Susunan ikut Laws of UX: kecepatan paling besar (Von Restorff), RPM sebagai busur,
# indikator dikelompokkan (Proximity), hiasan dibuang (Miller/Hick), animasi < 0,4 dtk kecuali startup.
const R := 0.076
const SEG := [63,6,91,79,102,109,125,7,127,111]
var game
var vp: SubViewport
var c: Control
var t := 0.0        # detik sejak kontak ON
var rpm := 0.0       # posisi jarum (x1000)
var laju_jarum := 0.0
var padam := 0.0     # lama animasi mati
var kmh_halus := 0.0
var angka_kmh := 0
var diam := true
var arah_sein := 0   # -1/0/1, pakai ambang ganda supaya tidak kedip liar
var t_sein := 0.0
var odo := 0.0
var font: Font
var miring: FontVariation
var dasar: Transform2D

func _ready() -> void:
	font = FontVariation.new(); font.base_font = ThemeDB.fallback_font; font.variation_embolden = 0.9
	miring = font.duplicate(); miring.variation_transform = Transform2D(Vector2(1,0.2),Vector2(0,1),Vector2.ZERO)
	dasar = Transform2D(0.0, Vector2(0.524,0.524), 0.0, Vector2(256,256)-Vector2(480,465)*0.524)
	transform = Transform3D(Basis(Vector3(-1,0,0),Vector3(0,0.8,0.6),Vector3(0,0.6,-0.8)),Vector3(0,1.147,0.022))
	vp = SubViewport.new(); vp.size = Vector2i(512,512); vp.disable_3d = true; add_child(vp)
	c = Control.new(); c.size = Vector2(512,512); vp.add_child(c); c.draw.connect(_gambar)
	_case(CylinderMesh.new(), R+0.007, Color("0b0b0d"), -0.026)
	_cincin(R-0.001, R+0.009, Color("141416"), 0.004)
	_cincin(R-0.002, R+0.001, Color("aeb4bd"), 0.006)
	_quad("shader_type spatial; render_mode unshaded; uniform sampler2D t : source_color, filter_linear; void fragment(){ if (distance(UV,vec2(0.5))>0.5) discard; ALBEDO = texture(t,UV).rgb; }", 0.002).set_shader_parameter("t", vp.get_texture())
	# kaca: pantulan lengkung yang ikut sudut pandang
	_quad("shader_type spatial; render_mode unshaded, blend_add, depth_draw_never; void fragment(){ vec2 p = UV-0.5; float r = length(p)*2.0; if (r>1.0) discard; vec2 q = p + VIEW.xy*0.18; float kilap = smoothstep(0.035,0.0,abs(length(q-vec2(0.12,0.2))-0.46))*smoothstep(0.05,-0.3,q.y); ALBEDO = vec3(0.75,0.85,1.0); ALPHA = kilap*0.22 + pow(r,8.0)*0.10; }", 0.008)

func _case(m: CylinderMesh, r: float, warna: Color, z: float) -> void:
	m.top_radius = r; m.bottom_radius = r*0.93; m.height = 0.052; m.radial_segments = 48
	var i := _mesh(m, warna, z); i.rotation.x = PI/2

func _cincin(dalam: float, luar: float, warna: Color, z: float) -> void:
	var m := TorusMesh.new(); m.inner_radius = dalam; m.outer_radius = luar; m.rings = 64
	var i := _mesh(m, warna, z); i.rotation.x = PI/2

func _mesh(m: Mesh, warna: Color, z: float) -> MeshInstance3D:
	var s := StandardMaterial3D.new(); s.albedo_color = warna; s.metallic = 0.7; s.roughness = 0.25
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = s; i.position.z = z; add_child(i)
	return i

func _quad(kode: String, z: float) -> ShaderMaterial:
	var sh := Shader.new(); sh.code = kode
	var m := ShaderMaterial.new(); m.shader = sh
	var q := QuadMesh.new(); q.size = Vector2(R*2,R*2)
	var i := MeshInstance3D.new(); i.mesh = q; i.material_override = m; i.position.z = z; add_child(i)
	return m

func _kmh() -> float:
	return 0.0 if game.foot else game.vel.length()*3.6

func _gigi() -> int:
	return 0 if diam else int(game.gear)

# pegas teredam kritis: halus, tidak memantul, stabil di fps berapa pun
func _gerakkan_jarum(target: float, dt: float) -> void:
	const W := 14.0
	var e := exp(-W*dt)
	var beda := rpm-target
	var s := (laju_jarum+W*beda)*dt
	laju_jarum = (laju_jarum-W*s)*e
	rpm = clampf(target+(beda+s)*e, 0.0, 12.0)

func _sein(dt: float) -> void:
	var st: float = game.steer if _kmh() > 1.0 else 0.0
	var baru := arah_sein
	if absf(st) > 0.5: baru = int(signf(st))
	elif absf(st) < 0.3: baru = 0
	if baru != arah_sein:
		arah_sein = baru; t_sein = 0.0  # langsung menyala begitu mulai belok
	else: t_sein += dt

var sela_t := 0.0

func _process(dt: float) -> void:
	if game.mesin and not game.foot:
		if padam > 0.0: t = 0.0; padam = 0.0
		if not game.in_menu: t += dt
	elif t > 0.0:
		padam += dt
		if padam >= 0.6:
			t = 0.0; padam = 0.0; rpm = 0.0; laju_jarum = 0.0; kmh_halus = 0.0; angka_kmh = 0; arah_sein = 0; diam = true
	if t < 2.5:  # sapuan startup: naik pelan, tahan sebentar, turun
		rpm = 12.0*(_halus(0.6,1.5,t) - _halus(1.6,2.5,t))
		laju_jarum = 0.0
	else: _gerakkan_jarum(clampf(game.rpm/1000.0, 0.0, 12.0), dt)
	kmh_halus = lerpf(kmh_halus, _kmh(), 1.0-exp(-10.0*dt))
	if kmh_halus < 0.5: angka_kmh = 0
	elif absf(kmh_halus-angka_kmh) > 0.6: angka_kmh = roundi(kmh_halus)
	diam = _kmh() < (1.3 if diam else 0.7)
	_sein(dt)
	odo += _kmh()*dt/3600.0
	# orang pertama: 15 Hz (preset rendah) atau 30 Hz; dari luar layarnya kecil, cukup 8 Hz
	sela_t += dt
	var sela := 0.125 if game.cam_mode != 1 or game.foot else 0.066 if game.level <= 1 else 0.033
	if sela_t >= sela-0.004:
		sela_t = 0.0
		c.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _halus(a: float, b: float, x: float) -> float:
	var k := clampf((x-a)/(b-a), 0.0, 1.0)
	return k*k*k*(k*(k*6.0-15.0)+10.0)

func _pakai(x := Transform2D.IDENTITY) -> void:
	c.draw_set_transform_matrix(dasar*x)

# teks dengan tengah, tinggi huruf, dan lebar persis seperti di foto
func _teks(s: String, p: Vector2, tinggi: float, lebar: float, w: Color, f: Font = font, putar := 0.0) -> void:
	var u := int(tinggi/0.72)
	var asli := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,u).x
	_pakai(Transform2D(putar,p)*Transform2D(0.0,Vector2(lebar/asli,1),0.0,Vector2.ZERO))
	c.draw_string(f, Vector2(-asli*0.5,tinggi*0.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, u, w)
	_pakai()

func _poli(titik: Array, w: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array(titik), w)

func _garis(titik: Array, w: Color, tebal: float) -> void:
	c.draw_polyline(PackedVector2Array(titik), w, tebal, true)

# satu digit LCD tujuh segmen, ujung runcing, miring; o = pojok kiri bawah
func _digit(n: int, o: Vector2, w: float, h: float, tb: float, a: float, k := 1.0) -> void:
	var y := h*0.5; var j := tb*0.5
	var seg := [[0,0,1,0],[1,0,1,1],[1,1,1,2],[0,2,1,2],[0,1,0,2],[0,0,0,1],[0,1,1,1]]
	for i in 7:
		var q: Array = seg[i]
		var p0 := Vector2(q[0]*(w-tb)+j, q[1]*(y-j)+j); var p1 := Vector2(q[2]*(w-tb)+j, q[3]*(y-j)+j)
		var d := (p1-p0).normalized(); var s := d.orthogonal()*j
		p0 += d*1.5; p1 -= d*1.5
		var pts := []
		for v in [p0, p0+d*j+s, p1-d*j+s, p1, p1-d*j-s, p0+d*j-s]:
			pts.append(o+Vector2(v.x+(h-v.y)*0.18, v.y-h))
		var hidup := 1.0 if n >= 0 and (SEG[n] >> i) & 1 == 1 else 0.0
		_poli(pts, Color(0.85,0.7,0.55,0.2*a).lerp(Color(0.93,0.96,1,a), lerpf(1.0,hidup,k)))

func _titik(v: float, r: float) -> Vector2:
	return Vector2(480,465)+Vector2.from_angle(deg_to_rad(162.0+v*18.0))*r

func _lampu(bentuk: Array, w: Color, k: float) -> void:  # garis-garis ikon dengan pendar lembut
	var warna := Color(0.5,0.55,0.65,0.13).lerp(w,k)
	for g in bentuk:
		if k > 0.01: _garis(g, Color(w,0.22*k), 22.0)
		_garis(g, warna, 8.0)

func _gambar() -> void:
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	c.draw_rect(Rect2(0,0,512,512), Color("030306"))
	if t <= 0.0: return
	_pakai()
	var nyala := _halus(0.0,0.6,t)
	var putih := Color(0.9,0.93,1,nyala)
	var ungu := Color(0.72,0.77,1,nyala)
	# skala: busur, segi enam, baji, dan angka muncul berurutan dari 0 ke 12
	var sapu := 12.6*_halus(0.05,1.15,t)
	for i in 13:
		var muncul := clampf((sapu-i)/0.6, 0.0, 1.0)
		if muncul <= 0.0 and i > 0: break
		var sdt := deg_to_rad(162.0+i*18.0)
		var x := Transform2D(sdt, _titik(i,452))
		if i < 12: c.draw_arc(Vector2(480,465), 458, sdt+0.065, sdt+deg_to_rad(18.0*clampf(sapu-i,0.0,1.0))-0.065, 24, ungu, 9.0, true)
		if i % 2 == 0:
			var hx := []
			for k in 6: hx.append(x*(Vector2.from_angle(k*TAU/6.0+PI/2)*25.0))
			_poli(hx, Color(ungu,ungu.a*muncul))
			_poli([_titik(i-0.13,358),_titik(i+0.13,358),_titik(i,335)], Color(putih,0.8*muncul*nyala))
			_teks(str(i), _titik(i,397.0-24.0*pow(1.0-muncul,3.0)), 44, 28 if i < 10 else 62, Color(putih,muncul*nyala), font, sdt+PI/2)
		else: _poli([_titik(i-0.1,460),_titik(i+0.1,460),_titik(i,414)], Color(ungu,muncul*nyala))
	# lampu indikator: semua menyala saat cek startup lalu meredup halus
	var cek := _halus(0.35,0.95,t)*(1.0-_halus(2.1,2.75,t))
	var hijau := Color("45f58a")
	var kedip := 1.0 if fmod(t_sein,0.8) < 0.4 else 0.0
	for sisi in [-1,1]:
		var pt := []
		for v in [[267,0],[229,-38],[229,-22],[189,-22],[189,22],[229,22],[229,38],[267,0]]: pt.append(Vector2(481+v[0]*sisi,452+v[1]))
		_lampu([pt], hijau, maxf(cek, kedip if arah_sein == -sisi else 0.0))
	var senja := []
	for x in [312,345]:
		var o := []
		for k in 25: o.append(Vector2(x+cos(k*TAU/24)*11,296+sin(k*TAU/24)*20))
		senja.append(o)
	for v in [[-1,-20],[-1,0],[-1,20],[1,-20],[1,0],[1,20]]:
		senja.append([Vector2(328+v[0]*34,296+v[1]*0.7),Vector2(328+v[0]*54,296+v[1]*1.35)])
	_lampu(senja, hijau, maxf(cek, 1.0 if game.headlight.visible else 0.0))
	var jauh := [[Vector2(640,268),Vector2(660,268),Vector2(676,274),Vector2(686,286),Vector2(686,308),Vector2(676,320),Vector2(660,325),Vector2(640,325),Vector2(640,268)]]
	for j in 4: jauh.append([Vector2(600,272+j*16),Vector2(629,272+j*16)])
	_lampu(jauh, Color("4f8dff"), cek)
	var n := maxf(cek, _halus(2.35,2.85,t) if diam else 0.0)
	var wn := Color(0.5,0.55,0.65,0.13).lerp(hijau,n)
	if n > 0.01: _teks("N", Vector2(480,238), 78, 76, Color(hijau,0.2*n))
	_teks("N", Vector2(480,238), 68, 60, wn)
	_teks("X1000RPM", Vector2(486,550), 27, 236, putih, miring)
	# LCD biru
	var l := _halus(0.4,1.2,t)
	_poli([Vector2(150,765),Vector2(275,594),Vector2(688,594),Vector2(815,765),Vector2(735,845),Vector2(645,893),Vector2(545,915),Vector2(425,915),Vector2(320,893),Vector2(225,843)], Color("030306").lerp(Color("1d2ed6"),l))
	var tinta := Color(0.93,0.96,1,l)
	for g in [[[240,652],[556,652]],[[518,594],[718,846]],[[198,810],[468,810],[495,723],[622,723]],[[468,810],[548,912]]]:
		var pts := []
		for q in g: pts.append(Vector2(q[0],q[1]))
		_garis(pts, Color(tinta,0.85*l), 5.0)
	_teks("DSP SYS", Vector2(398,624), 31, 214, tinta)
	_teks("mph", Vector2(520,680), 22, 88, Color(tinta,0.3*l), miring)
	_teks("km/h", Vector2(524,701), 23, 104, tinta, miring)
	_teks("GEAR", Vector2(560,749), 24, 122, tinta, miring)
	var k := _halus(1.95,2.55,t)  # cek segmen melebur ke angka asli
	var v := mini(angka_kmh,199)
	var rata := Color(0.85,0.7,0.55,0.2*l)
	var satu := rata.lerp(tinta, 1.0 if v >= 100 else 1.0-k)  # ratusan hanya angka 1
	for y in [666,734]: _poli([Vector2(250+(734-y)*0.18,y+4),Vector2(266+(734-y)*0.18,y+14),Vector2(255+(734-y)*0.18,y+56),Vector2(239+(734-y)*0.18,y+62)], satu)
	_digit((v/10)%10 if v >= 10 else -1, Vector2(262,795), 76, 131, 20, l, k)
	_digit(v%10, Vector2(356,795), 76, 131, 20, l, k)
	_digit(_gigi(), Vector2(540,874), 56, 98, 16, l, k)
	var km := int(odo*10)
	for i in 6:
		_digit((km/int(pow(10,5-i)))%10, Vector2(272+i*30+(8 if i == 5 else 0),860), 23, 40, 6, l)
	c.draw_circle(Vector2(427,857), 4, tinta)
	_teks("km", Vector2(450,875), 19, 62, tinta, miring)
	# bensin: sepuluh balok, terisi satu per satu dari bawah
	_teks("F", Vector2(580,632), 20, 18, tinta, miring)
	_teks("E", Vector2(708,792), 20, 18, tinta, miring)
	for i in 10:
		var o := Vector2(622+i*12.6, 618+i*15.6)
		var isi := _halus(0.8+(9-i)*0.09, 1.25+(9-i)*0.09, t)
		_poli([o,o+Vector2(42,0),o+Vector2(52,12),o+Vector2(10,12)], Color(0.85,0.7,0.55,0.2*l).lerp(tinta,isi) if (9-i) < ceili(game.fuel*10.0) else Color(0.85,0.7,0.55,0.2*l).lerp(tinta,isi*(1.0-k)))
		c.draw_line(o+Vector2(-18,2), o+Vector2(-8,14), Color(tinta,0.7*l), 4.0, true)
	if game.fuel < 0.2 and t > 2.6 and fmod(t,0.8) < 0.4:  # cadangan: huruf E berkedip
		_teks("E", Vector2(708,792), 30, 27, Color("ffb020"), miring)
	c.draw_rect(Rect2(640,704,17,25), tinta)
	c.draw_rect(Rect2(643,708,11,7), Color(0.11,0.18,0.84,l))
	_garis([Vector2(657,710),Vector2(664,716),Vector2(664,728)], tinta, 3.0)
	c.draw_rect(Rect2(631,828,38,24), tinta, false, 4.0)
	for x in [636,657]: c.draw_rect(Rect2(x,822,8,6), tinta)
	_teks("- +", Vector2(650,840), 12, 26, tinta)
	# jarum dan poros
	var d := _titik(rpm,1)-Vector2(480,465)
	var s := d.orthogonal()
	_garis([Vector2(480,465)+d*66, Vector2(480,465)+d*350], Color(0.65,0.72,1,0.22*nyala), 32.0)
	_poli([Vector2(480,465)+d*62+s*15, Vector2(480,465)+d*352+s*7, Vector2(480,465)+d*352-s*7, Vector2(480,465)+d*62-s*15], putih)
	c.draw_circle(Vector2(480,465)+d*63, 15, putih)
	c.draw_circle(Vector2(480,465), 46, Color("08080b"))
	c.draw_arc(Vector2(480,465), 46, 0, TAU, 48, Color(1,1,1,0.12*nyala), 3.0, true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if padam > 0.0: c.draw_rect(Rect2(0,0,512,512), Color(0.012,0.012,0.02,_halus(0.0,0.6,padam)))
