# Malam berbintang + aurora: kubah aditif yang mengikuti kamera.
# Terpisah dari shader langit, supaya TIME tidak memicu hitung ulang pantulan.
extends MeshInstance3D

const CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_front, fog_disabled, depth_draw_never, shadows_disabled;
uniform float kuat = 0.0;
varying vec3 arah;

void vertex() { arah = VERTEX; }

float acak(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7)))*43758.5453); }

float bintang(vec3 d, float skala, float ambang) {
	vec3 p = d*skala;
	float h = acak(floor(p));
	if (h < ambang) return 0.0;
	float terang = (h - ambang)/(1.0 - ambang);
	float kelip = 0.75 + 0.25*sin(TIME*(1.0 + terang*2.0) + h*600.0);
	return smoothstep(0.42, 0.08, length(fract(p) - 0.5))*(0.35 + terang)*kelip;
}

void fragment() {
	vec3 d = normalize(arah);
	float atas = smoothstep(0.02, 0.22, d.y);
	// bintang dan pita bima sakti
	float pita = exp(-pow(dot(d, normalize(vec3(0.7, 0.35, 0.62)))*4.5, 2.0));
	float s = bintang(d, 170.0, 0.985) + bintang(d, 70.0, 0.993)*1.3 + bintang(d, 260.0, 0.975)*pita*0.7;
	vec3 c = vec3(0.85, 0.9, 1.0)*s + vec3(0.09, 0.08, 0.14)*pita*(0.7 + 0.3*sin(d.x*23.0)*sin(d.z*31.0 + d.y*17.0));
	// aurora: tiga tirai bergelombang dengan garis-garis sinar
	float x = atan(d.x, -d.z);
	float sisi = 0.35 + 0.65*smoothstep(-0.5, 0.8, -d.z);
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float alas = 0.16 + k*0.11 + 0.06*sin(x*3.0 + TIME*0.12 + k*2.1) + 0.03*sin(x*7.0 - TIME*0.21 + k);
		float t = d.y - alas;
		float tirai = smoothstep(-0.012, 0.02, t)*exp(-max(t, 0.0)*(8.0 + k*2.0));
		float sinar = 0.6 + 0.4*sin(x*60.0 + sin(x*13.0 + TIME*0.35)*3.0 + k*4.0);
		float denyut = 0.65 + 0.35*sin(x*2.0 - TIME*0.17 + k*1.7);
		vec3 warna = mix(vec3(0.1, 0.95, 0.5), vec3(0.45, 0.2, 0.85), smoothstep(0.03, 0.22, t));
		c += warna*tirai*sinar*denyut*sisi*(0.55 - k*0.12);
	}
	c *= atas*kuat;
	if (!OUTPUT_IS_SRGB) c = pow(c, vec3(2.2));
	ALBEDO = c;
}
"""

var game
var _kuat := 0.0
var _mat := ShaderMaterial.new()

func _ready() -> void:
	var sh := Shader.new(); sh.code = CODE; _mat.shader = sh
	var bola := SphereMesh.new(); bola.radius = 1000.0; bola.height = 2000.0
	bola.radial_segments = 32; bola.rings = 16
	mesh = bola; material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ignore_occlusion_culling = true
	visible = false

func _process(dt: float) -> void:
	_kuat = move_toward(_kuat, game.malam_kuat, dt*0.5)
	visible = _kuat > 0.01
	if not visible: return
	global_position = game.cam.global_position
	scale = Vector3.ONE*(game.cam.far*0.9/1000.0)  # tetap di dalam jarak pandang di semua kualitas
	_mat.set_shader_parameter("kuat", _kuat)
