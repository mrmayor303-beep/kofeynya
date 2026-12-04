class_name DayNight
extends Node2D
## Смена времени суток: оттенок сцены, свечение ламп вечером и ночью.
## Полные сутки идут CYCLE секунд; фаза влияет на поток клиентов, выпечку и чаевые.

const CYCLE := 240.0
## Лампы на фоне зала (cafe_hall): три подвесные и настольная у окна — вечером и ночью светятся
const LAMPS := [Vector2(136, 158), Vector2(360, 70), Vector2(574, 156), Vector2(568, 440)]
const KEYS := [
	[0.00, Color("#ffe3c4")],  # утро
	[0.18, Color("#fff6ea")],  # день
	[0.45, Color("#ffffff")],
	[0.62, Color("#ffb98a")],  # вечер
	[0.78, Color("#8f98d0")],  # ночь
	[0.92, Color("#8f98d0")],
	[1.00, Color("#ffe3c4")],
]
const TEXTS := {
	"morning": "Доброе утро! Все хотят эспрессо",
	"day": "Наступил день",
	"evening": "Вечер: гости берут выпечку",
	"night": "Ночь: гостей меньше, чаевые выше",
}
## Реплика бариста при смене времени суток и действие к ней
const PHRASES := {
	"morning": ["Доброе утро!", "wave"],
	"day": ["Рабочий день в разгаре", "thumbs"],
	"evening": ["Вечер — самое уютное время", "heart"],
	"night": ["Ночная смена!", "cheer"],
}

var _tint := ColorRect.new()
var _glows: Array[Sprite2D] = []
var _t := 0.0
var _phase := ""

func _ready() -> void:
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_tint.material = mul
	_tint.size = Vector2(720, 1280)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.z_index = 1  # выше фона и бармена, ниже клиентов
	add_child(_tint)
	var glow := _glow_texture()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for p in LAMPS:
		var s := Sprite2D.new()
		s.texture = glow
		s.position = p
		s.scale = Vector2(1.5, 1.5)
		s.material = add
		s.z_index = 1
		s.modulate.a = 0.0
		add_child(s)
		_glows.append(s)
	# продолжаем сутки с сохранённого места (без смены дня и аренды)
	_t = GameManager.day_time
	_phase = _phase_for(_t)
	GameManager.phase = _phase
	SignalBus.phase_changed.emit(_phase)
	# новая смена — снова утро первого дня
	SignalBus.progress_reset.connect(func() -> void:
		_t = 0.0
		GameManager.day_time = 0.0
		_phase = "morning"
		GameManager.phase = "morning"
		SignalBus.phase_changed.emit("morning"))

func _glow_texture() -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.82, 0.5, 0.9), Color(1.0, 0.7, 0.3, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t

func _sample(t: float) -> Color:
	for i in KEYS.size() - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if t >= a[0] and t <= b[0]:
			var k: float = (t - float(a[0])) / (float(b[0]) - float(a[0]))
			return (a[1] as Color).lerp(b[1], smoothstep(0.0, 1.0, k))
	return Color.WHITE

func _phase_for(t: float) -> String:
	if t < 0.15:
		return "morning"
	if t < 0.5:
		return "day"
	if t < 0.7:
		return "evening"
	return "night"

func _process(delta: float) -> void:
	_t = fposmod(_t + delta / CYCLE, 1.0)
	GameManager.day_time = _t
	# смену освещения можно выключить в настройках (фазы суток при этом идут)
	var c := _sample(_t) if GameManager.day_night else Color.WHITE
	_tint.color = c
	GameManager.scene_tint = c
	var glow := clampf((0.93 - c.get_luminance()) * 3.0, 0.0, 1.0)
	for g in _glows:
		g.modulate.a = glow
	var p := _phase_for(_t)
	if p != _phase:
		_phase = p
		GameManager.set_phase(p)
		SignalBus.toast_requested.emit(TEXTS[p])
		var ph: Array = PHRASES[p]
		SignalBus.barista_say.emit(ph[0], 2.6, ph[1])
