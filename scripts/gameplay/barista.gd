class_name Barista
extends Node2D
## Бармен за стойкой: объёмная модель (character_model.gd, id "barista").
## Начало координат узла — пояс: стойка (counter.png) закрывает всё ниже.
## Каждая реплика идёт со своим «действием» — жестом модели, движением тела и значком
## эмоции над головой (искры, сердечко, «!!», «…», капля), под смысл фразы.
## Над стойкой идёт пар, пока он варит. Ходит вдоль стойки на «пружине».

const MODEL := preload("res://scripts/gameplay/character_model.gd")
## Рост модели в пикселях (ноги ниже стойки)
const MODEL_HEIGHT := 455.0
## Модель сдвинута вниз так, чтобы пояс пришёлся на начало координат узла
const MODEL_FEET_Y := 238.0
## Макушка над поясом (для облачка реплики и значков)
const HEAD_ABOVE_WAIST := MODEL_HEIGHT - MODEL_FEET_Y
const WAIST_Y := 566.0
## Время «доводки» до цели: меньше — резче, больше — плавнее
const SMOOTH_TIME := 0.2
## Реплики «от скуки» и действие к каждой
const IDLE_PHRASES := [
	["Люблю эту работу", "heart"],
	["Пахнет свежим кофе", "smell"],
	["Кто следующий?", "point"],
	["Сегодня отличный день", "wave"],
	["Зёрна — свежайшие!", "thumbs"],
	["Так, что у нас по заказам…", "think"],
]
## Значок эмоции над головой для каждого действия
const EMOTES := {
	"wave": "sparkle", "thumbs": "sparkle", "cheer": "sparkle", "serve": "sparkle",
	"oops": "excl", "sad": "drop", "think": "dots", "busy": "dots",
	"heart": "heart", "smell": "heart", "point": "excl", "nod": "",
}

var _model := MODEL.new()
var _bubble_node := Node2D.new()
var _steam := CPUParticles2D.new()
var _target_x := 350.0
var _vel_x := 0.0
var _lean := 0.0
var _t := 0.0
var _work_left := 0.0
var _happy_left := 0.0
var _say := ""
var _say_left := 0.0
var _say_in := 0.0
var _act := ""
var _act_left := 0.0
var _act_t := 0.0
var _emote := ""
var _emote_a := 0.0
var _idle_timer := 10.0
var _pulse := 0.0
var _hop := 0.0

func _ready() -> void:
	add_child(_model)
	_model.build("barista", MODEL_HEIGHT)
	_model.position.y = MODEL_FEET_Y
	_setup_steam()
	_bubble_node.z_index = 4  # реплика и значки поверх вечернего затемнения и гостей
	_bubble_node.draw.connect(_draw_bubble)
	add_child(_bubble_node)
	position.y = WAIST_Y
	_target_x = position.x
	SignalBus.barista_say.connect(say)

## Пар над стойкой, пока бариста варит. z_index выше гостей — пар виден над их головами.
func _setup_steam() -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var soft := GradientTexture2D.new()
	soft.gradient = g
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	_steam.texture = soft
	_steam.color_ramp = fade
	_steam.emitting = false
	_steam.amount = 14
	_steam.lifetime = 1.2
	_steam.direction = Vector2(0, -1)
	_steam.spread = 18.0
	_steam.gravity = Vector2(0, -25)
	_steam.initial_velocity_min = 25.0
	_steam.initial_velocity_max = 45.0
	_steam.scale_amount_min = 0.18
	_steam.scale_amount_max = 0.36
	_steam.position = Vector2(48, -4)
	_steam.z_index = 5
	add_child(_steam)

func move_to_x(x: float) -> void:
	_target_x = clampf(x, 150.0, 650.0)

func work(duration: float) -> void:
	_work_left = maxf(_work_left, duration)

func stop_work() -> void:
	_work_left = 0.0

func celebrate() -> void:
	_happy_left = 0.9
	_hop = 1.0

## Небольшая «пульсация» на каждый верный тап.
func tap_pulse() -> void:
	_pulse = 1.0

