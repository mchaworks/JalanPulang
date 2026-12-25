extends CanvasLayer
# Dua tahap: layar muat berlogo Jalan Pulang, lalu "ffvsl." digambar huruf per huruf
# dan memudar ke menu utama.

const BG := Color("1c1410")
const FG := Color("f4ead6")
const Ui := preload("res://scripts/ui/ui.gd")

var t := 0.0
var game  # sumber progres pembuatan dunia
var out_at := -1.0
var shown := 0.0
var near_total := 0
var bar := Control.new()
var info := Label.new()
var strokes: Array = []
var shade := ColorRect.new()
var logo := Control.new()  # ffvsl.
var home := Control.new()  # logo Jalan Pulang
var title := Label.new()

func _ready() -> void:
	layer = 10
	for x in [405.0,500.0]:  # f f
		var f := PackedVector2Array([Vector2(x,450)])
		f.append_array(arc(x+32,302,32,180,290))
		strokes.append(f)
		strokes.append(PackedVector2Array([Vector2(x-20,335),Vector2(x+35,335)]))
	strokes.append(PackedVector2Array([Vector2(590,335),Vector2(628,450),Vector2(666,335)]))
	var s := arc(748,364,29,320,90)
	s.append_array(arc(748,421,29,270,500))
	strokes.append(s)
	var l := PackedVector2Array([Vector2(830,270)])
	l.append_array(arc(860,420,30,180,90))
	strokes.append(l)
	strokes.append(PackedVector2Array([Vector2(915,449),Vector2(915,450)]))  # titik
	add_child(shade); shade.color = BG
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(logo); logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logo.modulate.a = 0.0
	logo.draw.connect(paint)
	shade.add_child(home); home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home.draw.connect(paint_home)
	shade.add_child(bar); bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.draw.connect(paint_bar)
	title.text = "Jalan Pulang"; Ui.title(title,34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shade.add_child(title)
	shade.add_child(info); info.add_theme_color_override("font_color",FG)
	info.add_theme_font_size_override("font_size",13)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	near_total = maxi(1,near_left())

func near_left() -> int:  # potongan tanah dekat pemain yang belum jadi
	var n := 0
	for c in game.chunk_queue:
		if game.chunk_dist(c) < 600.0: n += 1
	return n

# motor dari ikon aplikasi, di atas tulisan
func paint_home() -> void:
	var k := 0.42
	var o := home.size*0.5+Vector2(-96,-126)*k+Vector2(0,-48)
	for x in [52.0,140.0]:
		home.draw_arc(o+Vector2(x,126)*k,30.0*k,0.0,TAU,32,FG,8.0*k,true)
	for line in [[52,126,82,86,122,86,140,126],[118,66,140,66],[122,86,112,66]]:
		var pts := PackedVector2Array()
		for i in range(0,line.size(),2): pts.append(o+Vector2(line[i],line[i+1])*k)
		home.draw_polyline(pts,FG,8.0*k,true)
	var mid := home.size*0.5+Vector2(0,28)
	home.draw_line(mid-Vector2(28,0),mid+Vector2(28,0),Color(Ui.GOLD,0.7),2.0,true)

func paint_bar() -> void:
	var w := minf(bar.size.x*0.24,220.0)
	var a := Vector2((bar.size.x-w)*0.5,bar.size.y*0.5+52.0)
	for part in [[1.0,Color(FG,0.18)],[shown,FG]]:
		var b := a+Vector2(maxf(0.1,w*part[0]),0)
		bar.draw_line(a,b,part[1],5.0,true)
		bar.draw_circle(a,2.5,part[1]); bar.draw_circle(b,2.5,part[1])

func arc(cx: float, cy: float, r: float, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 25:
		var a := deg_to_rad(lerpf(from,to,i/24.0))
		out.append(Vector2(cx+cos(a)*r,cy+sin(a)*r))
	return out

func paint() -> void:
	var k := logo.size.y/720.0
	var origin := logo.size*0.5-Vector2(645,361)*k
	for i in strokes.size():
		var part := clampf((t-out_at-0.55-i*0.15)/0.55,0.0,1.0) if out_at >= 0 else 0.0
		if part <= 0.0: continue
		var pts: PackedVector2Array = strokes[i]
		var total := 0.0
		for j in range(1,pts.size()): total += pts[j-1].distance_to(pts[j])
		var left := total*smoothstep(0.0,1.0,part)
		for j in range(1,pts.size()):
			if left <= 0.0: break
			var a := pts[j-1]
			var span := a.distance_to(pts[j])
			if span <= 0.0: continue
			var b := a.lerp(pts[j],minf(1.0,left/span))
			logo.draw_line(origin+a*k,origin+b*k,FG,26.0*k,true)
			logo.draw_circle(origin+a*k,13.0*k,FG)
			logo.draw_circle(origin+b*k,13.0*k,FG)
			left -= span

func _process(delta: float) -> void:
	t += minf(delta,0.05)  # frame pertama yang berat tidak melompati animasi
	var left := near_left()
	near_total = maxi(near_total,left)
	var ground := clampf(1.0-float(left)/near_total,0.0,1.0)
	var veg: float = game.gen_veg
	shown = maxf(shown,(ground+veg)*0.5)
	info.text = "%s %d%%" % ["Membentuk tanah..." if ground < 1.0 else "Menanam pohon..." if veg < 1.0 else "Siap", int(shown*100)]
	# selesai kalau dunia sudah jadi; batas 40 detik supaya tidak pernah macet di sini
	if out_at < 0 and game.loaded and t >= 1.2 and ((left == 0 and veg >= 1.0) or t > 40.0): out_at = t
	var gone := 0.0 if out_at < 0 else t-out_at
	# tahap 1: layar muat memudar
	var load_a := minf(clampf(t/0.5,0.0,1.0),clampf(1.0-gone/0.45,0.0,1.0))
	for c: CanvasItem in [home,title,bar,info]: c.modulate.a = load_a
	title.position = Vector2(0,shade.size.y*0.5-25.0); title.size.x = shade.size.x
	info.position = Vector2(0,shade.size.y*0.5+62.0); info.size.x = shade.size.x
	# tahap 2: ffvsl. masuk, ditahan, keluar, lalu tirai membuka ke menu
	logo.modulate.a = clampf((gone-0.45)/0.3,0.0,1.0)*clampf(1.0-(gone-3.0)/0.5,0.0,1.0)
	shade.modulate.a = clampf(1.0-(gone-3.5)/0.6,0.0,1.0)
	home.queue_redraw(); logo.queue_redraw(); bar.queue_redraw()
	if gone >= 4.1: queue_free()
