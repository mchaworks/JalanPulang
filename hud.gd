extends Control
const Ui := preload("res://scripts/ui/ui.gd")
var game; var stick := Vector2.ZERO; var look_id := -1
var stick_id := -1; var touches := {}
var press := {}  # animasi tekan tiap tombol, 0..1
var redraw_t := 0.0; var idle := 0.0; var calm := 1.0; var shown_speed := 0.0
const ICONS := ["pause","cam","wx","room"]
const MAP_K := 0.042
var dest := -1; var map_roads: Array = []
var big := false; var here_name := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE

func buttons() -> Dictionary:
	var s := size; var b := {}
	for i in ICONS.size(): b[ICONS[i]] = Rect2(12+i*52,10,44,44)
	b["map"] = Rect2(s.x-94,10,84,84)
	if game.foot:
		b["spawn"] = Rect2(s.x-214,s.y-68,98,54); b["act"] = Rect2(s.x-108,s.y-68,98,54)
	else:
		var i := 0
		for k in ["gas","rem","blk","angkat"]:
			b[k] = Rect2(s.x-82-i*80,s.y-86,72,72); i += 1
		b["act"] = Rect2(s.x-100,s.y-142,90,42)
	return b
func held(k: String) -> bool: return k in touches.values()
func joy_center() -> Vector2: return Vector2(90,size.y-90)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		idle = 0.0
		if e.pressed:
			if big: pick(e.position); return
			if game.ui_blocks(e.position): return  # sentuhan di panel tidak tembus ke game
			var b := buttons()
			for k in b:
				if b[k].has_point(e.position):
					touches[e.index] = k; tap(k); return
			if e.position.distance_to(joy_center()) < 100: stick_id = e.index; move_stick(e.position)
			elif look_id < 0: look_id = e.index
		else:
			touches.erase(e.index)
			if e.index == stick_id: stick_id = -1; stick = Vector2.ZERO
			if e.index == look_id: look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == stick_id: move_stick(e.position)
		elif e.index == look_id:
			if game.foot and game.cam_mode != 2: game.pyaw -= e.relative.x*0.006
			else: game.look.x -= e.relative.x*0.006
			game.look.y = clampf(game.look.y-e.relative.y*0.005,-1,1)

func move_stick(p: Vector2) -> void: stick = ((p-joy_center())/50).limit_length(1)

func tap(k: String) -> void:
	match k:
		"cam":
			game.cam_mode = (game.cam_mode+1)%3; game.look = Vector2.ZERO
			game.toast("Kamera: "+["belakang","orang pertama","samping"][game.cam_mode])
		"wx":
			game.weather = (game.weather+1)%3; game.set_weather()
			game.toast("Cuaca: "+["cerah","mendung","hujan"][game.weather])
		"pause": game.toggle_pause()
		"room": game.toggle_room()
		"act": game.act()
		"spawn": game.spawn()
		"map":
			big = true; touches.clear(); stick = Vector2.ZERO; stick_id = -1; look_id = -1

func on_road(a: float, r: float) -> Vector2: return Vector2(cos(a),sin(a))*r

func places() -> Array:
	var list := [["Danau Ranau",Vector2(game.camp.x,game.camp.z)],["SPBU Simpang",on_road(game.SPBU_A,game.rr(game.SPBU_A))],
		["Desa Sukamaju",on_road(0.15,game.r2(0.15))],["Kota Lama",on_road(0.95,game.r2(0.95))],["Pantai Senja",on_road(game.SEA_A,game.r2(game.SEA_A))]]
	for zone in game.ZONES: list.append([zone[0],zone[1]])
	return list

func big_k() -> float: return (size.y*0.46)/1000.0

func pick(at: Vector2) -> void:
	var list := places(); var best := -1; var near := 34.0
	for i in list.size():
		var d: float = at.distance_to(size*0.5+list[i][1]*big_k())
		if d < near: near = d; best = i
	if best >= 0:
		dest = best; game.toast("Tujuan: "+list[best][0])
	elif at.x < 160 and at.y > size.y-60:
		dest = -1
	big = false

func draw_big() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.08,0.06,0.04,0.93))
	var c := size*0.5; var k := big_k()
	draw_circle(c+game.LAKE*k,150*k,Color(0.3,0.55,0.7))
	for zone in game.ZONES:
		draw_circle(c+zone[1]*k,zone[4]*k*0.6,Color(0.45,0.55,0.25,0.45))
	for path in game.road_net():
		var line := PackedVector2Array()
		for i in range(0,path.size(),3): line.append(c+path[i]*k)
		line.append(c+path[path.size()-1]*k)
		draw_polyline(line,Color(Ui.PAPER,0.8),2.0,true)
	var list := places()
	for i in list.size():
		var p: Vector2 = c+list[i][1]*k
		draw_circle(p,6,Ui.BRICK if i == dest else Ui.GOLD)
		text(list[i][0],p+Vector2(0,-13),Ui.PAPER,11)
	var here: Vector3 = game.ppos if game.foot else game.pos
	draw_circle(c+Vector2(here.x,here.z)*k,5,Color("6fb1ff"))
	text("Ketuk nama tempat · ketuk kosong untuk tutup",Vector2(size.x*0.5,size.y-12),Color(Ui.PAPER,0.7),11)
	text("Hapus tujuan",Vector2(80,size.y-30),Ui.GOLD,13)

