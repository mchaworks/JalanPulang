extends Node
# Catatan sesi panjang: satu baris PERF tiap 10 detik selama "statistik" menyala.
# Di HP: adb logcat -s godot | grep PERF
# Memori, objek, atau node yatim yang terus naik = tanda bocor. p95 yang naik pelan = tanda HP panas.
const EVERY := 10.0
var game
var frames := PackedFloat32Array()
var span := 0.0; var total := 0.0

func _process(dt: float) -> void:
	if not game.stats.visible or game.in_menu:
		frames.clear(); span = 0.0; return
	frames.append(dt*1000.0); span += dt; total += dt
	if span < EVERY: return
	frames.sort()
	var mb := 1048576.0
	print("PERF menit=%.1f fps=%.0f p95=%.0fms terburuk=%.0fms mem=%.0fMB video=%.0fMB objek=%d node=%d yatim=%d skala=%.2f batas=%d preset=%d" % [
		total/60.0, frames.size()/span, frames[int((frames.size()-1)*0.95)], frames[frames.size()-1],
		Performance.get_monitor(Performance.MEMORY_STATIC)/mb, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/mb,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), get_viewport().scaling_3d_scale, Engine.max_fps, game.level])
	frames.clear(); span = 0.0
