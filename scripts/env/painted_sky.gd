# Langit lukisan: gradasi + awan kumulus tiga warna (terang, tengah, bayangan).
# Tanpa TIME, supaya pantulan langit tidak dihitung ulang tiap frame.
extends ShaderMaterial

const CODE := """
shader_type sky;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 lit : source_color;
uniform vec3 mid : source_color;
uniform vec3 shade : source_color;
uniform float opacity = 1.0;
uniform sampler2D clouds : filter_linear, repeat_enable;

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon, top, pow(clamp(up/0.6, 0.0, 1.0), 0.65));
	float sun = 0.0;
	vec3 sun_col = vec3(0.0);
	if (LIGHT0_ENABLED) {
		sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		sun_col = LIGHT0_COLOR*min(LIGHT0_ENERGY, 1.0)*opacity;
	}
	col += sun_col*(pow(sun, 8.0)*0.16 + pow(sun, 90.0)*0.3);
	col += sun_col*pow(1.0 - up, 6.0)*sun*sun*sun*0.22; // pendar cakrawala di sisi matahari
	float el = asin(up)/radians(50.0);
	if (EYEDIR.y > 0.0 && el < 1.0) {
		vec4 c = textureLod(clouds, vec2(atan(EYEDIR.x, -EYEDIR.z)/TAU + 0.5, 1.0 - el), 0.0);
		vec3 cc = c.r < 0.5 ? mix(shade, mid, c.r*2.0) : mix(mid, lit, c.r*2.0 - 1.0);
		cc = mix(cc, horizon, (1.0 - smoothstep(0.0, 0.3, el))*0.45);
		cc += sun_col*pow(sun, 6.0)*0.18;
		col = mix(col, cc, c.a*opacity);
	}
	col += sun_col*smoothstep(0.9993, 0.9997, sun);
	COLOR = col;
}
"""

var sky_top_color := Color.BLACK:
	set(v):
		sky_top_color = v
		set_shader_parameter("top",v)
var sky_horizon_color := Color.BLACK:
	set(v):
		sky_horizon_color = v
		set_shader_parameter("horizon",v)

func _init() -> void:
	var sh := Shader.new()
	sh.code = CODE
	shader = sh
	set_shader_parameter("clouds",load("res://scripts/env/awan.png"))

func paint_clouds(lit: Color, mid: Color, shade: Color, opacity: float) -> void:
	set_shader_parameter("lit",lit)
	set_shader_parameter("mid",mid)
	set_shader_parameter("shade",shade)
	set_shader_parameter("opacity",opacity)
