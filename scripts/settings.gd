extends "res://scripts/view.gd"

const Shell := preload("res://scripts/ui/shell.gd")
# skala 3D, bayangan, jarak pandang, radius rumput, kepadatan rumput, pohon detail, pohon jauh,
# LOD tanah, hiasan, tetes hujan, batas fps, kabut tambahan
const QUALITY := [
	[0.75,30.0,1500.0,2,9,90.0,450.0,260.0,350.0,150,30,0.001],
	[0.8,55.0,1800.0,2,12,115.0,600.0,350.0,500.0,220,60,0.0004],
	[1.0,75.0,2500.0,3,18,200.0,1000.0,500.0,900.0,400,60,0.0],
	[1.0,110.0,3000.0,4,20,260.0,1200.0,600.0,1100.0,500,60,0.0]]
var spike_now := 0.0; var spike_show := 0.0; var spike_t := 0.0
var uji_aktif := false; var spion_mati := false  # diatur perf_log
var level := 1; var hot := false; var slow_t := 0.0; var stats: Label; var shell: CanvasLayer; var volume := 0.8

func settings_start() -> void:
	var ram: int = OS.get_memory_info().get("physical",0)
	if OS.has_feature("mobile") and (OS.get_processor_count() <= 4 or (ram > 0 and ram < 4500000000)): level = 0
	var cfg := ConfigFile.new()
	var want_stats := false
	if cfg.load("user://settings.cfg") == OK:
		level = clampi(cfg.get_value("gfx","level",level),0,3)
		volume = clampf(cfg.get_value("audio","volume",volume),0.0,1.0)
		voice.deaf = cfg.get_value("audio","deaf",false)
		assist = cfg.get_value("game","assist",true)
		shake_amt = clampf(cfg.get_value("game","shake_amt",1.0 if cfg.get_value("game","shake",true) else 0.0),0.0,1.5)
		cam_dist = clampf(cfg.get_value("cam","dist",cam_dist),3.2,7.0)
		fov_base = clampf(cfg.get_value("cam","fov2",fov_base),60.0,85.0)
		steer_sens = clampf(cfg.get_value("pad","sens",steer_sens),0.6,1.6)
		btn_scale = clampf(cfg.get_value("pad","scale",btn_scale),0.85,1.2)
		btn_alpha = clampf(cfg.get_value("pad","alpha",btn_alpha),0.4,1.0)
		left_handed = cfg.get_value("pad","left",false)
		hud_fade = cfg.get_value("game","hud_fade",true)
		jalu_bawah = cfg.get_value("motor","spion_bawah",false)
		want_stats = cfg.get_value("game","stats",false)
	var layer := CanvasLayer.new(); layer.layer = 5; add_child(layer)
	stats = Label.new(); stats.visible = want_stats; stats.position = Vector2(10,62); stats.theme = Ui.theme(); Ui.chip(stats,11); layer.add_child(stats)
	shell = Shell.new(); shell.game = self; add_child(shell)
	var log_node := preload("res://scripts/perf/perf_log.gd").new(); log_node.game = self; add_child(log_node)
	set_volume(volume)
	apply_quality(level)
	open_main_menu()

func set_volume(v: float) -> void:
	volume = v
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(v,0.0001)))

func set_mic(on: bool) -> void:
	if on: voice.mic_start()
	voice.vad = on

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("gfx","level",level); cfg.set_value("audio","volume",volume); cfg.set_value("audio","deaf",voice.deaf)
	cfg.set_value("game","assist",assist); cfg.set_value("game","shake_amt",shake_amt); cfg.set_value("game","stats",stats.visible); cfg.set_value("game","hud_fade",hud_fade)
	cfg.set_value("cam","dist",cam_dist); cfg.set_value("cam","fov2",fov_base)
	cfg.set_value("pad","sens",steer_sens); cfg.set_value("pad","scale",btn_scale); cfg.set_value("pad","alpha",btn_alpha); cfg.set_value("pad","left",left_handed)
	cfg.set_value("motor","spion_bawah",jalu_bawah)
	cfg.save("user://settings.cfg")

func set_play_ui(on: bool) -> void:
	hud.visible = on; bar.visible = on; room_ui.status.visible = on
	hud.set_process_input(on); hud.touches.clear(); hud.stick = Vector2.ZERO; hud.stick_id = -1; hud.look_id = -1

func open_main_menu() -> void:
	if photo: set_photo(false)
	menu.visible = false; room_ui.panel.visible = false; note.visible = false; info.visible = false
	in_menu = true; vel = Vector2.ZERO; set_play_ui(false); shell.open("main")
	apply_fps()

func enter_game() -> void:
	in_menu = false; look = Vector2.ZERO; shell.close(); set_play_ui(true)
	apply_fps()

# menu cukup 30 fps; "hot" = HP tidak sanggup 60 walau resolusi sudah paling rendah
func apply_fps() -> void:
	Engine.max_fps = 30 if in_menu or hot else int(QUALITY[level][10])

func toggle_pause() -> void:
	room_ui.panel.visible = false
	Ui.toggle(menu)

