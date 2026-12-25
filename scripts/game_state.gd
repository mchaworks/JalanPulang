extends Node3D
const LAKE := Vector2(-170,90)
var pos := Vector3(602,0,0); var yaw := 0.876; var vel := Vector2.ZERO; var vy := 0.0
var lean := 0.0; var steer := 0.0; var pit := 0.0; var pw := 0.0; var rpm := 1200.0; var gear := 1; var shift := 0.0
var foot := true; var fallen := false; var ppos := Vector3(603,0,-1); var pyaw := 0.876
var hud_fade := true; var in_menu := false; var menu_t := 0.0; var cam_mode := 1; var look := Vector2.ZERO; var assist := true; var wet := false
var bike := Node3D.new(); var body: Node3D; var ped: Node3D; var cam := Camera3D.new()
var sun := DirectionalLight3D.new(); var env := Environment.new(); var sky := preload("res://scripts/env/painted_sky.gd").new()
var hud; var grass := {}; var grass_mesh: ArrayMesh; var mates := {}; var tick := 0.0
var grass_r := 3; var grass_n := 20; var terrain_lod := 400.0; var fog_extra := 0.0
var terrain_task := -1; var terrain_data := {}; var water_mat := ShaderMaterial.new(); var ground_mat: StandardMaterial3D; var road_mat: StandardMaterial3D; var grass_mat := ShaderMaterial.new(); var chunk_queue: Array[Vector2i] = []
var throttle := 0.0; var brake_in := 0.0; var susp := 0.0; var susp_v := 0.0; var dive := 0.0
var cam_yaw := 0.0; var cam_pull := 1.0
# setelan kamera dan kontrol (bisa diatur di Pengaturan)
var shake_amt := 1.0; var cam_dist := 4.6; var fov_base := 72.0
var steer_sens := 1.0; var btn_scale := 1.0; var btn_alpha := 1.0; var left_handed := false
# suspensi depan dan belakang: posisi dan kecepatan pegas
var susp_f := 0.0; var susp_r := 0.0; var susp_fv := 0.0; var susp_rv := 0.0
var real_engine := false; var loaded := false; var grass_task := -1; var grass_job := {}; var road_paths: Array = []
var gen_veg := 0.0; var trees := {}; var parts := {}; var engine: AudioStreamGeneratorPlayback; var phase := 0.0; var weather := 0
var net: Node; var players: Node3D; var voice: Node3D; var convoy: Node; var room_ui: CanvasLayer
