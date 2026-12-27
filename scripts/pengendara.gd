extends MeshInstance3D
# Pengendara: tangan menempel di grip (ikut setang), kaki turun saat berhenti,
# merunduk saat ngebut, menahan badan saat ngerem, pergelangan memutar gas.
const K := preload("res://scripts/karakter.gd")
const GRIP := Vector3(0.40,1.02,-0.12)  # relatif node "front"

var tampang := {}
var game  # hanya pemain lokal
var naik_s := -1.0  # >= 0 saat naik/turun
var sisi := 1.0
var tenaga := [0.0,0.0]
var raih := [0.0,0.0]  # tangan kiri/kanan ke spion
var arah := [Vector3.DOWN,Vector3.DOWN]  # dari pusat spion ke ujung yang dipegang
var kaca := [Vector3.ZERO,Vector3.ZERO]  # posisi spion, relatif "front"
var _front: Node3D
var _lalu := Vector3.INF
var _laju := 0.0
var _akselerasi := 0.0
var _kaki := 1.0
var _bungkuk := 0.42
var _gas := 0.0
var _cache := {}

func _ready() -> void:
	_front = get_parent().get_parent().find_child("front",true,false)
	_pasang(0,4,2,0)

func _process(dt: float) -> void:
	var kini := global_position
	var jarak := 0.0 if _lalu == Vector3.INF else Vector2(kini.x-_lalu.x,kini.z-_lalu.z).length()
	_lalu = kini
	if not is_visible_in_tree(): return
	if jarak > 4.0: jarak = 0.0
	var laju := lerpf(_laju,jarak/maxf(dt,0.001),minf(1.0,dt*8.0))
	_akselerasi = lerpf(_akselerasi,(laju-_laju)/maxf(dt,0.001),minf(1.0,dt*6.0))
	_laju = laju
	_kaki = move_toward(_kaki,1.0 if _laju < 0.8 else 0.0,dt*3.0)
	if naik_s >= 0.0:
		var kn := [-1,roundi(naik_s*32),int(sisi)]
		if not _cache.has(kn): _cache[kn] = K.mesh(tampang,K.pose_naik(naik_s,sisi))
		mesh = _cache[kn]
		return
	var rem: bool = game.brake_in > 0.1 if game else _akselerasi < -2.5 and _laju > 0.8
	var sasaran := 0.36 if rem else 0.42+0.12*smoothstep(10.0,22.0,_laju)
	_bungkuk = move_toward(_bungkuk,sasaran,dt*0.5)
	var buka: float = game.throttle if game else clampf(_akselerasi*0.4,0.0,1.0)
	_gas = move_toward(_gas,buka,dt*(5.0 if buka > _gas else 9.0))  # putar cepat, lepas lebih cepat
	var gas: int = -1 if rem else roundi(_gas*6.0)
	var setir := 0.0 if _front == null else _front.rotation.y
	_pasang(roundi(setir/0.035),roundi(_kaki*4),roundi((_bungkuk-0.36)/0.03),gas)

func _pasang(setir: int, kaki: int, bungkuk: int, gas: int) -> void:
	var kunci := [setir,kaki,bungkuk,gas,roundi(raih[0]*24),roundi(raih[1]*24),roundi(tenaga[0]*8),roundi(tenaga[1]*8),int(game.jalu_bawah) if game else 0]
	if not _cache.has(kunci):
		if _cache.size() > 300: _cache.clear()
		var p := K.naik_motor()
		p["bungkuk"] = 0.36+bungkuk*0.03
		var t := kaki/4.0
		p["pinggul"] += Vector3(0.04,-0.03,0)*t
		p["kaki"][0] = p["kaki"][0].lerp(Vector3(0.4,0.12,-0.1),t)  # kaki kiri menapak
		var depan := Transform3D(Basis(Vector3.UP,setir*0.035),Vector3(0,0,0.55))
		p["genggam"] = [depan*GRIP,depan*(GRIP*Vector3(-1,1,1))]
		for k in 2:
			if raih[k] > 0.0:
				var C: Vector3 = depan*kaca[k]
				var tepi: Vector3 = depan.basis*arah[k]
				if raih[k] > 0.85:
					if not p.has("jepit"): p["jepit"] = [Vector3.INF,Vector3.INF]; p["tepi"] = [Vector3.UP,Vector3.UP]
					p["jepit"][k] = C; p["tepi"][k] = tepi
				elif raih[k] > 0.12:  # tangan lepas dari grip, melayang ke spion
					var asal: Vector3 = p["genggam"][k]+Vector3(0,0.025,-0.05)
					var telapak := C+tepi*0.085
					var bahu := Vector3(0.15 if k == 0 else -0.15,1.3,0.0)
					var tuju := telapak+(bahu-telapak).normalized()*0.11
					p["genggam"][k] = Vector3.INF
					p["tangan"][k] = asal.lerp(tuju,smoothstep(0.12,0.85,raih[k]))+Vector3(0,0.05,-0.1)*sin(smoothstep(0.12,0.85,raih[k])*PI)
				p["bungkuk"] += 0.4*raih[k]
				var tg: float = tenaga[k]  # siku dan bahu menarik, badan menahan
				p["bungkuk"] -= 0.07*tg
				p["pinggul"].x -= (0.025 if k == 0 else -0.025)*tg
				p["noleh"] = (0.55 if k == 0 else -0.55)*raih[k]
		p["sumbu"] = depan.basis.x
		p["gas"] = gas
		_cache[kunci] = K.mesh(tampang,p)
	mesh = _cache[kunci]
