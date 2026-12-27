extends Node3D
var pos := Vector3(602,0,0); var yaw := 0.876; var vel := Vector2.ZERO; var vy := 0.0
var lean := 0.0; var steer := 0.0; var pit := 0.0; var pw := 0.0; var rpm := 0.0; var gear := 1; var shift := 0.0
var fuel := 0.6; var mengisi := false
var mesin := false; var starter_t := 0.0; var jalu_bawah := true
var naik := 0.0; var naik_arah := 0; var naik_sisi := 1.0; var naik_dari := Vector3.ZERO  # animasi naik/turun
const LAMA_SPION := 1.7  # detik per tangan: meraih, memutar, kembali
var spion_t := -1.0  # >= 0 selama animasi spion (kiri dulu, lalu kanan)
var malam_kuat := 0.0; var wisata_aktif := false; var foot := true; var fallen := false; var ppos := Vector3(603,0,-1); var pyaw := 0.876
var hud_fade := true; var in_menu := false; var menu_t := 0.0; var cam_mode := 1; var look := Vector2.ZERO; var assist := true; var wet := false
var bike := Node3D.new(); var body: Node3D; var ped: Node3D; var cam := Camera3D.new()
var udara: ShaderMaterial  # hamburan atmosfer (scripts/env/ao.gd)
var sun := DirectionalLight3D.new(); var env := Environment.new(); var sky := preload("res://scripts/env/painted_sky.gd").new()
var hud; var grass := {}; var grass_mesh: ArrayMesh; var mates := {}; var tick := 0.0
var grass_r := 3; var grass_n := 20; var terrain_lod := 400.0; var fog_extra := 0.0
var terrain_task := -1; var terrain_data := {}; var water_mat := ShaderMaterial.new(); var ground_mat: ShaderMaterial; var road_mat: StandardMaterial3D; var grass_mat := ShaderMaterial.new(); var chunk_queue: Array[Vector2i] = []
var throttle := 0.0; var brake_in := 0.0; var susp := 0.0; var susp_v := 0.0; var dive := 0.0
var cam_yaw := 0.0; var cam_pull := 1.0
# setelan kamera dan kontrol (bisa diatur di Pengaturan)
var shake_amt := 1.0; var cam_dist := 4.6; var fov_base := 60.0
var steer_sens := 1.0; var btn_scale := 1.0; var btn_alpha := 1.0; var left_handed := false
# suspensi depan dan belakang: posisi dan kecepatan pegas
var susp_f := 0.0; var susp_r := 0.0; var susp_fv := 0.0; var susp_rv := 0.0
var real_engine := false; var loaded := false; var grass_task := -1; var grass_job := {}; var road_paths: Array = []
var gen_veg := 0.0; var trees := {}; var parts := {}; var engine: AudioStreamGeneratorPlayback; var phase := 0.0; var weather := 0
var net: Node; var players: Node3D; var voice: Node3D; var convoy: Node; var room_ui: CanvasLayer
# laju sampel mesin, hujan, dan radio. 11025 Hz cukup untuk desis dan nada rendah
# (batas Nyquist 5,5 kHz, jauh di atas isi suaranya) dan memotong separuh kerja
# pengisian buffer tiap frame dibanding 22050 Hz
const RATE := 11025.0

# --- anggaran waktu per frame: dunia tetap lengkap, hanya pembangunannya yang dicicil ---
const FRAME_BUDGET := 0.010  # 10 ms per frame untuk pekerjaan latar; sisanya untuk gambar
var work_t := 0.0   # sisa jatah frame ini, diisi ulang tiap frame
var work_start := 0.0
var boot_heavy := true  # bangun dunia diprioritaskan sebelum pemain bisa berjalan

func work_begin() -> void:
	work_start = Time.get_ticks_usec()
	work_t = FRAME_BUDGET

# true = jatah frame ini habis, pekerjaan berat harus berhenti dan dilanjutkan frame berikutnya
func work_full() -> bool:
	work_t -= float(Time.get_ticks_usec()-work_start)*1e-6
	work_start = Time.get_ticks_usec()
	return work_t <= 0.0

# jeda singkat supaya layar sempat digambar; murah kalau jatah masih ada
func work_yield() -> void:
	if work_full() or boot_heavy:
		await get_tree().process_frame
		work_begin()

# i: 0 = kiri, 1 = kanan. p: 0 = spion di atas, 1 = di bawah
func spion_p(i: int) -> float:
	var akhir := 1.0 if jalu_bawah else 0.0
	if spion_t < 0.0: return akhir
	var w := spion_t-i*LAMA_SPION
	return lerpf(1.0-akhir,akhir,tarikan(w))

# tarik beneran: tertahan dulu (bergetar), lepas menyentak, mentok, lalu goyang mereda
func tarikan(w: float) -> float:
	if w < 0.55: return 0.0
	if w < 0.85: return 0.09*smoothstep(0.55,0.85,w)+0.008*sin(w*75.0)
	if w < 1.02: return lerpf(0.09+0.008*sin(0.85*75.0),1.0,pow((w-0.85)/0.17,2.0))
	return 1.0-0.11*sin((w-1.02)*26.0)*exp(-(w-1.02)*8.0)

func spion_tenaga(i: int) -> float:  # 0..1 seberapa keras tangan menarik
	if spion_t < 0.0: return 0.0
	var w := spion_t-i*LAMA_SPION
	return smoothstep(0.5,0.85,w)*(1.0-smoothstep(0.98,1.25,w))

func spion_raih(i: int) -> float:  # 0 = tangan di stang, 1 = memegang spion
	if spion_t < 0.0: return 0.0
	var w := spion_t-i*LAMA_SPION
	return smoothstep(0.0,0.45,w)-smoothstep(1.3,LAMA_SPION,w)