func apply_quality(v: int) -> void:
	level = v
	var q: Array = QUALITY[v]
	get_viewport().scaling_3d_scale = q[0]
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_4X][v]
	if RenderingServer.get_current_rendering_method() == "mobile": get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	# tiap cascade menggambar ulang semua pelempar bayangan: HP lemah cukup 1
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL,DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][v]
	RenderingServer.directional_shadow_atlas_set_size([1024,2048,2048,4096][v],true)
	# split dekat dirapatkan untuk kamera motor; blend menghilangkan garis antar cascade
	sun.directional_shadow_split_1 = [0.1,0.22,0.18,0.08][v]
	sun.directional_shadow_split_2 = 0.22; sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_blend_splits = v >= 2
	sun.directional_shadow_fade_start = 0.82
	sun.shadow_bias = [0.08,0.06,0.05,0.04][v]; sun.shadow_normal_bias = [2.0,1.6,1.4,1.2][v]
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD,RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW,RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][v])
	sun.shadow_enabled = q[1] > 0; sun.directional_shadow_max_distance = maxf(q[1],1.0)
	cam.far = q[2]; grass_r = q[3]; grass_n = q[4]; terrain_lod = q[7]; fog_extra = q[11]; sky_t = 1.0
	grass_mat.set_shader_parameter("fade",16.0*grass_r)
	if udara:
		udara.set_shader_parameter("jumlah",4 if v <= 1 else 8)
		udara.set_shader_parameter("sinar_sampel",[6,8,12,16][v])
	grass_reset()  # paksa update_grass membangun ulang petak sekitarnya
	var t := get_tree()
	# LOD pohon dihitung per pohon di shader; petak hanya dibuang kalau seluruh isinya pasti tidak dipakai
	var tree_lod: float = q[5]
	for i in [2,3,4]: tree_mats()[i].set_shader_parameter("lod_r",tree_lod)
	# 27 m = acakan 12 m + cadangan beda tinggi 15 m
	for o: GeometryInstance3D in t.get_nodes_in_group("trees_near"):
		o.visibility_range_end = tree_lod+27.0+float(o.get_meta("r",0.0))
	for o: GeometryInstance3D in t.get_nodes_in_group("trees_far"):
		o.visibility_range_begin = maxf(tree_lod-27.0-float(o.get_meta("r",0.0)),0.0)
	reach_group("trees_far",q[6])
	t.call_group("terrain_near","set","visibility_range_end",q[7])
	t.call_group("terrain_far","set","visibility_range_begin",q[7])
	reach_group("detail",q[8])
	reach_group("rinci",q[8]*0.45)  # HLOD: kusen dan benda mungil hilang jauh sebelum dinding dan atap
	reach_group("clutter",[140.0,180.0,260.0,320.0][v])
	t.call_group("trees_near","set","cast_shadow",1 if v >= 1 else 0)
	for node in t.get_nodes_in_group("detail")+t.get_nodes_in_group("rinci"):
		var mmi := node as MultiMeshInstance3D
		if mmi and mmi.material_override is StandardMaterial3D and mmi.multimesh.mesh is PrimitiveMesh:
			mmi.cast_shadow = 1 if v >= 2 else 0
	rain.amount = q[9]; fireflies.visible = true
	hot = false; slow_t = 0.0; apply_fps()
	save_settings()

func reach_group(group: String, far: float) -> void:
	for node: GeometryInstance3D in get_tree().get_nodes_in_group(group):
		node.visibility_range_end = far+float(node.get_meta("r",0.0))
		node.visibility_range_end_margin = 12.0  # tidak kedip hilang-muncul di batas jarak

func settings(dt: float) -> void:
	# resolusi dinamis: fps turun -> resolusi 3D turun, fitur tidak dipangkas
	var vp := get_viewport(); var fps := Engine.get_frames_per_second()
	if in_menu: slow_t = 0.0; return
	var goal: int = 30 if hot else int(QUALITY[level][10])
	slow_t = maxf(slow_t,0.0)+dt if fps < goal*0.85 else minf(slow_t,0.0)-dt if fps >= goal-2 else 0.0
	if uji_aktif: slow_t = 0.0  # benchmark: resolusi dan batas fps tidak boleh berubah
	if slow_t > 3.0:
		slow_t = 0.0
		# sudah mentok tapi masih lambat: 30 fps yang rata lebih enak dan lebih adem daripada 40 yang patah-patah
		if vp.scaling_3d_scale <= 0.56 and goal > 30: hot = true; apply_fps()
		vp.scaling_3d_scale = maxf(0.55,vp.scaling_3d_scale-0.07)
	elif slow_t < -8.0 and not hot:
		slow_t = 0.0; vp.scaling_3d_scale = minf(QUALITY[level][0],vp.scaling_3d_scale+0.05)
	if stats.visible:
		# frame terburuk tiap detik: fps rata-rata menyembunyikan patah-patah
		var ms := get_process_delta_time()*1000.0
		spike_now = maxf(spike_now,ms); spike_t += ms
		if spike_t >= 1000.0: spike_show = spike_now; spike_now = 0.0; spike_t = 0.0
		stats.text = RenderingServer.get_current_rendering_method()+" · %d fps · terburuk %d ms · draw call %d · segitiga %dk · memori %d MB" % [Engine.get_frames_per_second(),spike_show,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)/1000,Performance.get_monitor(Performance.MEMORY_STATIC)/1048576]
