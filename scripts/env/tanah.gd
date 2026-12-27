# Texture splatting tanah: rumput, tanah, batu, pasir dicampur dari warna titik dan kemiringan.
# Empat tekstur dikemas dalam satu gambar RGBA (data/splat.bin, dibuat tools/splat.py).
const CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D splat : filter_linear_mipmap, repeat_enable;
uniform float basah = 0.0;
varying vec3 dunia;
varying vec3 tegak;

void vertex() {
	dunia = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz;
	tegak = normalize(mat3(MODEL_MATRIX)*NORMAL);
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec4 halus = texture(splat, dunia.xz*0.22);
	vec4 luas = texture(splat, dunia.xz*0.013);
	float tebing = texture(splat, vec2(dunia.y*1.6, dunia.x + dunia.z)*0.06).b;
	float curam = 1.0 - clamp(normalize(tegak).y, 0.0, 1.0);

	float coklat = smoothstep(-0.02, 0.07, c.r - c.g);
	float tanah = max(coklat, smoothstep(0.06, 0.17, curam + (luas.g - 0.5)*0.14));
	float batu = smoothstep(0.17, 0.33, curam + (luas.b - 0.5)*0.18);
	float pasir = coklat*smoothstep(0.58, 0.72, c.r);
	// tinggi tiap lapisan ikut menentukan batasnya: kerikil muncul di sela rumput, tidak memudar rata
	tanah = clamp((tanah - 0.5)*2.2 + 0.5 + (halus.g - halus.r)*0.6*step(0.001, tanah), 0.0, 1.0);

	vec3 warna = mix(c, vec3(0.45, 0.34, 0.22), tanah*(1.0 - coklat)*0.65);
	warna = mix(warna, vec3(0.44, 0.41, 0.37), batu*(1.0 - pasir)*0.7);
	float butir = mix(halus.r, halus.g, tanah);
	butir = mix(butir, halus.a, pasir);
	butir = mix(butir, tebing, batu);
	warna *= (0.46 + butir*0.72)*(0.82 + luas.r*0.36);
	warna = mix(warna, warna*vec3(1.08, 1.04, 0.86), smoothstep(0.55, 0.8, luas.a)*(1.0 - tanah));
	warna *= mix(1.0, 0.73, basah);

	if (!OUTPUT_IS_SRGB) warna = pow(warna, vec3(2.2));
	ALBEDO = warna;
	ROUGHNESS = mix(0.95, mix(0.3, 0.9, smoothstep(0.4, 0.6, luas.g)), basah);
	SPECULAR = 0.2 + 0.3*basah;
}
"""

static func material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	var data := FileAccess.get_file_as_bytes("res://data/splat.bin")
	if data.size() != 256*256*4:
		push_error("data/splat.bin hilang atau rusak")
		return m
	var img := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	m.set_shader_parameter("splat", ImageTexture.create_from_image(img))
	return m
