extends Node3D
# Animasi naik/turun motor. game.naik: 0 = berdiri di samping, 1 = duduk. Anak dari body motor.
var game
var paha: MeshInstance3D; var betis: MeshInstance3D; var sepatu: MeshInstance3D
var tangan_asal := Vector3.INF
var _s_lalu := 0.0

func _ready() -> void:
	paha = _bagian(_tabung(0.085,0.07), Color("34496b"))
	betis = _bagian(_tabung(0.065,0.05), Color("34496b"))
	var k := BoxMesh.new(); k.size = Vector3(0.11,0.09,0.24)
	sepatu = _bagian(k, Color("2a1a10"))
	visible = false

func _tabung(bawah: float, atas: float) -> CylinderMesh:
	var m := CylinderMesh.new(); m.bottom_radius = bawah; m.top_radius = atas; m.height = 1.0; m.radial_segments = 12
	return m

func _bagian(m: Mesh, warna: Color) -> MeshInstance3D:
	var s := StandardMaterial3D.new(); s.albedo_color = warna; s.roughness = 0.9
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = s; add_child(i)
	return i

func _ruas(i: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b-a
	i.transform = Transform3D(Basis(Quaternion(Vector3.UP,d.normalized()))*Basis.from_scale(Vector3(1,d.length(),1)),(a+b)*0.5)

func terapkan() -> void:
	var tangan: Node3D = game.parts["tangan"]
	if tangan_asal == Vector3.INF: tangan_asal = tangan.position
	if game.naik_arah == 0:
		visible = false; tangan.position = tangan_asal; game.ped.rotation.z = 0.0; game.parts["pengendara"].naik_s = -1.0
		return
	var s: float = game.naik
	var sisi: float = game.naik_sisi
	if _s_lalu < 0.88 and s >= 0.88: game.susp_rv -= 0.25  # jok dan suspensi ambles saat diduduki
	_s_lalu = s
	var orang_pertama: bool = game.cam_mode == 1
	# tangan meraih stang di akhir naik, melepas di awal turun
	tangan.visible = orang_pertama and s > 0.55
	tangan.position = tangan_asal+Vector3(0,-0.25,-0.2)*(1.0-smoothstep(0.55,1.0,s))
	# orang ketiga: ped berjalan ke samping motor, lalu pose naik diambil alih pengendara
	var pg = game.parts["pengendara"]
	var pakai: bool = not orang_pertama and s > 0.25 and s < 0.999
	game.parts["rider"].visible = not orang_pertama and s > 0.25
	pg.naik_s = s if pakai else -1.0; pg.sisi = sisi
	# kaki diayun melewati jok (hanya terlihat di orang pertama)
	visible = orang_pertama and s > 0.3 and s < 0.95
	var k := smoothstep(0.3,0.95,s)
	var a := Vector3(0.45*sisi,0.1,0.0); var t := Vector3(0.0,1.3,-0.1); var b := Vector3(-0.24*sisi,0.3,0.3)
	var kaki := a.lerp(t,k).lerp(t.lerp(b,k),k)
	var pinggul := Vector3(lerpf(0.45*sisi,-0.08*sisi,k),0.9,-0.12)
	var lutut := (pinggul+kaki)*0.5+Vector3(0,0.16,0.2)
	_ruas(paha,pinggul,lutut); _ruas(betis,lutut,kaki)
	sepatu.position = kaki+Vector3(0,-0.02,0.05)
	var ped: Node3D = game.ped
	ped.visible = not orang_pertama and s <= 0.25
	var maju := smoothstep(0.0,0.25,s)
	ped.position = game.naik_dari.lerp(game.titik_samping(0.62),maju)
	ped.rotation.y = lerp_angle(game.pyaw,game.yaw,maju); ped.rotation.z = 0.0
