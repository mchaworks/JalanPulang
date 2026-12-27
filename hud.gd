extends Control
const Ui := preload("res://scripts/ui/ui.gd")
var game; var stick := Vector2.ZERO; var look_id := -1
var stick_id := -1; var touches := {}
var press := {}  # animasi tekan tiap tombol, 0..1
var redraw_t := 0.0; var idle := 0.0; var calm := 1.0; var shown_speed := 0.0
var speedo: Control; var shown_num := 0; var shown_rpm := 0.0  # digambar tiap frame agar halus
const ICONS := ["pause","cam","wx","room"]
const Sumbar := preload("res://scripts/world/sumbar.gd")
const MAP_R := 48.0
const MAP_MID := Vector2(0,600)  # tengah seluruh peta, termasuk Ranah Minang
const BESAR := ["Danau Ranau","Kota Lama","Pantai Senja","Ngarai Sianok","Danau Kembar","Bukit Bintang","Nagari Gadang"]
var map_k := 0.3; var follow := true
var road_cells := {}; var waters: Array = []; var canyon := PackedVector2Array(); var river := PackedVector2Array()
const Nav := preload("res://scripts/nav.gd")
const PEDALS := ["gas","rem","blk","angkat"]
var dest := -1; var map_roads: Array = []
var big := false; var here_name := ""; var place_t := 0.0
# buttons() dipanggil puluhan kali tiap detik (gambar + sentuh). Rect-nya hanya berubah
# kalau ukuran layar, skala tombol, atau tangan kiri berubah: simpan, jangan rakit ulang.
var btn_cache := {}; var btn_key := Vector3.ZERO
var held_cache := {}  # tombol yang sedang ditekan, disegarkan tiap frame

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	speedo = Control.new(); speedo.mouse_filter = MOUSE_FILTER_IGNORE; add_child(speedo)
	speedo.set_anchors_and_offsets_preset(PRESET_FULL_RECT); speedo.draw.connect(draw_speedo)

func buttons() -> Dictionary:
	var key := Vector3(size.x,size.y,game.btn_scale)
	if btn_key == key and btn_cache.size() > 0 and btn_hand == game.left_handed and btn_foot == game.foot:
		return btn_cache
	btn_key = key; btn_hand = game.left_handed; btn_foot = game.foot
	var s := size; var b := {}
	for i in ICONS.size(): b[ICONS[i]] = Rect2(12+i*52,10,44,44)
	b["map"] = Rect2(s.x-58-MAP_R,56-MAP_R,MAP_R*2,MAP_R*2)
	var k_s: float = game.btn_scale
	var put := func(x: float, y: float, w: float, h: float) -> Rect2:  # x, y diukur dari pojok kanan bawah
		var r := Rect2(s.x-x*k_s,s.y-y*k_s,w*k_s,h*k_s)
		if game.left_handed: r.position.x = s.x-r.position.x-r.size.x
		return r
	if game.foot:
		b["spawn"] = put.call(214,68,98,54); b["act"] = put.call(108,68,98,54)
	else:
		for i in PEDALS.size(): b[PEDALS[i]] = put.call(82+i*80,86,72,72)
		b["act"] = put.call(100,142,90,42); b["mesin"] = put.call(200,142,90,42); b["spion"] = put.call(300,142,90,42)
	btn_cache = b
	return b
var btn_hand := false; var btn_foot := false

# tombol yang ditekan dikumpulkan sekali tiap frame; sebelumnya tiap tombol menyisir
# seluruh daftar sentuhan sendiri-sendiri
func refresh_held() -> void:
	held_cache.clear()
	for k in touches.values(): held_cache[k] = true
