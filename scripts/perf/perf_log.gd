extends Node
# Satu kelompok baris PERF tiap 10 detik selama "statistik" menyala.
# Di HP: adb logcat -s godot | grep -E "PERF|UJI|LOWPOLY|ERROR"
const EVERY := 10.0
const TUNGGU := 3.0  # detik dibuang tiap pergantian fase (kompilasi shader, rumput dibangun ulang)
# true = tiap jendela mematikan SATU hal, untuk mencari penyebab lambat
const UJI_AB := false
const FASE := ["dasar","tanpa_ao","tanpa_bayangan","tanpa_glow","tanpa_okluder","tanpa_spion","tanpa_sinar","tanpa_pass","skala55"]
var game
var fase := 0; var putaran := 1; var tunggu := 0.0; var tercatat := false; var level_uji := -1
var asal := {}  # nilai di luar preset sebelum uji; kosong = tidak sedang menguji
var frames := PackedFloat32Array()
var span := 0.0; var total := 0.0; var n_gpu := 0
var jumlah := {"dc":0.0,"tri":0.0,"cpu":0.0,"gpu":0.0,"skrip":0.0,"gerak":0.0,"kamera":0.0,"fisika":0.0}
var commit_lalu := false; var job_lalu := false; var commit_total := 0
var pisah := {"commit":[0.0,0],"job":[0.0,0],"tenang":[0.0,0]}  # [jumlah ms, jumlah frame]

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and game: _buang()

func _quad() -> MeshInstance3D:
	for o in game.cam.get_children():
		if o is MeshInstance3D and o.mesh and o.mesh.surface_get_material(0) == game.udara: return o
	return null

# semua yang bisa diubah uji, dikembalikan ke nilai preset yang sedang dipilih
func _dasar() -> void:
	var q: Array = game.QUALITY[game.level]
	var vp := get_viewport()
	vp.scaling_3d_scale = q[0]  # resolusi dinamis dibekukan selama uji
	vp.use_occlusion_culling = asal["okluder"]
	game.sun.shadow_enabled = q[1] > 0
	game.env.glow_enabled = asal["glow"]
	game.udara.set_shader_parameter("jumlah",4 if game.level <= 1 else 8)
	game.udara.set_shader_parameter("sinar_aktif",1.0)
	var layar := _quad()
	if layar: layar.visible = true
	game.spion_mati = false
	Engine.max_fps = int(q[10])

func _terapkan() -> void:
	if asal.is_empty():
		asal = {"okluder":get_viewport().use_occlusion_culling,"glow":game.env.glow_enabled}
		level_uji = game.level; game.uji_aktif = true
	elif level_uji != game.level:
		print("UJI preset berubah %d -> %d, fase diulang dari awal" % [level_uji,game.level])
		level_uji = game.level; fase = 0; putaran = 1; _buang()
	_dasar()
	match FASE[fase]:
		"tanpa_ao": game.udara.set_shader_parameter("jumlah",0)
		"tanpa_bayangan": game.sun.shadow_enabled = false
		"tanpa_glow": game.env.glow_enabled = false
		"tanpa_okluder": get_viewport().use_occlusion_culling = false
		"tanpa_spion": game.spion_mati = true
		"tanpa_sinar": game.udara.set_shader_parameter("sinar_aktif",0.0)
		"tanpa_pass":  # sengaja gabungan: seluruh pass layar penuh (AO, kabut, god ray)
			var layar := _quad()
			if layar: layar.visible = false
		"skala55": get_viewport().scaling_3d_scale = 0.55

# statistik dimatikan atau kembali ke menu
func _selesai() -> void:
	if asal.is_empty(): return
	_dasar()
	asal = {}; fase = 0; putaran = 1; game.uji_aktif = false
	game.apply_quality(game.level)
	print("UJI berhenti, pengaturan dipulihkan")

func _nol_medan() -> void:
	game.stat_job_ms = 0.0; game.stat_job_total_ms = 0.0; game.stat_commit_ms = 0.0; game.stat_commit = 0; game.stat_bawah = 0
	commit_lalu = false; job_lalu = false; commit_total = 0

# buang jendela yang sedang berjalan
func _buang() -> void:
	frames.clear(); span = 0.0; n_gpu = 0; tercatat = false
	for k in jumlah: jumlah[k] = 0.0
	for k in pisah: pisah[k] = [0.0,0]
	_nol_medan()
	tunggu = TUNGGU if UJI_AB else 0.0