## Реплика в облачке. anim — действие под смысл фразы (см. EMOTES).
func say(text: String, seconds: float = 2.2, anim: String = "") -> void:
	if _say_left <= 0.0:
		_say_in = 0.0          # новое облачко выскакивает с нуля
	elif text != _say:
		_say_in = minf(_say_in, 0.6)  # смена реплики — лёгкий «подскок»
	_say = text
	_say_left = seconds
	_idle_timer = randf_range(14.0, 24.0)
	if EMOTES.has(anim):
		_act = anim
		_act_t = 0.0
		# грусть держится всю реплику, остальные действия — коротко
		_act_left = seconds if anim == "sad" else clampf(seconds * 0.8, 0.8, 1.8)
		_emote = EMOTES[anim]

func _process(delta: float) -> void:
	_t += delta
	var old_x := position.x
	var sd := Motion.smooth_damp(position.x, _target_x, _vel_x, SMOOTH_TIME, delta)
	position.x = sd.x
	_vel_x = sd.y
	var speed_k := smoothstep(12.0, 175.0, absf(_vel_x))
	_lean = lerpf(_lean, clampf(_vel_x / 900.0, -1.0, 1.0), Motion.follow(12.0, delta))

	_work_left = maxf(0.0, _work_left - delta)
	_happy_left = maxf(0.0, _happy_left - delta)
	_say_left = maxf(0.0, _say_left - delta)
	_act_left = maxf(0.0, _act_left - delta)
	_act_t += delta
	_say_in = move_toward(_say_in, 1.0, delta * 4.0)
	_pulse = move_toward(_pulse, 0.0, delta * 6.0)
	_hop = move_toward(_hop, 0.0, delta * 2.6)
	_emote_a = move_toward(_emote_a, 1.0 if (_act_left > 0.0 and _emote != "") else 0.0, delta * 5.0)
	_idle_timer -= delta
	if _idle_timer <= 0.0:
		_idle_timer = randf_range(14.0, 24.0)
		if _say_left <= 0.0:
			var ph: Array = IDLE_PHRASES.pick_random()
			say(ph[0], 2.6, ph[1])
	_steam.emitting = _work_left > 0.0 and GameManager.effects

	# движение тела под действие
	var act_y := 0.0     # вверх (+) / вниз (−)
	var act_rot := 0.0
	var act_sq := 0.0    # приплюснуть (+) / вытянуть (−)
	if _act_left > 0.0:
		var fade := clampf(_act_left / 0.3, 0.0, 1.0)  # плавный выход из действия
		var at := _act_t
		match _act:
			"wave":
				# приветливо покачивается из стороны в сторону
				act_rot = sin(at * 9.0) * 0.045
				act_y = absf(sin(at * 9.0)) * 3.0
			"thumbs", "nod":
				# два кивка: короткое «приседание» вниз-вверх
				act_sq = maxf(0.0, sin(at * 14.0)) * 0.05 * clampf(1.0 - at / 0.9, 0.0, 1.0)
				act_y = -maxf(0.0, sin(at * 14.0)) * 4.0 * clampf(1.0 - at / 0.9, 0.0, 1.0)
			"cheer", "serve":
				# два радостных прыжка
				var h := fmod(at * 2.6, 1.0)
				var air := sin(h * PI) if at < 0.77 else 0.0
				act_y = air * 18.0
				act_sq = (0.06 if h < 0.15 and at < 0.77 else 0.0) - air * 0.04
			"oops":
				# вздрагивает и мотает головой, тряска затухает
				act_rot = sin(at * 38.0) * 0.06 * exp(-at * 3.0)
				act_y = exp(-at * 8.0) * 10.0
			"sad":
				# оседает и медленно покачивается
				act_y = -minf(1.0, at * 2.0) * 12.0
				act_rot = sin(at * 2.2) * 0.025
				act_sq = minf(1.0, at * 2.0) * 0.035
			"point":
				act_rot = minf(1.0, at * 6.0) * 0.06
			"heart":
				act_rot = sin(at * 5.0) * 0.04
				act_y = absf(sin(at * 5.0)) * 3.0
			"smell":
				# глубокий вдох: приподнимается и откидывается назад
				var k := minf(1.0, at * 1.6)
				act_y = k * 7.0
				act_rot = -k * 0.035
				act_sq = -k * 0.03
			"think":
				act_rot = sin(at * 1.8) * 0.025 + 0.02
			"busy":
				act_rot = sin(at * 26.0) * 0.03
				act_y = absf(sin(at * 13.0)) * 3.0
		act_y *= fade
		act_rot *= fade
		act_sq *= fade

	# прыжок при выдаче: вытягивается в полёте, приседает в начале и при приземлении
	var hk := 1.0 - _hop
	var air2 := sin(hk * PI) if _hop > 0.0 else 0.0
	var land := (1.0 - air2) * (1.0 if _hop > 0.0 else 0.0)
	position.y = WAIST_Y - air2 * 20.0 - act_y
	rotation = _lean * 0.055 + act_rot
	var breathe := sin(_t * 2.5) * 0.006
	var sq := land * 0.04 - air2 * 0.04 + act_sq
	scale = Vector2(1.0 + _pulse * 0.02 + sq, 1.0 + breathe + _pulse * 0.04 - sq)
	var direction := signf(_vel_x) * PI * 0.5
	_model.aim(lerpf(0.12, direction, speed_k), delta)
	var gesture := _act if _act_left > 0.0 else ""
	var amount := minf(smoothstep(0.0, 0.2, _act_t), smoothstep(0.0, 0.3, _act_left))
	if _happy_left > 0.0:
		gesture = "cheer"
		amount = smoothstep(0.0, 0.25, _happy_left)
	elif _work_left > 0.0 and gesture != "serve":
		gesture = "work"
		amount = smoothstep(0.0, 0.17, _work_left)
	var mood := 0.65 if _happy_left > 0.0 or gesture in ["wave", "heart", "serve"] else 0.0
	# грустная реплика («Мы закрываемся…») — и лицо грустное
	_model.sad = move_toward(_model.sad, 1.0 if gesture == "sad" else 0.0, delta * 4.0)
	_model.pose(delta, absf(position.x - old_x) * MODEL.MODEL_HEIGHT / MODEL_HEIGHT, speed_k, mood, gesture, amount)
	# облачко реплики не наклоняется и не сжимается вместе с барменом
	_bubble_node.rotation = -rotation
	_bubble_node.scale = Vector2(1.0 / scale.x, 1.0 / scale.y)
	_bubble_node.queue_redraw()