func held(k: String) -> bool: return touches.values().has(k)
func joy_center() -> Vector2:
	var k: float = game.btn_scale
	return Vector2(size.x-90*k if game.left_handed else 90*k,size.y-90*k)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		idle = 0.0
		if e.pressed:
			if big: map_down(e.index,e.position); return
			if game.ui_blocks(e.position): return  # sentuhan di panel tidak tembus ke game
			var b := buttons()
			for k in b:
				if b[k].has_point(e.position):
					touches[e.index] = k; tap(k); return
			if e.position.distance_to(joy_center()) < 100*game.btn_scale: stick_id = e.index; move_stick(e.position)
			elif look_id < 0: look_id = e.index
		else:
			if big or map_fingers.has(e.index): map_up(e.index,e.position)
			touches.erase(e.index)
			if e.index == stick_id: stick_id = -1; stick = Vector2.ZERO
			if e.index == look_id: look_id = -1
	elif e is InputEventScreenDrag:
		if big: map_drag(e.index,e.position)
		elif e.index == stick_id: move_stick(e.position)
		elif touches.get(e.index,"") in PEDALS:  # jempol boleh digeser antar pedal tanpa diangkat
			var b := buttons()
			for k in PEDALS:
				if b.has(k) and b[k].has_point(e.position): touches[e.index] = k
		elif e.index == look_id:
			if game.foot and game.cam_mode != 2: game.pyaw -= e.relative.x*0.006
			else: game.look.x -= e.relative.x*0.006
			game.look.y = clampf(game.look.y-e.relative.y*0.005,-1,1)

func move_stick(p: Vector2) -> void: stick = ((p-joy_center())*game.steer_sens/(50*game.btn_scale)).limit_length(1)

func tap(k: String) -> void:
	match k:
		"cam":
			game.cam_mode = (game.cam_mode+1)%3; game.look = Vector2.ZERO
			game.toast("Kamera: "+["belakang","orang pertama","samping"][game.cam_mode])
		"wx":
			game.weather = (game.weather+1)%4; game.set_weather()
			game.send_event({"k":"wx","v":game.weather})
			game.toast("Cuaca: "+["cerah","mendung","hujan","kabut"][game.weather])
		"pause": game.toggle_pause()
		"room": game.toggle_room()
		"act": game.act()
		"mesin": game.toggle_mesin()
		"spion": game.toggle_spion(); game.save_settings()
		"gas":
			if not game.mesin: game.toast("Tekan Starter dulu")
		"spawn": game.spawn()
		"map":
			open_map()

func on_road(a: float, r: float) -> Vector2: return Vector2(cos(a),sin(a))*r

var nav; var route := PackedVector2Array(); var route_t := 0.0
var zoom := 1.0; var pan := Vector2.ZERO  # pan = titik dunia di tengah layar
var map_fingers := {}  # indeks -> [posisi awal, posisi kini]
var map_moved := false

func graph_ready():
	if nav == null:
		nav = Nav.new(); nav.build(game.road_net())
	return nav

func update_route(from: Vector2) -> void:
	route = PackedVector2Array()
	if dest < 0: return
	route = graph_ready().route(from,places()[dest][1])

func here_2d() -> Vector2:
	var p: Vector3 = game.ppos if game.foot else game.pos
	return Vector2(p.x,p.z)

func heading() -> float: return game.pyaw if game.foot else game.yaw

# ringkasan navigasi: sisa jarak lewat jalan dan arahan berikutnya
func guide() -> String:
	if dest < 0: return ""
	var name_: String = places()[dest][0]
	if route.size() < 2: return name_
	var left: float = Nav.length(route)
	var far := "%.1f km" % (left/1000.0) if left >= 1000.0 else "%d m" % int(left)
	if here_2d().distance_to(places()[dest][1]) < 30.0: return "%s · sudah sampai" % name_
	var ahead: Vector2 = Nav.along(route,25.0)-route[0]
	var way := "lurus"
	if game.vel.length() > 1.0 or game.foot:
		var h := heading()
		if ahead.length() > 8.0 and Vector2(sin(h),cos(h)).dot(ahead.normalized()) < -0.4: way = "putar balik"
	if way == "lurus":
		var turn: Array = nav.next_turn(route)
		if not turn.is_empty(): way = ("%.1f km" % (turn[0]/1000.0) if turn[0] >= 1000.0 else "%d m" % (int(turn[0]/10.0)*10))+" lagi "+turn[1]
	return "%s · %s · %s" % [name_,far,way]

var place_list: Array = []  # dibuat sekali; dipanggil beberapa kali tiap frame

