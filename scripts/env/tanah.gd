# Texture splatting tanah: rumput, tanah, batu, pasir dicampur dari warna titik dan kemiringan.
# Empat tekstur dikemas dalam satu gambar RGBA (data/splat.bin, dibuat tools/splat.py).
const CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D splat : filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_a : filter_linear_mipmap_anisotropic, repeat_enable;  // rumput, tanah
uniform sampler2D normal_b : filter_linear_mipmap_anisotropic, repeat_enable;  // batu, pasir
uniform float kuat_normal = 1.0;
uniform float basah = 0.0;
varying vec3 dunia;
varying vec3 tegak;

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
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec4 halus = texture(splat, dunia.xz*0.22);
	vec4 luas = texture(splat, dunia.xz*0.013);
	float curam = 1.0 - clamp(normalize(tegak).y, 0.0, 1.0);

	float coklat = smoothstep(-0.02, 0.07, c.r - c.g);
	float tanah = max(coklat, smoothstep(0.06, 0.17, curam + (luas.g - 0.5)*0.14));
	float batu = smoothstep(0.17, 0.33, curam + (luas.b - 0.5)*0.18);
	float pasir = coklat*smoothstep(0.58, 0.72, c.r);
	// turunan dihitung di luar cabang supaya mipmap tetap benar
	vec3 px = dFdx(dunia); vec3 py = dFdy(dunia);
	vec2 uvt = vec2(dunia.y*1.6, dunia.x + dunia.z)*0.06;
	vec2 tx = dFdx(uvt); vec2 ty = dFdy(uvt);
	float tebing = 0.5;
	if (batu > 0.001) tebing = textureGrad(splat, uvt, tx, ty).b;
	// tinggi tiap lapisan ikut menentukan batasnya: kerikil muncul di sela rumput, tidak memudar rata
	tanah = clamp((tanah - 0.5)*2.2 + 0.5 + (halus.g - halus.r)*0.6*step(0.001, tanah), 0.0, 1.0);

	vec3 warna = mix(c, vec3(0.45, 0.34, 0.22), tanah*(1.0 - coklat)*0.65);
	float lapis = smoothstep(-0.3, 0.6, sin(dunia.y*0.9 + luas.b*7.0));  // lapisan batuan
	warna = mix(warna, mix(vec3(0.38, 0.35, 0.31), vec3(0.50, 0.43, 0.33), lapis), batu*(1.0 - pasir)*0.7);
	warna *= mix(vec3(1.0), vec3(0.87, 0.96, 0.87), smoothstep(0.46, 0.22, luas.g)*(1.0 - tanah)*(1.0 - batu));
	// low poly: petak segitiga dunia, tiap petak satu rona dan satu kemiringan
	vec2 petak = vec2(dunia.x + dunia.z*0.5774, dunia.z*1.1547)*0.45;
	vec2 sel = floor(petak) + step(1.0, fract(petak).x + fract(petak).y)*0.37;
	float h1 = fract(sin(dot(sel, vec2(127.1, 311.7)))*43758.5453);
	float h2 = fract(sin(dot(sel, vec2(269.5, 183.3)))*43758.5453);
	float segi = 1.0 - smoothstep(70.0, 180.0, distance(dunia, CAMERA_POSITION_WORLD));
	warna *= 0.82*(1.0 + (h1 - 0.5)*0.26*segi)*(0.88 + luas.r*0.24);
	warna = mix(warna, warna*vec3(1.08, 1.04, 0.86), smoothstep(0.55, 0.8, luas.a)*(1.0 - tanah));
	warna *= mix(1.0, 0.73, basah);

	// peta normal: kemiringan tiap lapisan diubah ke arah dunia, jadi tidak perlu tangent di mesh
	vec3 n = normalize(tegak);
	float jarak = distance(dunia, CAMERA_POSITION_WORLD);
	// bidang bersegi hanya di batuan; rumput, bahu dan sekitar jalan tetap halus
	vec3 segi_batu = normalize(cross(px, py));
	if (dot(segi_batu, n) < 0.0) segi_batu = -segi_batu;
	n = normalize(mix(n, segi_batu, batu*(1.0 - pasir)*0.75*(1.0 - smoothstep(150.0, 350.0, jarak))));
	n = normalize(n + vec3(h1 - 0.5, 0.0, h2 - 0.5)*0.3*segi*mix(1.0, 0.4, basah));
	NORMAL = normalize((VIEW_MATRIX*vec4(n, 0.0)).xyz);

	if (!OUTPUT_IS_SRGB) warna = pow(warna, vec3(2.2));
	ALBEDO = warna;
	ROUGHNESS = mix(0.95, mix(0.3, 0.9, smoothstep(0.4, 0.6, luas.g)), basah);
	SPECULAR = 0.2 + 0.3*basah;
}
"""

static func texture(data: PackedByteArray) -> ImageTexture:
	var img := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	var data := FileAccess.get_file_as_bytes("res://data/splat.bin")
	var normal := FileAccess.get_file_as_bytes("res://data/splat_n.bin")
	if data.size() != 256*256*4 or normal.size() != 256*256*8:
		push_error("data/splat.bin atau data/splat_n.bin hilang atau rusak")
		return m
	m.set_shader_parameter("splat", texture(data))
	m.set_shader_parameter("normal_a", texture(normal.slice(0, 256*256*4)))
	m.set_shader_parameter("normal_b", texture(normal.slice(256*256*4)))
	return m
