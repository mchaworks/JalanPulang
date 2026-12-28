extends CanvasLayer
# Color grading: LUT 1D per suasana + vignette, grain, dan bar sinema (mode foto).
var game
# warna keluaran untuk masukan 0, 25, 50, 75, 100 persen
const SIANG := ["05080b","3a4043","82807c","c6c0b4","fcf8ee"]   # bayangan sejuk, sorot hangat
const EMAS := ["0d0912","403a46","8c7d6e","d4bd9c","fff0d2"]    # ungu di bayangan, emas di sorot
const MALAM := ["03060f","303a50","707c94","b0bed4","ebf2ff"]
const MENDUNG := ["0a0d0f","3e4448","7c8284","b8bebe","f0f3f2"]
var gradien := Gradient.new(); var lut := GradientTexture1D.new()
var mat := ShaderMaterial.new(); var kunci := Vector3(-1,-1,-1)

func _ready() -> void:
	layer = -1  # di atas 3D, di bawah HUD
	gradien.offsets = PackedFloat32Array([0.0,0.25,0.5,0.75,1.0])
	gradien.colors = PackedColorArray(SIANG.map(func(c): return Color(c)))
	lut.gradient = gradien; lut.width = 256
	game.env.adjustment_color_correction = lut
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float bar = 0.0; void fragment(){ vec2 d = UV-0.5; float v = smoothstep(0.34,0.76,length(d*vec2(1.0,0.85)))*0.36; float n = fract(sin(dot(FRAGCOORD.xy+fract(TIME)*91.0,vec2(12.9898,78.233)))*43758.5453)-0.5; float g = abs(n)*0.04; float a = 1.0-(1.0-v)*(1.0-g); vec3 c = vec3(step(0.0,n))*g/max(a,0.0001); COLOR = mix(vec4(c,a),vec4(0.0,0.0,0.0,1.0),step(0.5-bar,abs(d.y))); }"
	mat.shader = sh
	var r := ColorRect.new(); r.material = mat; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r); r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func atur(emas: float, malam: float, murung: float) -> void:
	var k := Vector3(snappedf(emas,0.04),snappedf(malam,0.04),snappedf(murung,0.04))
	if k == kunci: return
	kunci = k
	var w := PackedColorArray()
	for i in 5:
		w.append(Color(SIANG[i]).lerp(Color(EMAS[i]),k.x).lerp(Color(MENDUNG[i]),k.z).lerp(Color(MALAM[i]),k.y))
	gradien.colors = w
	game.env.adjustment_saturation = lerpf(lerpf(lerpf(1.08,1.14,k.x),0.9,k.z),0.88,k.y)
	game.env.adjustment_contrast = lerpf(1.05,1.02,k.z)

func _process(_dt: float) -> void:
	mat.set_shader_parameter("bar",0.1 if game.photo else 0.0)