func places() -> Array:
	if not place_list.is_empty(): return place_list
	var list := [["Danau Ranau",Vector2(game.camp.x,game.camp.z)],["SPBU Simpang",on_road(game.SPBU_A,game.rr(game.SPBU_A))],
		["Desa Sukamaju",on_road(0.15,game.r2(0.15))],["Kota Lama",on_road(0.95,game.r2(0.95))],["Pantai Senja",on_road(game.SEA_A,game.r2(game.SEA_A))]]
	for zone in game.ZONES: list.append([zone[0],zone[1]])
	list.append(["Ngarai Sianok",Vector2(40,1520)]); list.append(["Danau Kembar",Vector2(0,1990)]); list.append(["Masjid",Vector2(105,1888)]); list.append(["Kebun Teh",Vector2(-120,1880)])
	list.append(["Nagari Gadang",Vector2(-64,1505)]); list.append(["Air Terjun",Vector2(22,Sumbar.river_z(22)-21)])
	list.append(["Lobang Jepang",Vector2(-222,Sumbar.river_z(-222)-36)]); list.append(["Camping Ngarai",Vector2(-183,Sumbar.river_z(-183)+27)])
	list.append(["Resto Apung",Vector2(190,1960)]); list.append(["Dermaga Ateh",Vector2(-190,1906)])
	place_list = list
	return list

func big_k() -> float: return size.y/3450.0*zoom

func clamp_pan(p: Vector2) -> Vector2: return p.clamp(Vector2(-1150,-1050),Vector2(1150,2250))

func to_screen(p: Vector2) -> Vector2: return size*0.5+(p-pan)*big_k()

func map_buttons() -> Dictionary:
	var s := size
	return {"close":Rect2(s.x-60,12,48,48),"in":Rect2(s.x-60,s.y*0.5-56,48,48),"out":Rect2(s.x-60,s.y*0.5+4,48,48),
		"me":Rect2(s.x-60,s.y*0.5+64,48,48),"clear":Rect2(12,s.y-52,132,40)}

func open_map() -> void:
	big = true; touches.clear(); stick = Vector2.ZERO; stick_id = -1; look_id = -1
	map_fingers.clear(); zoom = 4.0; pan = here_2d(); follow = true  # dibuka menempel ke pemain

func set_zoom(z: float, anchor: Vector2) -> void:  # titik di bawah jari tetap diam
	var world := pan+(anchor-size*0.5)/big_k()
	zoom = clampf(z,1.0,12.0)
	pan = clamp_pan(world-(anchor-size*0.5)/big_k()) if zoom > 1.0 else MAP_MID

func map_down(i: int, at: Vector2) -> void:
	if map_fingers.is_empty(): map_moved = false
	else: map_moved = true
	map_fingers[i] = [at,at]

func map_drag(i: int, at: Vector2) -> void:
	if not map_fingers.has(i): return
	var f: Array = map_fingers[i]
	var before: Vector2 = f[1]; f[1] = at
	if at.distance_to(f[0]) > 12.0: map_moved = true
	if map_fingers.size() == 1:
		if map_moved and zoom > 1.0: follow = false; pan = clamp_pan(pan-(at-before)/big_k())
	else:
		for other in map_fingers:
			if other == i: continue
			var o: Vector2 = map_fingers[other][1]
			var span := before.distance_to(o)
			if span > 20.0: set_zoom(zoom*at.distance_to(o)/span,(at+o)*0.5)
			break

func map_up(i: int, at: Vector2) -> void:
	if not map_fingers.has(i): return
	map_fingers.erase(i)
	if big and map_fingers.is_empty() and not map_moved: pick(at)

func pick(at: Vector2) -> void:
	var b := map_buttons()
	if b["close"].has_point(at): big = false
	elif b["in"].has_point(at): set_zoom(zoom*1.6,size*0.5)
	elif b["out"].has_point(at): set_zoom(zoom/1.6,size*0.5)
	elif b["me"].has_point(at): zoom = maxf(zoom,4.0); pan = here_2d(); follow = true
	elif b["clear"].has_point(at) and dest >= 0: dest = -1; route = PackedVector2Array()
	else:
		var list := places(); var best := -1; var near := 34.0
		for i in list.size():
			var d: float = at.distance_to(to_screen(list[i][1]))
			if d < near: near = d; best = i
		if best >= 0:
			dest = best; update_route(here_2d()); game.toast("Tujuan: "+list[best][0])

