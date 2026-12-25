extends SceneTree
# godot --headless -s tes/cuaca.gd : semua jam x cuaca x preset, dan transisinya tidak meloncat
const HOURS := ["pagi","siang","sore","golden","senja","malam"]
const WX := ["cerah","mendung","hujan","kabut"]
var g
var fails := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		print("GAGAL "+what); fails += 1

func state() -> Array:
	return [g.env.fog_density,g.sun.light_energy,g.env.ambient_light_energy,g.env.fog_light_color,g.env.fog_sky_affect]

# jalankan beberapa detik; kembalikan loncatan terbesar per frame
func run_for(sec: float) -> Array:
	var worst := [0.0,0.0,0.0,0.0,0.0]
	var last := state()
	for i in int(sec*30.0):
		g.scenery(1.0/30.0)
		var now := state()
		for k in [0,1,2,4]: worst[k] = maxf(worst[k],absf(now[k]-last[k]))
		var a: Color = now[3]; var b: Color = last[3]
		worst[3] = maxf(worst[3],maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))))
		last = now
	return worst

func smooth(w: Array, what: String) -> void:
	check(w[0] < 0.0006,"%s: kabut meloncat %.5f" % [what,w[0]])
	check(w[1] < 0.06,"%s: matahari meloncat %.3f" % [what,w[1]])
	check(w[2] < 0.03,"%s: ambient meloncat %.3f" % [what,w[2]])
	check(w[3] < 0.12,"%s: warna kabut meloncat %.3f" % [what,w[3]])
	check(w[4] < 0.03,"%s: kabut langit meloncat %.3f" % [what,w[4]])

func run() -> void:
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	g.set_process(false)
	for level in 4:
		g.apply_quality(level)
		for hour in 6:
			for wx in 4:
				var tag := "preset %d %s %s" % [level,HOURS[hour],WX[wx]]
				g.day_t = g.DAY_STEP*hour+1.0; g.weather = wx; g.set_weather(); g.snap_light()
				check(g.env.fog_density > 0.0 and g.env.fog_density <= 0.0145,"%s: densitas %.4f" % [tag,g.env.fog_density])
				check(g.sun.light_energy > 0.05,"%s: matahari mati" % tag)
				check(g.env.fog_light_color.is_equal_approx(g.sky.sky_horizon_color),"%s: warna kabut beda dengan cakrawala" % tag)
				check((g.env.fog_sky_affect > 0.0) == (wx >= 2),"%s: kabut langit %.2f" % [tag,g.env.fog_sky_affect])
	g.apply_quality(1)
	# ganti cuaca, lompat jam (istirahat), dan putaran hari penuh
	g.day_t = g.DAY_STEP+1.0; g.weather = 0; g.set_weather(); g.snap_light()
	for wx in [1,2,3,0,2,0,3]:
		g.weather = wx; g.set_weather()
		smooth(run_for(12.0),"ke cuaca "+WX[wx])
	for hour in [5,0,3,1]:
		g.day_t = g.DAY_STEP*hour
		smooth(run_for(14.0),"lompat ke "+HOURS[hour])
		check(absf(g.light_t-g.day_t) < 0.1,"cahaya menyusul jam "+HOURS[hour])
	g.day_t = 0.0; g.snap_light()
	smooth(run_for(g.DAY_STEP*6.0+5.0),"sehari penuh")
	print("GAGAL: ",fails)
	quit(1 if fails else 0)
