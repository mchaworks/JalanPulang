extends Node
# Catatan sesi panjang: satu baris PERF tiap 10 detik selama "statistik" menyala.
# Di HP: adb logcat -s godot | grep PERF
# Memori, objek, atau node yatim yang terus naik = tanda bocor. p95 yang naik pelan = tanda HP panas.
const EVERY := 10.0
var game
var frames := PackedFloat32Array()
var span := 0.0; var total := 0.0
var jumlah := {"dc":0.0,"tri":0.0,"cpu":0.0,"gpu":0.0,"skrip":0.0,"gerak":0.0}

func _process(dt: float) -> void:
	if not game.stats.visible or game.in_menu:
		frames.clear(); span = 0.0
		for k in jumlah: jumlah[k] = 0.0
		return
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	jumlah["dc"] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	jumlah["tri"] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	jumlah["cpu"] += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	jumlah["gpu"] += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	jumlah["skrip"] += Performance.get_monitor(Performance.TIME_PROCESS)*1000.0
	if game.vel.length() > 1.0: jumlah["gerak"] += 1.0
	frames.append(dt*1000.0); span += dt; total += dt
	if span < EVERY: return
	frames.sort()
	var mb := 1048576.0
	print("PERF menit=%.1f fps=%.0f p95=%.0fms terburuk=%.0fms mem=%.0fMB video=%.0fMB objek=%d node=%d yatim=%d skala=%.2f batas=%d preset=%d" % [
		total/60.0, frames.size()/span, frames[int((frames.size()-1)*0.95)], frames[frames.size()-1],
		Performance.get_monitor(Performance.MEMORY_STATIC)/mb, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/mb,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), get_viewport().scaling_3d_scale, Engine.max_fps, game.level])
	var n := float(frames.size())
	# gpu=0.0 berarti HP/driver tidak bisa mengukurnya, bukan gratis
	print("PERF2 renderer=%s gerak=%d%% draw=%.0f segitiga=%.0fk cpu_render=%.1fms gpu=%.1fms skrip=%.1fms" % [
		RenderingServer.get_current_rendering_method(), roundi(jumlah["gerak"]*100.0/n), jumlah["dc"]/n, jumlah["tri"]/n/1000.0,
		jumlah["cpu"]/n, jumlah["gpu"]/n, jumlah["skrip"]/n])
	for k in jumlah: jumlah[k] = 0.0
	frames.clear(); span = 0.0