# ikon sama dipakai di peta dan legenda
func mark(kind: String, c: Vector2, r := 6.0) -> void:
	match kind:
		"warung":
			draw_rect(Rect2(c-Vector2(r*0.8,r*0.2),Vector2(r*1.6,r)),Color("f5ae69"))
			draw_colored_polygon(PackedVector2Array([c+Vector2(-r,-r*0.2),c+Vector2(0,-r),c+Vector2(r,-r*0.2)]),Color("f5ae69"))
		"spbu":
			draw_rect(Rect2(c-Vector2(r*0.7,r),Vector2(r,r*2)),Color("e2564a"))
			draw_line(c+Vector2(r*0.3,-r*0.4),c+Vector2(r,0),Color("e2564a"),2.0); draw_line(c+Vector2(r,0),c+Vector2(r,r*0.8),Color("e2564a"),2.0)
		"istirahat":
			draw_line(c+Vector2(-r,0),c+Vector2(r,0),Color("9fe0c0"),2.5)
			for x in [-0.7,0.7]: draw_line(c+Vector2(x*r,0),c+Vector2(x*r,r*0.8),Color("9fe0c0"),2.0)
			draw_line(c+Vector2(-r,-r*0.7),c+Vector2(r,-r*0.7),Color("9fe0c0"),2.0)
		"pandang":
			draw_colored_polygon(PackedVector2Array([c+Vector2(-r,r*0.7),c+Vector2(-r*0.2,-r*0.8),c+Vector2(r*0.3,0),c+Vector2(r*0.6,-r*0.4),c+Vector2(r,r*0.7)]),Color("b9d67a"))

func poi() -> Array:
	var list := []
	for s in game.sites():
		if s["kind"] == "house" and s.has("side") and int(s["i"])%3 == 0: list.append(["warung",s["p"]])
		elif s["kind"] == "spbu": list.append(["spbu",s["p"]])
		elif s["kind"] == "spot": list.append(["istirahat",s["p"]])
	list.append(["warung",Vector2(-10,112)]); list.append(["istirahat",Vector2(-30,62)])
	list.append(["istirahat",Vector2(game.camp.x,game.camp.z)])
	var coast: Vector2 = on_road(game.SEA_A-0.06,game.r2(game.SEA_A-0.06)+58.0)
	list.append(["warung",coast])
	for p in [Vector2(-37,80),game.ZONES[0][1],game.ZONES[1][1],Vector2(22,Sumbar.river_z(22)-21),Vector2(18,Sumbar.river_z(18)-70)]: list.append(["pandang",p])
	list.append(["warung",Vector2(190,2016)]); list.append(["warung",Vector2(-75,1522)]); list.append(["warung",Vector2(-303,1634)])
	list.append(["istirahat",Vector2(-183,Sumbar.river_z(-183)+29)]); list.append(["istirahat",Vector2(105,1885)])
	return list

func map_data() -> void:
	if not road_cells.is_empty(): return
	for path: PackedVector2Array in game.road_net():
		for i in path.size()-1:
			var key := Vector2i(((path[i]+path[i+1])*0.005).floor())  # petak 100 m
			if not road_cells.has(key): road_cells[key] = PackedVector2Array()
			road_cells[key].append(path[i]); road_cells[key].append(path[i+1])
	waters = [lake_shape()]
	for n in 2:
		var p := PackedVector2Array()
		for i in 60:
			var a := i*TAU/60.0
			p.append(Sumbar.LAKES[n][0]+Vector2.from_angle(a)*Sumbar.LAKES[n][1]*1.1*Sumbar.lake_warp(n,a))
		waters.append(p)
	var low := PackedVector2Array()
	for i in 62:
		var x := -505.0+i*10.0
		canyon.append(Vector2(x,Sumbar.river_z(x)-52.0)); low.append(Vector2(x,Sumbar.river_z(x)+52.0))
		if x <= 60.0: river.append(Vector2(x,Sumbar.river_z(x)))
	low.reverse(); canyon.append_array(low)

