# Texture splatting tanah: rumput, tanah, batu, pasir dicampur dari warna titik dan kemiringan.
# Empat tekstur dikemas dalam satu gambar RGBA (data/splat.bin, dibuat tools/splat.py).
const CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform float basah = 0.0;
varying vec3 dunia;
varying vec3 tegak;
varying flat vec3 rata;  // satu warna per segitiga

// geometry clipmap (scripts/env/klipmap.gd)
uniform bool klipmap = false;
uniform sampler2D peta_tinggi : filter_nearest, repeat_disable;
uniform sampler2D peta_warna : filter_nearest, repeat_disable;
uniform vec3 mata;

float ambil(ivec2 p, int k) {  // k = lebar petak dalam satuan 7,5 m
	p = clamp(p, ivec2(0), ivec2(360, 480));
	if (texelFetch(peta_warna, p, 0).a < 0.5) return -60.0;
	vec3 t = texelFetch(peta_tinggi, p, 0).rgb;
	return k < 2 ? t.r : (k < 4 ? t.g : t.b);
}

// di tepi data, titik kosong (-60) tidak boleh ikut menghitung tinggi atau arah cahaya
float tepi(ivec2 p, int k, float ganti) {
	float h = ambil(p, k);
	return h < -59.0 ? ganti : h;
}

vec3 normal_peta(ivec2 p, int d) {
	float c = ambil(p, 1);
	return normalize(vec3(tepi(p - ivec2(d, 0), 1, c) - tepi(p + ivec2(d, 0), 1, c), float(d)*15.0,
		tepi(p - ivec2(0, d), 1, c) - tepi(p + ivec2(0, d), 1, c)));
}

vec4 warna_titik(ivec2 p) {
	return texelFetch(peta_warna, clamp(p, ivec2(0), ivec2(360, 480)), 0);
}

void vertex() {
	if (klipmap) {
		float s = MODEL_MATRIX[0].x;
		int k = int(s/7.5 + 0.5);
		vec2 asal = MODEL_MATRIX[3].xz;
		vec2 xz = asal + VERTEX.xz*s;
		ivec2 p = ivec2(floor((xz + 1350.0)/7.5 + 0.5));
		// menjelang tepi cincin, titik ganjil turun ke garis petak yang lebih kasar: tanpa celah, tanpa loncatan
		vec2 beda = abs(xz - mata.xz);
		float jauh = 32.0*s - 60.0;
		float alih = k < 16 ? clamp((max(beda.x, beda.y) - jauh*0.75)/(jauh*0.25), 0.0, 1.0) : 0.0;
		ivec2 ganjil = ivec2(mod(floor(vec2(p)/float(k)), 2.0))*k;
		ivec2 geser = (ganjil.x > 0 && ganjil.y > 0) ? ivec2(k, -k) : ganjil;  // ikut arah diagonal
		float dasar = ambil(p, k);
		float y = mix(dasar, 0.5*(tepi(p + geser, 2*k, dasar) + tepi(p - geser, 2*k, dasar)), alih);
		tegak = normalize(mix(normal_peta(p, max(1, k/2)), normal_peta(p, k), alih));
		COLOR = mix(warna_titik(p), 0.5*(warna_titik(p + geser) + warna_titik(p - geser)), alih);
		vec2 dalam = clamp(xz, vec2(-1350.0), vec2(1350.0, 2250.0));
		VERTEX = vec3((dalam.x - asal.x)/s, y, (dalam.y - asal.y)/s);
		NORMAL = tegak*vec3(s, 1.0, s);
		dunia = vec3(dalam.x, y, dalam.y);
	} else {
		dunia = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz;
		tegak = normalize(mat3(MODEL_MATRIX)*NORMAL);
	}
	rata = COLOR.rgb;
}

void fragment() {
	// low poly: warna rata dan normal bidang, tanpa noise maupun peta normal
	vec3 warna = rata * 0.82 * mix(1.0, 0.73, basah);
	vec3 n = normalize(cross(dFdx(dunia), dFdy(dunia)));
	if (dot(n, tegak) < 0.0) n = -n;
	NORMAL = normalize((VIEW_MATRIX*vec4(n, 0.0)).xyz);

	if (!OUTPUT_IS_SRGB) warna = pow(warna, vec3(2.2));
	ALBEDO = warna;
	ROUGHNESS = mix(0.95, 0.6, basah);
	SPECULAR = 0.2 + 0.3*basah;
}
"""

static func material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	return m
