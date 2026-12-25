extends Control
# Jendela bidik kamera: bingkai, zoom, lalu cetak dan simpan hasil jepretan.

const MODES := [
	{"nama":"Polaroid","rasio":1.0,"maks":2.0,"warna":Color(1.0,0.94,0.84),"vinyet":0.55},
	{"nama":"Digicam","rasio":4.0/3.0,"maks":5.0,"warna":Color(0.97,0.99,1.05),"vinyet":0.2}]
const TINGGI := 0.76  # bagian tinggi layar yang masuk foto
const EFEK := "shader_type canvas_item; uniform vec3 warna = vec3(1.0); uniform float vinyet = 0.3; void fragment(){ vec3 c = texture(TEXTURE,UV).rgb*warna; c *= 1.0-vinyet*smoothstep(0.3,0.75,distance(UV,vec2(0.5))); COLOR = vec4(c,1.0); }"

signal jepret
signal selesai

var mode := 0
var zoom := 1.0
var t_w: Button; var t_t: Button; var t_jepret: Button; var t_mode: Button; var t_tutup: Button
var cetakan: TextureButton; var besar := false; var anim: Tween
var bunyi := AudioStreamPlayer.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t_w = tombol("W  −"); t_t = tombol("T  +"); t_mode = tombol(""); t_tutup = tombol("✕")
	t_jepret = tombol("",Color("d8382e"))
	t_jepret.pressed.connect(func(): jepret.emit())
	t_mode.pressed.connect(ganti)
	t_tutup.pressed.connect(func(): selesai.emit())
	cetakan = TextureButton.new(); cetakan.visible = false; add_child(cetakan)
	cetakan.ignore_texture_size = true
	cetakan.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	cetakan.pressed.connect(func(): besar = not besar; geser(0.25))
	bunyi.stream = klik(); add_child(bunyi)
	resized.connect(atur)
	atur()

func tombol(teks: String, warna := Color("2b2b2e")) -> Button:
	var b := Button.new(); b.text = teks; b.focus_mode = Control.FOCUS_NONE; add_child(b)
	for n in ["normal","hover","pressed"]:
		var k := StyleBoxFlat.new()
		k.bg_color = warna.darkened(0.35) if n == "pressed" else warna
		k.set_corner_radius_all(200); k.set_border_width_all(4); k.border_color = Color("c9c9c4")
		b.add_theme_stylebox_override(n,k)
	b.add_theme_color_override("font_color",Color.WHITE)
	return b

func taruh(b: Control, tengah: Vector2, s: Vector2) -> void:
	b.size = s; b.position = tengah-s*0.5

func atur() -> void:
	var h := size.y
	var sisi := maxf(bingkai(size).position.x,h*0.22)
	var x := size.x-sisi*0.5
	taruh(t_t,Vector2(x,h*0.14),Vector2(h*0.17,h*0.12))
	taruh(t_w,Vector2(x,h*0.29),Vector2(h*0.17,h*0.12))
	taruh(t_jepret,Vector2(x,h*0.55),Vector2(h*0.21,h*0.21))
	taruh(t_mode,Vector2(x,h*0.84),Vector2(minf(sisi*0.9,h*0.3),h*0.11))
	taruh(t_tutup,Vector2(sisi*0.5,h*0.1),Vector2(h*0.11,h*0.11))
	t_mode.text = "Ke digicam" if mode == 0 else "Ke polaroid"
	if cetakan.visible: geser(0.0)
	queue_redraw()

# tahan W/T: zoom mulus seperti tuas digicam
func _process(d: float) -> void:
	if not is_visible_in_tree(): return
	var arah := int(t_t.button_pressed)-int(t_w.button_pressed)
	if arah != 0: atur_zoom(zoom*exp(arah*d*1.3))

func kena(at: Vector2) -> bool:
	for c in get_children():
		if c is BaseButton and c.visible and c.get_global_rect().has_point(at): return true
	return false