# potong ruas ke lingkaran peta kecil
func clip_round(a: Vector2, b: Vector2, c: Vector2, r: float) -> PackedVector2Array:
	var d := b-a; var f := a-c
	var qa := d.dot(d); var qb := 2.0*f.dot(d); var disc := qb*qb-4.0*qa*(f.dot(f)-r*r)
	if disc <= 0.0 or qa <= 0.0: return PackedVector2Array()
	var t0 := maxf((-qb-sqrt(disc))/(2.0*qa),0.0); var t1 := minf((-qb+sqrt(disc))/(2.0*qa),1.0)
	return PackedVector2Array([a+d*t0,a+d*t1]) if t0 < t1 else PackedVector2Array()

func fill(poly: PackedVector2Array, circle: PackedVector2Array, c: Color) -> void:
	for p in Geometry2D.intersect_polygons(poly,circle):
		if not Geometry2D.triangulate_polygon(p).is_empty(): draw_colored_polygon(p,c)

func draw_big() -> void:
	map_data()
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.08,0.06,0.04,0.95))
	var k := big_k(); var xf := Transform2D(0.0,Vector2(k,k),0.0,size*0.5-pan*k)
	draw_colored_polygon(xf*canyon,Color(0.42,0.34,0.22,0.75))
	draw_polyline(xf*river,Color(0.4,0.68,0.75),maxf(2.0,22.0*k),true)
	for w in waters: draw_colored_polygon(xf*w,Color(0.3,0.55,0.7))
	for zone in game.ZONES:
		draw_circle(to_screen(zone[1]),zone[4]*k*0.6,Color(0.45,0.55,0.25,0.4))
	for path in game.road_net():
		draw_polyline(xf*path,Color(Ui.PAPER,0.8),clampf(2.0*sqrt(zoom),2.0,5.0),true)
	if route.size() > 1: draw_polyline(xf*route,Ui.BRICK,clampf(3.5*sqrt(zoom),3.5,7.0),true)
	for m in poi():
		if m[0] == "warung" and zoom < 3.0: continue  # baru tampil saat diperbesar
		var off := Vector2(13,6) if m[0] == "pandang" else Vector2.ZERO  # jangan tertutup titik tujuan
		mark(m[0],to_screen(m[1])+off,clampf(4.0+zoom,5.0,9.0))
	for n in game.mates.values():
		var q := to_screen(Vector2(n["bike"].position.x,n["bike"].position.z))
		draw_circle(q,5,Color("6fb1ff")); draw_arc(q,8,0,TAU,16,Color("6fb1ff"),1.5,true)
	var list := places()
	for i in list.size():
		var p := to_screen(list[i][1])
		draw_circle(p,6,Ui.BRICK if i == dest else Ui.GOLD)
		if zoom >= 2.5 or i == dest or list[i][0] in BESAR: text(list[i][0],p+Vector2(0,-14),Ui.PAPER,12)
	var at := to_screen(here_2d()); var h := heading()
	var f := Vector2(sin(h),cos(h)); var side := Vector2(-f.y,f.x)
	draw_colored_polygon(PackedVector2Array([at+f*11,at-f*6+side*7,at-f*6-side*7]),Color("6fb1ff"))
	# utara = atas layar
	draw_colored_polygon(PackedVector2Array([Vector2(36,14),Vector2(29,34),Vector2(43,34)]),Ui.BRICK)
	text("U",Vector2(36,45),Ui.PAPER,14)
	draw_style_box(Ui.box(Color(Ui.GLASS,0.92),10),Rect2(8,56,108,88))
	var y := 70.0
	for m in [["warung","Warung"],["spbu","SPBU"],["istirahat","Istirahat"],["pandang","Pemandangan"]]:
		mark(m[0],Vector2(22,y),7.0)
		draw_string(ThemeDB.fallback_font,Vector2(36,y+4),m[1],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color(Ui.PAPER,0.8))
		y += 20.0
	var b := map_buttons()
	for key in b:
		if key == "clear" and dest < 0: continue
		var r: Rect2 = b[key]
		var sb := Ui.box(Color(Ui.GLASS,0.85),12); sb.border_color = Color(Ui.GOLD,0.6)
		draw_style_box(sb,r)
		text({"close":"×","in":"+","out":"−","me":"◎","clear":"Hapus tujuan"}[key],r.get_center(),Ui.GOLD,13 if key == "clear" else 22)
	text(guide() if dest >= 0 else "Ketuk nama tempat untuk jadi tujuan",Vector2(size.x*0.5,size.y-16),Ui.PAPER,13)

