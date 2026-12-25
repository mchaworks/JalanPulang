extends "res://scripts/view.gd"

const Shell := preload("res://scripts/ui/shell.gd")
# skala 3D, bayangan, jarak pandang, radius rumput, kepadatan rumput, pohon detail, pohon jauh,
# LOD tanah, hiasan, tetes hujan, batas fps, kabut tambahan
const QUALITY := [
	[0.6,0.0,700.0,1,10,150.0,450.0,250.0,450.0,120,30,0.0016],
	[0.8,30.0,1500.0,2,14,220.0,800.0,400.0,700.0,250,60,0.0004],
	[1.0,45.0,2500.0,3,20,320.0,0.0,600.0,0.0,450,60,0.0]]
var level := 1; var slow_t := 0.0; var stats: Label; var shell: CanvasLayer; var volume := 0.8

func settings_start() -> void:
	var ram: int = OS.get_memory_info().get("physical",0)
	if OS.has_feature("mobile") and (OS.get_processor_count() <= 4 or (ram > 0 and ram < 4500000000)): level = 0
	var cfg := ConfigFile.new()
	var want_stats := false
	if cfg.load("user://settings.cfg") == OK:
		level = clampi(cfg.get_value("gfx","level",level),0,2)
		volume = clampf(cfg.get_value("audio","volume",volume),0.0,1.0)
		voice.deaf = cfg.get_value("audio","deaf",false)
		assist = cfg.get_value("game","assist",true)
		hud_fade = cfg.get_value("game","hud_fade",true)
		want_stats = cfg.get_value("game","stats",false)
	var layer := CanvasLayer.new(); layer.layer = 5; add_child(layer)
	stats = Label.new(); stats.visible = want_stats; stats.position = Vector2(10,62); stats.theme = Ui.theme(); Ui.chip(stats,11); layer.add_child(stats)
	shell = Shell.new(); shell.game = self; add_child(shell)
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
	cfg.set_value("game","assist",assist); cfg.set_value("game","stats",stats.visible); cfg.set_value("game","hud_fade",hud_fade)
	cfg.save("user://settings.cfg")

func set_play_ui(on: bool) -> void:
	hud.visible = on; bar.visible = on; room_ui.status.visible = on
	hud.set_process_input(on); hud.touches.clear(); hud.stick = Vector2.ZERO; hud.stick_id = -1; hud.look_id = -1

func open_main_menu() -> void:
	if photo: set_photo(false)
	menu.visible = false; room_ui.panel.visible = false; note.visible = false; info.visible = false
	in_menu = true; vel = Vector2.ZERO; set_play_ui(false); shell.open("main")

func enter_game() -> void:
	in_menu = false; look = Vector2.ZERO; shell.close(); set_play_ui(true)

func toggle_pause() -> void:
	room_ui.panel.visible = false
	Ui.toggle(menu)

func apply_quality(v: int) -> void:
	level = v
	var q: Array = QUALITY[v]
	get_viewport().scaling_3d_scale = q[0]
	get_viewport().msaa_3d = Viewport.MSAA_4X if v == 2 else Viewport.MSAA_2X
	sun.shadow_enabled = q[1] > 0; sun.directional_shadow_max_distance = maxf(q[1],1.0)
	cam.far = q[2]; grass_r = q[3]; grass_n = q[4]; terrain_lod = q[7]; fog_extra = q[11]; sky_t = 1.0
	grass_mat.set_shader_parameter("fade",16.0*grass_r)
	for k in grass.keys(): grass[k].queue_free()
	grass.clear()
	var t := get_tree()
	t.call_group("trees_near","set","visibility_range_end",q[5])
	t.call_group("trees_far","set","visibility_range_begin",q[5])
	t.call_group("trees_far","set","visibility_range_end",q[6])
	t.call_group("terrain_near","set","visibility_range_end",q[7])
	t.call_group("terrain_far","set","visibility_range_begin",q[7])
	t.call_group("detail","set","visibility_range_end",q[8])
	t.call_group("clutter","set","visibility_range_end",300.0 if v == 2 else 200.0)
	t.call_group("clutter","set","visible",v > 0)
	rain.amount = q[9]; fireflies.visible = v > 0
	Engine.max_fps = q[10]
	save_settings()

func settings(dt: float) -> void:
	# turunkan grafik kalau FPS rendah terus selama 8 detik
	slow_t = slow_t+dt if Engine.get_frames_per_second() < 24 else 0.0
	if slow_t > 8 and level > 0:
		slow_t = 0; apply_quality(level-1)
	if stats.visible:
		stats.text = "%d fps · draw call %d · memori %d MB" % [Engine.get_frames_per_second(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.MEMORY_STATIC)/1048576]
