extends CanvasLayer
## Яркость, контрастность и насыщенность всего экрана (вкладка «Графика»).
## Включается, только когда настройки отличаются от обычных, — чтобы не нагружать
## слабые устройства лишним проходом.

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float brightness = 1.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	c *= brightness;
	c = (c - 0.5) * contrast + 0.5;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
"""

var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_rect.material = _mat
	_rect.position = Vector2(-50, -50)
	_rect.size = Vector2(820, 1380)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	SignalBus.options_changed.connect(_apply)
	_apply()

func _apply() -> void:
	var b := GameManager.brightness
	var c := GameManager.contrast
	var s := GameManager.saturation
	_mat.set_shader_parameter("brightness", b)
	_mat.set_shader_parameter("contrast", c)
	_mat.set_shader_parameter("saturation", s)
	visible = not (is_equal_approx(b, 1.0) and is_equal_approx(c, 1.0) and is_equal_approx(s, 1.0))