func lake_shape() -> PackedVector2Array:
	var shore := PackedVector2Array()
	for i in 96:
		var t := wrapf(i*TAU/96.0,-PI,PI)
		shore.append(game.lake_point(t,51.0-game.shore_warp(t)))
	return shore

func _process(d: float) -> void:
	game.room_ui.place_talk(game.btn_scale,game.left_handed)
	refresh_held()
	for k in buttons():
		press[k] = move_toward(press.get(k,0.0),1.0 if held(k) else 0.0,d*9.0)
	shown_speed = lerpf(shown_speed,game.vel.length()*3.6,1.0-exp(-10.0*d))
	if shown_speed < 0.5: shown_num = 0
	elif absf(shown_speed-shown_num) > 0.6: shown_num = roundi(shown_speed)
	shown_rpm = lerpf(shown_rpm,0.0 if game.foot else game.rpm,1.0-exp(-12.0*d))
	speedo.visible = not game.foot and not big
	if speedo.visible: speedo.queue_redraw()
	idle += d
	if big and follow and map_fingers.is_empty() and zoom > 1.0: pan = here_2d()
	map_k = lerpf(map_k,lerpf(0.34,0.2,clampf(game.vel.length()/22.0,0.0,1.0)),1.0-exp(-2.0*d))  # makin kencang, makin luas
	var pos_now: Vector3 = game.ppos if game.foot else game.pos
	# nama tempat terdekat tidak perlu dicari 60 kali per detik: 4 kali sudah lebih dari cukup
	place_t -= d
	var found := here_name
	if place_t <= 0.0:
		place_t = 0.25
		found = ""
		var flat := Vector2(pos_now.x,pos_now.z)
		for place in places():
			if flat.distance_squared_to(place[1]) < 625.0: found = place[0]
	if found != here_name:
		here_name = found
		if found != "" and not game.in_menu: game.toast("Kamu tiba di "+found)
	calm = move_toward(calm,0.3 if idle > 3.0 and game.hud_fade else 1.0,d*(4.0 if idle < 1.0 else 0.8))
	# kontrol menyingkir saat panel samping terbuka
	modulate.a = move_toward(modulate.a,0.0 if game.menu.visible or game.room_ui.panel.visible else 1.0,d*7.0)
	route_t -= d
	if route_t <= 0.0:
		route_t = 1.0; update_route(Vector2(pos_now.x,pos_now.z))
	redraw_t += d
	if redraw_t >= 0.033:
		redraw_t = 0.0; queue_redraw()

func text(t: String, center: Vector2, c: Color, fs := 14) -> void:
	var w: float = ThemeDB.fallback_font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	var x: float = clampf(center.x-w*0.5,8.0,maxf(8.0,size.x-w-8.0))
	draw_string(ThemeDB.fallback_font,Vector2(x,center.y+fs*0.36),t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,c)

func icon(k: String, c: Vector2, ink: Color) -> void:
	match k:
		"cam":
			draw_rect(Rect2(c-Vector2(11,7),Vector2(22,15)),ink,false,2); draw_arc(c+Vector2(0,1),4,0,TAU,16,ink,2)
			draw_line(c+Vector2(-5,-10),c+Vector2(4,-10),ink,3)
		"wx":
			draw_arc(c,6,0,TAU,20,ink,2)
			for i in 8:
				var d := Vector2.from_angle(i*TAU/8)
				draw_line(c+d*9,c+d*13,ink,2)
		"pause":
			for x in [-6.0,6.0]: draw_line(c+Vector2(x,-9),c+Vector2(x,9),ink,5)
		"gas":
			for i in 3: draw_polyline(PackedVector2Array([c+Vector2(-11,-3+i*9),c+Vector2(0,-13+i*9),c+Vector2(11,-3+i*9)]),ink,3,true)
		"rem":
			draw_arc(c,13,0,TAU,28,ink,2,true); draw_circle(c,4,ink); draw_arc(c,18,-0.8,0.8,10,ink,4,true)
		"blk":
			for x in [-7.0,7.0]: draw_polyline(PackedVector2Array([c+Vector2(x,-13),c+Vector2(x-5,-4),c+Vector2(x+4,4),c+Vector2(x,13)]),ink,2,true)
		"angkat":
			draw_arc(c+Vector2(-9,9),7,0,TAU,16,ink,2,true); draw_arc(c+Vector2(10,-7),7,0,TAU,16,ink,2,true)
			draw_polyline(PackedVector2Array([c+Vector2(-9,9),c+Vector2(-1,-3),c+Vector2(10,-7)]),ink,2,true)
		"room":
			draw_arc(c+Vector2(-5,-4),4,0,TAU,14,ink,2,true); draw_arc(c+Vector2(7,-3),3,0,TAU,12,ink,2,true)
			draw_arc(c+Vector2(-5,10),8,PI,TAU,14,ink,2,true); draw_arc(c+Vector2(7,9),6,PI*1.2,TAU,12,ink,2,true)

