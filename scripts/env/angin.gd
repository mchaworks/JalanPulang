# Satu sumber parameter angin untuk pohon dan rumput. Amplitudo tiap tanaman diatur di shadernya.
const ARAH := Vector2(0.8,0.6)
const KUAT := 1.0        # pengali seluruh gerakan
const HEMBUSAN := 0.35   # 0 = rata, makin besar makin terasa gelombang angin
const FREKUENSI := 1.3   # laju gelombang angin
const VARIASI := 0.3     # beda kekuatan antar tanaman

const KODE := """
uniform vec2 angin_arah; uniform float angin_kuat; uniform float angin_hembusan; uniform float angin_frekuensi; uniform float angin_variasi;
vec2 angin(mat4 m, float waktu, float dasar, float ayun, float laju) {
	vec3 p = m[3].xyz;
	float acak = fract(sin(dot(p.xz,vec2(12.9898,78.233)))*43758.5453);
	float g = 1.0-angin_hembusan+angin_hembusan*sin(dot(p.xz,angin_arah)*0.09-waktu*angin_frekuensi);
	vec2 lokal = normalize(vec3(angin_arah.x,0.0,angin_arah.y)*mat3(m)).xz;
	return lokal*angin_kuat*g*(1.0+angin_variasi*(acak-0.5))*(dasar+ayun*sin(waktu*laju+acak*6.2831853));
}
"""

static func pasang(m: ShaderMaterial) -> void:
	m.set_shader_parameter("angin_arah",ARAH.normalized())
	m.set_shader_parameter("angin_kuat",KUAT)
	m.set_shader_parameter("angin_hembusan",HEMBUSAN)
	m.set_shader_parameter("angin_frekuensi",FREKUENSI)
	m.set_shader_parameter("angin_variasi",VARIASI)