func _draw_bubble() -> void:
	var head_y := -HEAD_ABOVE_WAIST
	# значок эмоции у головы
	if _emote_a > 0.01 and _emote != "":
		Emote.draw(_bubble_node, _emote, Vector2(58, head_y + 34 + sin(_t * 4.0) * 3.0),
			Motion.back_out(_emote_a), _emote_a, _t)
	if _say_left <= 0.0 or _say == "":
		return
	var a := clampf(_say_left / 0.35, 0.0, 1.0)
	var fs := 22
	var font: Font = UiStyle.FONT
	var sz := font.get_string_size(_say, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var w := sz.x + 36.0
	# точка «хвостика» облачка — от неё облачко вырастает
	var tail := Vector2(0, head_y - 10.0 + sin(_t * 3.0) * 2.0)
	var s := Motion.back_out(_say_in, 2.4) * (0.9 + 0.1 * a)
	# облачко не уходит за края экрана: сдвигаем его, хвостик остаётся над головой
	var gx := global_position.x
	var shift := clampf(0.0, 10.0 - (gx - w * 0.5), 710.0 - (gx + w * 0.5))
	_bubble_node.draw_set_transform(tail, 0.0, Vector2(s, s))
	var sb := UiStyle.chalk(Color("#e8b94a"))
	sb.bg_color.a = a * 0.95
	sb.border_color.a = a
	_bubble_node.draw_style_box(sb, Rect2(-w * 0.5 + shift, -60, w, 46))
	_bubble_node.draw_colored_polygon(PackedVector2Array([Vector2(-9, -14), Vector2(9, -14), Vector2(0, 0)]), Color(0.91, 0.73, 0.29, a))
	_bubble_node.draw_string(font, Vector2(-w * 0.5 + shift, -28), _say, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(0.96, 0.94, 0.9, a))
	_bubble_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