func glass(c: Vector2, rad: float, p: float, a: float) -> void:
	draw_circle(c,rad,Color(Ui.GLASS,0.34*a).lerp(Color(Ui.BRICK,0.85),p))
	draw_arc(c,rad,0,TAU,40,Color(Ui.GOLD,0.5*a+0.5*p),1.5,true)

func label_tombol(k: String) -> String:
	match k:
		"act": return "Naik" if game.foot else "Turun"
		"mesin": return "Matikan" if game.mesin else "Starter"
		"spion": return "Spion ↓" if game.jalu_bawah else "Spion ↑"
	return "Panggil"

func _draw() -> void:
	if big:
		draw_big(); return
	var jc := joy_center(); var held_a := 1.0 if stick_id >= 0 else calm
	var ks: float = game.btn_scale; var op: float = game.btn_alpha
	glass(jc,60*ks,0.0,held_a*0.7*op)
	glass(jc+stick*42*ks,24*ks,0.0,held_a*op)
	draw_circle(jc+stick*42*ks,9*ks,Color(Ui.PAPER,0.75*held_a*op))
	var b := buttons()
	for k in b:
		if k == "map": continue
		var r: Rect2 = b[k]; var c := r.get_center(); var p: float = press.get(k,0.0)
		var a := maxf(calm,p)
		if k in ["gas","rem","blk","angkat"]: a = maxf(a,0.6)
		var ink := Color(Ui.PAPER,(0.35+0.6*a)*op)
		a *= op
		if k in ["act","spawn","mesin","spion"]:
			var sb := Ui.box(Color(Ui.GLASS,0.45*a).lerp(Ui.BRICK,p),int(r.size.y*0.5))
			sb.border_color = Color(Ui.GOLD,0.5*a)
			draw_style_box(sb,r.grow(-3.0*p))
			text(label_tombol(k),c,ink,int((13 if k == "spion" else 15)*ks))
			continue
		var big: bool = k in PEDALS
		glass(c,r.size.x*0.5*(1.0-0.08*p),p,a)
		if big:
			draw_set_transform(c,0.0,Vector2(ks,ks)); icon(k,Vector2(0,-5),ink); draw_set_transform(Vector2.ZERO)
			text({"gas":"Gas","rem":"Rem","blk":"Drift","angkat":"Angkat"}[k],c+Vector2(0,23*ks),Color(ink,ink.a*0.8),int(10*ks))
		else: icon(k,c,ink)
	draw_map()

func draw_speedo() -> void:
	if game.cam_mode == 1 and not game.foot: return  # sudah ada di speedometer motor
	var ks: float = game.btn_scale
	var c := Vector2((156.0*ks+size.x-322.0*ks)*0.5,size.y-30)
	if game.left_handed: c.x = size.x-c.x
	var num := str(shown_num)
	_teks_speedo(num,c+Vector2(1,-9),Color(0,0,0,0.45),34); _teks_speedo(num,c+Vector2(0,-10),Ui.PAPER,34)
	_teks_speedo("km/j  ·  gigi %d" % game.gear if game.mesin else "mesin mati",c+Vector2(0,14),Color(Ui.PAPER,0.75),11)
	var f := clampf(shown_rpm/9800.0,0.0,1.0)
	speedo.draw_arc(c+Vector2(0,12),48,PI*1.08,PI*1.92,32,Color(1,1,1,0.18),2,true)
	speedo.draw_arc(c+Vector2(0,12),48,PI*1.08,PI*(1.08+0.84*f),32,Ui.BRICK if f > 0.84 else Ui.GOLD,3,true)