func _process(dt: float) -> void:
	if not game.stats.visible or game.in_menu:
		_selesai(); _buang(); return
	if UJI_AB:
		if game.menu.visible or game.photo:  # jeda atau mode foto: tidak diukur
			_buang(); return
		_terapkan()
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	if tunggu > 0.0:
		tunggu -= dt; _nol_medan(); return
	if not tercatat:
		tercatat = true
		if UJI_AB:
			var layar := _quad()
			print("UJI MULAI fase=%s putaran=%d preset=%d | skala=%.2f bayangan=%s glow=%s okluder=%s ao=%d sinar=%.0f pass=%s spion_mati=%s" % [
				FASE[fase], putaran, game.level, get_viewport().scaling_3d_scale, game.sun.shadow_enabled, game.env.glow_enabled,
				get_viewport().use_occlusion_culling, game.udara.get_shader_parameter("jumlah"),
				game.udara.get_shader_parameter("sinar_aktif"), layar != null and layar.visible, game.spion_mati])
	# dt milik frame SEBELUMNYA, jadi dipasangkan dengan keadaan frame sebelumnya
	var kunci := "commit" if commit_lalu else "job" if job_lalu else "tenang"
	pisah[kunci][0] += dt*1000.0; pisah[kunci][1] += 1
	commit_lalu = game.stat_commit > commit_total; commit_total = game.stat_commit
	job_lalu = game.terrain_task >= 0
	jumlah["dc"] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	jumlah["tri"] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	jumlah["cpu"] += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if gpu > 0.0: jumlah["gpu"] += gpu; n_gpu += 1
	jumlah["skrip"] += Performance.get_monitor(Performance.TIME_PROCESS)*1000.0
	jumlah["kamera"] += game.cam_us/1000.0
	jumlah["fisika"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0
	if game.vel.length() > 1.0: jumlah["gerak"] += 1.0
	frames.append(dt*1000.0); span += dt; total += dt
	if span < EVERY: return
	_lapor()
	if UJI_AB:
		print("UJI SELESAI fase=%s putaran=%d%s" % [FASE[fase], putaran, " (pemanasan, abaikan)" if putaran == 1 else ""])
		fase = (fase+1)%FASE.size()
		if fase == 0: putaran += 1
	_buang()

func _lapor() -> void:
	frames.sort()
	var mb := 1048576.0
	var n := float(frames.size())
	var lambat := maxi(1,int(n*0.01)); var total_ms := 0.0
	for i in lambat: total_ms += frames[frames.size()-1-i]
	print("PERF menit=%.1f fps=%.1f low1=%.1ffps p95=%.0fms terburuk=%.0fms mem=%.0fMB video=%.0fMB objek=%d node=%d yatim=%d skala=%.2f batas=%d preset=%d" % [
		total/60.0, n/span, 1000.0*lambat/total_ms, frames[int((n-1)*0.95)], frames[frames.size()-1],
		Performance.get_monitor(Performance.MEMORY_STATIC)/mb, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/mb,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), get_viewport().scaling_3d_scale, Engine.max_fps, game.level])
	var gpu := "%.1fms" % (jumlah["gpu"]/n_gpu) if n_gpu > 0 else "tidak_tersedia"
	print("PERF2 renderer=%s gerak=%d%% draw=%.0f segitiga=%.0fk cpu_render=%.1fms gpu=%s skrip=%.1fms kamera=%.2fms fisika=%.1fms" % [
		RenderingServer.get_current_rendering_method(), roundi(jumlah["gerak"]*100.0/n), jumlah["dc"]/n, jumlah["tri"]/n/1000.0,
		jumlah["cpu"]/n, gpu, jumlah["skrip"]/n, jumlah["kamera"]/n, jumlah["fisika"]/n])
	var rata := func(k: String) -> float: return pisah[k][0]/maxi(1,pisah[k][1])
	print("PERF3 fase=%s antre=%d jalan=%d jadi=%d job_rata=%.0fms job_max=%.0fms commit_max=%.1fms belum_jadi=%d darurat_total=%d darurat_max=%.0fms darurat_jumlah_ms=%.0f | frame_commit=%.0fms(%d) frame_job=%.0fms(%d) frame_tenang=%.0fms(%d)" % [
		FASE[fase] if UJI_AB else "-", game.chunk_queue.size(), 1 if game.terrain_task >= 0 else 0, game.stat_commit,
		game.stat_job_total_ms/maxi(1,game.stat_commit), game.stat_job_ms, game.stat_commit_ms, game.stat_bawah,
		game.darurat_n, game.darurat_ms_max, game.darurat_ms_total,
		rata.call("commit"), pisah["commit"][1], rata.call("job"), pisah["job"][1], rata.call("tenang"), pisah["tenang"][1]])