# hasil jepretan keluar, "tercuci", lalu mengecil jadi galeri mini (ketuk untuk memperbesar)
func tampil(img: Image) -> void:
	cetakan.texture_normal = ImageTexture.create_from_image(img)
	cetakan.visible = true; besar = true; geser(0.0)
	var y := cetakan.position.y
	cetakan.position.y = -cetakan.size.y; cetakan.modulate = Color(3,3,3)
	anim = create_tween()
	anim.tween_property(cetakan,"position:y",y,0.5)
	anim.tween_property(cetakan,"modulate",Color.WHITE,1.4 if mode == 0 else 0.15)
	anim.tween_interval(0.7)
	anim.tween_callback(func(): besar = false; geser(0.35))

func geser(lama: float) -> void:
	if anim: anim.kill()
	cetakan.modulate = Color.WHITE
	var h := size.y
	var s := Vector2(h*0.85,h*0.82) if besar else Vector2(h*0.22,h*0.22)
	var at := (size-s)*0.5 if besar else Vector2(maxf(bingkai(size).position.x,h*0.22)*0.5-s.x*0.5,h*0.72)
	if lama <= 0.0:
		cetakan.size = s; cetakan.position = at
		return
	anim = create_tween().set_parallel()
	anim.tween_property(cetakan,"size",s,lama)
	anim.tween_property(cetakan,"position",at,lama)

