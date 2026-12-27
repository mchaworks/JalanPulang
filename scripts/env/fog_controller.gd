extends RefCounted
# Satu-satunya pemilik env.fog_*. Script lain tidak boleh menulis kabut langsung.

const MAX_CLEAR := 0.013  # jalan 40 m di depan tetap jelas
var env: Environment

func _init(target: Environment) -> void:
	env = target
	env.fog_enabled = true

# base: kabut suasana jam; mist: kabut pagi 0..1; cover/rain/fog: campuran cuaca 0..1
func density(base: float, mist: float, cover: float, rain: float, fog: float, extra: float) -> void:
	var d := base+0.0035*mist+cover*0.0015+rain*0.0035+extra
	env.fog_density = lerpf(d,maxf(d,MAX_CLEAR),fog)
	# langit ikut tertutup saat kabut/hujan, supaya cakrawala menyatu dengan lanskap
	env.fog_sky_affect = clampf(fog*0.85+rain*0.35,0.0,0.9)

# pendar matahari pada kabut bawaan
func matahari(v: float) -> void:
	env.fog_sun_scatter = v

func tint(horizon: Color) -> void:
	env.fog_light_color = horizon

# gunung memakai shader sendiri (fog_disabled), jadi kabutnya dihitung dari sini juga
static func mountain_thick(fog: float, rain: float) -> float:
	return maxf(fog*0.9,rain*0.5)