func _teks_speedo(t: String, center: Vector2, c: Color, fs: int) -> void:
	var w: float = ThemeDB.fallback_font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	speedo.draw_string(ThemeDB.fallback_font,center+Vector2(-w*0.5,fs*0.36),t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,c)

# peta kecil: utara di atas, pemain selalu di tengah, dunia yang bergeser
func draw_map() -> void:
	map_data()
	var m: Vector2 = buttons()["map"].get_center(); var k := map_k; var a := 0.35+0.65*calm
	var here := here_2d(); var reach := MAP_R/k
	glass(m,MAP_R,0.0,a)
	var circle := PackedVector2Array()
	for i in 40: circle.append(m+Vector2.from_angle(i*TAU/40.0)*(MAP_R-2.0))
	var xf := Transform2D(0.0,Vector2(k,k),0.0,m-here*k)
	if here.y > 1200.0: fill(xf*canyon,circle,Color(0.45,0.36,0.22,0.7*a))
	for w in waters: fill(xf*w,circle,Color(0.4,0.66,0.82,a))
	var lines := PackedVector2Array()
	for i in river.size()-1: lines.append_array(clip_round(xf*river[i],xf*river[i+1],m,MAP_R-4.0))
	if lines.size() > 1: draw_multiline(lines,Color(0.45,0.75,0.82,a),maxf(3.0,18.0*k))
	lines = PackedVector2Array()
	var lo := Vector2i(((here-Vector2.ONE*(reach+100.0))*0.01).floor()); var hi := Vector2i(((here+Vector2.ONE*reach)*0.01).floor())
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			var seg: PackedVector2Array = road_cells.get(Vector2i(x,y),PackedVector2Array())
			for i in range(0,seg.size(),2): lines.append_array(clip_round(xf*seg[i],xf*seg[i+1],m,MAP_R-2.0))
	if lines.size() > 1: draw_multiline(lines,Color(Ui.PAPER,0.95*a),2.6)
	if dest >= 0 and route.size() > 1:
		var way := PackedVector2Array()
		for i in route.size()-1: way.append_array(clip_round(xf*route[i],xf*route[i+1],m,MAP_R-2.0))
		if way.size() > 1: draw_multiline(way,Color(Ui.GOLD,a),3.2)
	for p in poi():
		var q: Vector2 = xf*p[1]
		if q.distance_to(m) < MAP_R-8.0: mark(p[0],q,4.0)
	for p in places():
		var q: Vector2 = xf*p[1]
		if q.distance_to(m) < MAP_R-6.0: draw_circle(q,2.6,Color(Ui.GOLD,a))
	for n in game.mates.values():
		var q: Vector2 = xf*Vector2(n["bike"].position.x,n["bike"].position.z)
		draw_circle(m+(q-m).limit_length(MAP_R-4.0),3.5,Color("6fb1ff"))
	var h := heading()
	var f := Vector2(sin(h),cos(h)); var side := Vector2(-f.y,f.x)
	draw_colored_polygon(PackedVector2Array([m+f*9,m-f*5+side*5.5,m-f*2,m-f*5-side*5.5]),Color("6fb1ff"))
	text("U",m+Vector2(0,-MAP_R+8.0),Color(Ui.PAPER,a),10)
	if dest >= 0:
		var goal: Vector2 = xf*places()[dest][1]
		var at := m+(goal-m).limit_length(MAP_R-3.0)  # di luar jangkauan: menempel di tepi sebagai penunjuk arah
		draw_circle(at,4,Ui.BRICK); draw_arc(at,4,0,TAU,12,Ui.PAPER,1.0,true)
		var g := guide()
		var wd: float = ThemeDB.fallback_font.get_string_size(g,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
		var box := Rect2(size.x-wd-18,m.y+MAP_R+5,wd+14,19)
		draw_style_box(Ui.box(Color(Ui.GLASS,0.7),8),box)
		text(g,box.get_center(),Ui.PAPER,11)