# bunyi rana dibuat dari kode: dua "klik" derau pendek
func klik() -> AudioStreamWAV:
	var data := PackedByteArray(); data.resize(8820)
	for i in 4410:
		var t := i/22050.0
		var env := exp(-t*90.0)+(exp(-(t-0.09)*70.0) if t > 0.09 else 0.0)
		data.encode_s16(i*2,int(randf_range(-1.0,1.0)*env*12000.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050; w.data = data
	return w

func ganti() -> void:
	mode = 1-mode
	atur_zoom(zoom)
	atur()

func atur_zoom(z: float) -> void:
	zoom = clampf(z,1.0,MODES[mode]["maks"])
	queue_redraw()

func fov() -> float:
	return rad_to_deg(2.0*atan(tan(deg_to_rad(30.0))/zoom))

func bingkai(ukuran: Vector2) -> Rect2:
	var h := ukuran.y*TINGGI
	var s := Vector2(h*float(MODES[mode]["rasio"]),h)
	return Rect2((ukuran-s)*0.5-Vector2(0,ukuran.y*0.05),s)

func _draw() -> void:
	var r := bingkai(size)
	var polaroid := mode == 0
	var badan := Color("e8e0cc") if polaroid else Color("8f949b")
	draw_rect(Rect2(0,0,size.x,r.position.y),badan)
	draw_rect(Rect2(0,r.end.y,size.x,size.y-r.end.y),badan)
	draw_rect(Rect2(0,r.position.y,r.position.x,r.size.y),badan)
	draw_rect(Rect2(r.end.x,r.position.y,size.x-r.end.x,r.size.y),badan)
	draw_rect(r.grow(5),Color("1c1c1e"),false,10.0)
	var font := get_theme_default_font()
	var c := r.get_center()
	var putih := Color(1,1,1,0.85)
	if polaroid:
		var warna := ["d8382e","ee8a2c","f2c531","4a9e57","2f6fb5"]
		for i in warna.size():
			draw_rect(Rect2(c.x-30+i*12,r.end.y+10,12,size.y-r.end.y-10),Color(warna[i]))
		draw_arc(c,28,0,TAU,48,putih,2.0,true)
		draw_line(c-Vector2(28,0),c+Vector2(28,0),putih,1.0)
	else:
		# layar LCD: titik fokus, baterai, tanggal, dan batang zoom W-T
		for sx in [-1,1]:
			for sy in [-1,1]:
				var p := c+Vector2(sx*48,sy*36)
				draw_line(p,p-Vector2(sx*16,0),putih,2.0)
				draw_line(p,p-Vector2(0,sy*16),putih,2.0)
		var bat := r.position+Vector2(r.size.x-58,14)
		draw_rect(Rect2(bat,Vector2(40,18)),putih,false,2.0)
		draw_rect(Rect2(bat+Vector2(4,4),Vector2(24,10)),putih)
		draw_rect(Rect2(bat+Vector2(40,5),Vector2(4,8)),putih)
		var t := Time.get_date_dict_from_system()
		draw_string(font,r.end-Vector2(150,16),"%02d/%02d/%d" % [t.day,t.month,t.year],HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("ff9a2e"))
	var z := Rect2(r.position.x+r.size.x*0.25,r.position.y+16,r.size.x*0.5,8)
	var isi := (zoom-1.0)/(float(MODES[mode]["maks"])-1.0)
	draw_rect(z,Color(0,0,0,0.5))
	draw_rect(Rect2(z.position,Vector2(z.size.x*isi,z.size.y)),putih)
	draw_string(font,z.position+Vector2(-24,11),"W",HORIZONTAL_ALIGNMENT_LEFT,-1,18,putih)
	draw_string(font,Vector2(z.end.x+8,z.position.y+11),"T  %.1fx" % zoom,HORIZONTAL_ALIGNMENT_LEFT,-1,18,putih)

func tulis(induk: Node, teks: String, at: Vector2, ukuran: int, warna: Color) -> void:
	var l := Label.new(); l.text = teks; l.position = at
	l.add_theme_font_size_override("font_size",ukuran); l.add_theme_color_override("font_color",warna)
	induk.add_child(l)

# layar -> potong -> beri bingkai polaroid atau cap tanggal digicam
func cetak(layar: Image) -> Image:
	layar.convert(Image.FORMAT_RGB8)
	var potong := layar.get_region(Rect2i(bingkai(Vector2(layar.get_size()))))
	var polaroid := mode == 0
	var isi := Vector2i(900,900) if polaroid else Vector2i(1440,1080)
	var kertas := Vector2i(1000,1180) if polaroid else isi
	var v := SubViewport.new(); v.size = kertas; v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE; add_child(v)
	var latar := ColorRect.new(); latar.color = Color("f4efe2"); latar.size = Vector2(kertas); v.add_child(latar)
	var foto := TextureRect.new(); foto.texture = ImageTexture.create_from_image(potong)
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; foto.size = Vector2(isi)
	foto.position = Vector2(50,50) if polaroid else Vector2.ZERO
	var sh := Shader.new(); sh.code = EFEK
	var m := ShaderMaterial.new(); m.shader = sh
	var w: Color = MODES[mode]["warna"]
	m.set_shader_parameter("warna",Vector3(w.r,w.g,w.b)); m.set_shader_parameter("vinyet",MODES[mode]["vinyet"])
	foto.material = m; v.add_child(foto)
	var t := Time.get_date_dict_from_system()
	if polaroid:
		tulis(v,"Jalan Pulang",Vector2(60,990),64,Color("3a2f2a"))
		tulis(v,"%02d/%02d/%d" % [t.day,t.month,t.year],Vector2(62,1085),36,Color("8a7a6c"))
	else:
		tulis(v,"'%02d %02d %02d" % [t.year%100,t.month,t.day],Vector2(1120,990),48,Color("ff9a2e"))
	await RenderingServer.frame_post_draw
	var hasil := v.get_texture().get_image()
	v.queue_free()
	return hasil

# Android: Pictures/JalanPulang supaya muncul di galeri; kalau ditolak, simpan di data aplikasi
func simpan(img: Image) -> String:
	var nama := "JalanPulang_%d.png" % int(Time.get_unix_time_from_system()*1000.0)
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("JalanPulang")
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join(nama)
	if img.save_png(path) == OK:
		if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
			var app = Engine.get_singleton("AndroidRuntime").getApplicationContext()
			var scanner = JavaClassWrapper.wrap("android.media.MediaScannerConnection")
			scanner.scanFile(app,PackedStringArray([path]),PackedStringArray(["image/png"]),null)
		return "Foto masuk galeri (Pictures/JalanPulang)"
	if OS.get_name() == "Android": OS.request_permission("android.permission.WRITE_EXTERNAL_STORAGE")
	if img.save_png("user://"+nama) == OK: return "Galeri ditolak, foto disimpan di data game"
	return "Foto gagal disimpan"