func _process(d: float) -> void:
	for k in buttons():
		press[k] = move_toward(press.get(k,0.0),1.0 if held(k) else 0.0,d*9.0)
	shown_speed = lerpf(shown_speed,game.vel.length()*3.6,1.0-exp(-10.0*d))
	idle += d
	var pos_now: Vector3 = game.ppos if game.foot else game.pos
	var found := ""
	for place in places():
		if Vector2(pos_now.x,pos_now.z).distance_to(place[1]) < 25.0: found = place[0]
	if found != here_name:
		here_name = found
		if found != "" and not game.in_menu: game.toast("Kamu tiba di "+found)
	calm = move_toward(calm,0.3 if idle > 3.0 and game.hud_fade else 1.0,d*(4.0 if idle < 1.0 else 0.8))
	# kontrol menyingkir saat panel samping terbuka
	modulate.a = move_toward(modulate.a,0.0 if game.menu.visible or game.room_ui.panel.visible else 1.0,d*7.0)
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

func _draw() -> void:
	if big:
		draw_big(); return
	var jc := joy_center(); var held_a := 1.0 if stick_id >= 0 else calm
	glass(jc,60,0.0,held_a*0.7)
	glass(jc+stick*42,24,0.0,held_a)
	draw_circle(jc+stick*42,9,Color(Ui.PAPER,0.75*held_a))
	var b := buttons()
	for k in b:
		if k == "map": continue
		var r: Rect2 = b[k]; var c := r.get_center(); var p: float = press.get(k,0.0)
		var a := maxf(calm,p)
		if k in ["gas","rem","blk","angkat"]: a = maxf(a,0.6)
		var ink := Color(Ui.PAPER,0.35+0.6*a)
		if k == "act" or k == "spawn":
			var sb := Ui.box(Color(Ui.GLASS,0.45*a).lerp(Ui.BRICK,p),int(r.size.y*0.5))
			sb.border_color = Color(Ui.GOLD,0.5*a)
			draw_style_box(sb,r.grow(-3.0*p))
			text(("Naik" if game.foot else "Turun") if k == "act" else "Panggil",c,ink,15)
			continue
		var big: bool = r.size.x > 60
		glass(c,r.size.x*0.5*(1.0-0.08*p),p,a)
		icon(k,c-Vector2(0,5 if big else 0),ink)
		if big: text({"gas":"Gas","rem":"Rem","blk":"Drift","angkat":"Angkat"}[k],c+Vector2(0,23),Color(ink,ink.a*0.8),10)
	if not game.foot: draw_speedo()
	draw_map()

func draw_speedo() -> void:
	var c := Vector2((156.0+size.x-322.0)*0.5,size.y-30)
	var num := "%d" % int(round(shown_speed))
	text(num,c+Vector2(1,-9),Color(0,0,0,0.45),34); text(num,c+Vector2(0,-10),Ui.PAPER,34)
	text("km/j  ·  gigi %d" % game.gear,c+Vector2(0,14),Color(Ui.PAPER,0.75),11)
	var f := clampf(game.rpm/9800.0,0.0,1.0)
	draw_arc(c+Vector2(0,12),48,PI*1.08,PI*1.92,32,Color(1,1,1,0.18),2,true)
	draw_arc(c+Vector2(0,12),48,PI*1.08,PI*(1.08+0.84*f),32,Ui.BRICK if f > 0.84 else Ui.GOLD,3,true)

func draw_map() -> void:
	var m := Vector2(size.x-52,52); var k := MAP_K; var a := 0.35+0.65*calm
	glass(m,42,0.0,a)
	draw_circle(m+game.LAKE*k,5,Color(0.45,0.68,0.8,a))
	if map_roads.is_empty():
		for path in game.road_net():
			var line := PackedVector2Array()
			for i in range(0,path.size(),4): line.append(path[i]*k)
			line.append(path[path.size()-1]*k)
			map_roads.append(line)
	draw_set_transform(m)
	for line in map_roads: draw_polyline(line,Color(Ui.PAPER,0.8*a),1.2,true)
	draw_set_transform(Vector2.ZERO)
	for n in game.mates.values(): draw_circle(m+Vector2(n["bike"].position.x,n["bike"].position.z)*k,3.5,Color("6fb1ff"))
	var here: Vector3 = game.ppos if game.foot else game.pos
	var at := m+Vector2(here.x,here.z)*k
	var h: float = game.pyaw if game.foot else game.yaw
	var f := Vector2(sin(h),cos(h)); var side := Vector2(-f.y,f.x)
	draw_colored_polygon(PackedVector2Array([at+f*6,at-f*3+side*3.5,at-f*3-side*3.5]),Ui.GOLD)
	if dest >= 0:
		var list := places()
		var goal: Vector2 = list[dest][1]
		var to := goal-Vector2(here.x,here.z)
		draw_line(at,m+goal*k,Color(Ui.GOLD,0.6),1.0,true)
		draw_circle(m+goal*k,4,Ui.BRICK); draw_arc(m+goal*k,4,0,TAU,12,Ui.PAPER,1.0,true)
		var turn := wrapf(atan2(to.x,to.y)-h,-PI,PI)
		var way := "depan" if absf(turn) < 0.6 else "belakang" if absf(turn) > 2.5 else "kiri" if turn > 0 else "kanan"
		text("%s · %d m · %s" % [list[dest][0],int(to.length()),way],m+Vector2(-32,56),Ui.PAPER,11)
