class_name Customer
extends Node2D
## Клиент движется по маршруту в 2D, модель поворачивается вокруг вертикальной оси.
## Начало координат узла совпадает с точкой опоры на полу.

signal arrived
signal patience_out(customer: Customer)

enum State { WALK_IN, WAIT, REACT, LEAVE, EXIT_FADE }

const MODEL := preload("res://scripts/gameplay/character_model.gd")
const ANGRY_CLOUD := preload("res://assets/art/effects/angry_cloud.png")
const HEIGHT := 460.0
const ACCEL := 900.0
const DECEL := 1000.0
const WALK_SPEED := 280.0
const ANGRY_SPEED := 365.0
const REST_ANGLE := 0.24
const FADE_TIME := 0.5
## Как быстро тает терпение, пока собранный заказ ждёт очереди к бариста
const QUEUE_DRAIN := 0.5
## Подсмотрел рецепт (касание по панели заказа) — шаги показываются до конца заказа
var peeked := false

var ctype: CustomerType
var recipe: DrinkRecipe
var slot := -1
## Место, которое клиент ещё занимает, пока радуется или злится перед уходом
var reserved_slot := -1
var max_patience := 15.0
var patience := 15.0
var state := State.WALK_IN
var selected := false
var happy := true
var vip := false
var pastry: PastryData
## Сколько шагов рецепта уже сделано (не теряется при переключении на другого клиента)
var progress := 0
## Заказ собран и ждёт бариста (или уже варится): терпение не убывает
var serving := false
## Сколько сварено (0..1) — золотая полоска в окне заказа
var brew_ratio := 0.0

var _body := Node2D.new()
var _model := MODEL.new()
var _size := 1.0
var _path: Array[Vector2] = []
var _target := Vector2.ZERO
var _max_speed := WALK_SPEED
var _speed := 0.0
var _t := 0.0
var _react_delay := 0.0
var _react_left := 0.0
var _react_total := 1.0
var _greet_left := 0.0
var _mood := 0.0
var _top := -HEIGHT
var _anger := 0.0        # «венка» злости над головой (0 -> 1)
var _joy := 0.0          # искры и сердечко при выдаче заказа
var _pop := 0.0     # сквош при смене эмоции или тапе (1 -> 0)
var _bubble := 0.0  # полное окно заказа (0 -> 1)
var _mini := 0.0    # свёрнутое окно у выбранного клиента (0 -> 1)
var _sel := 0.0     # плавное появление кольца выбора
var _cloud := 0.0   # облачко злости
var _bar := 1.0     # плавная полоска терпения
var _brew_bar := 0.0
var _hit := 0.0     # дрожь окна заказа при ошибке
## Покупка в руках: [напиток (правая рука), выпечка (левая)] и их «появление» (0 -> 1)
var _held: Array[Sprite2D] = []
var _held_base: Array[Vector2] = []
var _hold := 0.0
## Размер напитка и выпечки в руках (по большей стороне, при росте 1.0)
const HELD_DRINK := 56.0
const HELD_PASTRY := 42.0

func _ready() -> void:
	_body.add_child(_model)
	add_child(_body)

func setup(t: CustomerType, r: DrinkRecipe, max_p: float, slot_index: int, is_vip: bool = false) -> void:
	ctype = t
	recipe = r
	max_patience = max_p
	patience = max_p
	slot = slot_index
	vip = is_vip
	z_index = 2
	_size = t.size_scale
	_top = -HEIGHT * _size
	_target = position
	_bar = 1.0
	modulate.a = 0.0
	_model.build(t.id, HEIGHT * _size)

## Шаги заказа: напиток, затем выпечка (ключ "p")
func steps() -> PackedStringArray:
	var s := PackedStringArray(recipe.ingredients)
	if pastry != null:
		s.append("p")
	return s

## Скругляем внутренние углы маршрута, сохраняя точную конечную позицию.
func go_path(points: Array[Vector2]) -> void:
	_path.clear()
	var previous := position
	for i in points.size():
		var point := points[i]
		if previous.is_equal_approx(point):
			continue
		if i + 1 < points.size():
			var next := points[i + 1]
			var cut := minf(25.0, minf(previous.distance_to(point), point.distance_to(next)) * 0.45)
			if cut > 0.5:
				var start := point.move_toward(previous, cut)
				var finish := point.move_toward(next, cut)
				_path.append(start)
				for sample in range(1, 5):
					var k := sample / 4.0
					_path.append(start.lerp(point, k).lerp(point.lerp(finish, k), k))
			else:
				_path.append(point)
		else:
			_path.append(point)
		previous = point
	_target = _path.pop_front() if not _path.is_empty() else position
	var initial := _target - position
	if state == State.WALK_IN and _speed == 0.0 and initial.length_squared() > 0.01:
		_model.facing = atan2(initial.x, initial.y)

func is_waiting() -> bool:
	return state == State.WAIT

## Можно принимать заказ: стоит у стойки и его заказ ещё не собран.
func is_orderable() -> bool:
	return state == State.WAIT and not serving

func set_selected(v: bool) -> void:
	selected = v

## Попадание тапа (p — в координатах родителя). Возвращает расстояние по X
## (чем меньше, тем точнее попали) или -1, если мимо.
func hit_distance(p: Vector2) -> float:
	var d := p - position
	if absf(d.x) < 82.0 * _size and d.y > _top - 10.0 and d.y < 14.0:
		return absf(d.x)
	return -1.0

## Высота макушки над ногами (отрицательная) — для облачков и всплывающих надписей.
func head_y() -> float:
	return _top

## Отклик на тап: короткий «сквош».
func poke() -> void:
	_pop = maxf(_pop, 0.7)

## Окно заказа вздрагивает при ошибке.
func shake_bubble() -> void:
	_hit = 1.0

## Реакция на месте (радость или злость), затем разворот и уход к выходу.
## delay — сколько подождать до реакции (пока долетает напиток).
func leave(is_happy: bool, exit_path: Array[Vector2], delay: float = 0.0) -> void:
	happy = is_happy
	state = State.REACT
	reserved_slot = slot
	slot = -1
	selected = false
	serving = false
	go_path(exit_path)
	_react_total = 0.75 if is_happy else 1.0
	_react_left = _react_total
	_react_delay = delay
	if is_happy:
		_take_items()

## Напиток и выпечка, которые гость уносит в руках. Появляются, когда долетят от бариста.
func _take_items() -> void:
	var items: Array[Texture2D] = []
	var boxes: Array[float] = []
	if recipe != null and recipe.icon != null:
		items.append(recipe.icon)
		boxes.append(HELD_DRINK)
	if pastry != null and pastry.icon != null:
		items.append(pastry.icon)
		boxes.append(HELD_PASTRY)
	for i in items.size():
		var s := Sprite2D.new()
		s.texture = items[i]
		var k := boxes[i] * _size / maxf(s.texture.get_width(), s.texture.get_height())
		_held_base.append(Vector2(k, k))
		s.scale = Vector2.ZERO
		_body.add_child(s)
		_held.append(s)

## Куда лететь предмету k (0 — напиток, 1 — выпечка), чтобы попасть в руку
## (поза «несёт», гость стоит лицом к стойке) — относительно позиции гостя.
func hold_offset(k: int) -> Vector2:
	var u := HEIGHT * _size / MODEL.MODEL_HEIGHT
	var side := 1.0 if k == 0 else -1.0
	var hand: Vector3 = MODEL.CARRY_HAND
	var x := side * hand.x * cos(REST_ANGLE) + hand.z * sin(REST_ANGLE)
	return Vector2(x * u, -hand.y * u)

func _carry_gesture() -> String:
	return "carry" if _held.size() > 1 else "carry1"

## Предметы следуют за кистями; рука за телом — предмет тоже за телом.
func _update_held() -> void:
	var pop := Motion.back_out(_hold, 2.0)
	for k in _held.size():
		var s := _held[k]
		var h := _model.hand_point(1 if k == 0 else 0)
		# держит снизу: предмет чуть выше кисти
		var lift := s.texture.get_height() * _held_base[k].y * 0.3
		s.position = Vector2(h.x, h.y - lift)
		s.scale = _held_base[k] * pop
		s.z_index = -1 if h.z > 0.5 else 1

## Бариста сейчас варит именно этот заказ (терпение стоит)
func _brewing() -> bool:
	return serving and brew_ratio > 0.0

func _ratio() -> float:
	return patience / max_patience if max_patience > 0.0 else 0.0

func _at_destination() -> bool:
	return _path.is_empty() and position.distance_squared_to(_target) < 0.0001

## Шаг движения в пикселях. Не теряем остаток шага на промежуточной точке.
func _move(delta: float) -> float:
	var remaining := position.distance_to(_target)
	var previous := _target
	for point in _path:
		remaining += previous.distance_to(point)
		previous = point
	if remaining <= 0.01:
		position = _target
		_speed = 0.0
		return 0.0
	var limit := sqrt(2.0 * DECEL * remaining)
	_speed = minf(minf(limit, _max_speed), _speed + ACCEL * delta)
	var budget := minf(_speed * delta, remaining)
	var moved := 0.0
	while budget > 0.0:
		var to := _target - position
		var segment := to.length()
		if segment > budget:
			position += to * (budget / segment)
			moved += budget
			break
		position = _target
		budget -= segment
		moved += segment
		if _path.is_empty():
			break
		_target = _path.pop_front()
	return moved

func _process(delta: float) -> void:
	if ctype == null:
		return
	_t += delta
	var ratio := _ratio()
	var distance := 0.0
	var angle := REST_ANGLE
	var mood := 0.0
	var hop := 0.0
	var gesture := ""
	var amount := 0.0
	match state:
		State.WALK_IN, State.LEAVE:
			if state == State.WALK_IN:
				modulate.a = move_toward(modulate.a, 1.0, delta / FADE_TIME)
			var direction := _target - position
			if direction.length_squared() < 0.01 and not _path.is_empty():
				direction = _path[0] - position
			if direction.length_squared() > 0.01:
				angle = atan2(direction.x, direction.y)
			# Перед выходом успевает довернуть корпус, пока ещё стоит на месте.
			if state == State.WALK_IN or _at_destination() or _speed > 0.0 or absf(angle_difference(_model.facing, angle)) < 0.55:
				distance = _move(delta)
				if state == State.LEAVE:
					mood = -0.85 if not happy else 0.36
					if _at_destination():
						state = State.EXIT_FADE
						_speed = 0.0
				elif _at_destination():
					state = State.WAIT
					_speed = 0.0
					modulate.a = 1.0
					angle = REST_ANGLE
					_greet_left = 0.95
					arrived.emit()
		State.EXIT_FADE:
			angle = _model.facing
			modulate.a = move_toward(modulate.a, 0.0, delta / FADE_TIME)
			if modulate.a <= 0.0:
				queue_free()
				return
		State.WAIT:
			var upset := ratio < 0.35 and not _brewing()
			_anger = move_toward(_anger, 1.0 if upset else 0.0, delta * 4.0)
			mood = -0.92 if upset else 0.0
			if _greet_left > 0.0:
				_greet_left = maxf(0.0, _greet_left - delta)
				gesture = "wave"
				amount = minf(smoothstep(0.0, 0.19, 0.95 - _greet_left), smoothstep(0.0, 0.22, _greet_left))
			elif ratio < 0.6 and not upset and not serving:
				gesture = "think"
				amount = (1.0 - smoothstep(0.45, 0.6, ratio)) * 0.65
			# заказ собран и ждёт в очереди варки — терпение тает вдвое медленнее;
			# пока бариста варит именно его — стоит на месте
			var drain := 1.0
			if serving:
				drain = 0.0 if brew_ratio > 0.0 else QUEUE_DRAIN
			if drain > 0.0:
				patience = maxf(patience - delta * drain, 0.0)
				if patience <= 0.0:
					patience_out.emit(self)
		State.REACT:
			if _react_delay > 0.0:
				_react_delay -= delta
			else:
				_react_left -= delta
				var k := clampf(1.0 - _react_left / _react_total, 0.0, 1.0)
				_anger = move_toward(_anger, 0.0, delta * 6.0)
				if happy:
					mood = 1.0
					_joy = move_toward(_joy, 1.0, delta * 5.0)
					hop = sin(fmod(k * 2.0, 1.0) * PI) * 24.0 * _size
					# взял покупку и радостно подпрыгивает с ней
					_hold = move_toward(_hold, 1.0, delta * 5.0)
					gesture = _carry_gesture() if not _held.is_empty() else "cheer"
					amount = smoothstep(0.0, 0.6, _hold) if not _held.is_empty() else sin(PI * k)
				else:
					mood = -1.0
					_cloud = move_toward(_cloud, 1.0, delta * 6.0)
				if _react_left <= 0.0:
					state = State.LEAVE
					_max_speed = WALK_SPEED if happy else ANGRY_SPEED

	# уходит с покупкой в руках
	if not _held.is_empty() and (state == State.LEAVE or state == State.EXIT_FADE):
		_hold = move_toward(_hold, 1.0, delta * 5.0)
		gesture = _carry_gesture()
		amount = 1.0

	_pop = move_toward(_pop, 0.0, delta * 4.0)
	var wait := state == State.WAIT
	# у выбранного клиента окно сворачивается: его заказ показан в панели внизу,
	# а бариста, стоящий за ним, остаётся виден
	var full := wait and not selected
	_bubble = move_toward(_bubble, 1.0 if full else 0.0, delta * (4.0 if full else 7.0))
	_mini = move_toward(_mini, 1.0 if (wait and selected) else 0.0, delta * 6.0)
	_sel = move_toward(_sel, 1.0 if selected and wait else 0.0, delta * 6.0)
	_hit = move_toward(_hit, 0.0, delta * 3.0)
	_bar = lerpf(_bar, ratio, Motion.follow(10.0, delta))
	if state == State.LEAVE:
		_cloud = move_toward(_cloud, 0.0, delta * 0.6)
		_joy = move_toward(_joy, 0.0, delta * 2.5)
	_brew_bar = lerpf(_brew_bar, brew_ratio, Motion.follow(14.0, delta))

	_mood = move_toward(_mood, mood, delta * 5.0)
	_model.aim(angle, delta)
	var travel := distance * 2.3 / (HEIGHT * _size)
	var walking := smoothstep(0.0, WALK_SPEED * 0.68, _speed) if distance > 0.0 else 0.0
	_model.pose(delta, travel, walking, _mood, gesture, amount)
	if not _held.is_empty():
		_update_held()
	_body.position.y = -hop
	_body.scale = Vector2(1.0 + 0.055 * _pop, 1.0 - 0.055 * _pop)
	var tint := Color(1.0, 0.92, 0.62) if vip else Color.WHITE
	_body.modulate = GameManager.scene_tint.lerp(Color.WHITE, 0.45) * tint
	queue_redraw()

func _icon_rect(tex: Texture2D, center: Vector2, box: float) -> Rect2:
	var k := minf(box / tex.get_width(), box / tex.get_height())
	var sz := Vector2(tex.get_width(), tex.get_height()) * k
	return Rect2(center - sz * 0.5, sz)

func _bar_color() -> Color:
	var c := Color("#5bd18a").lerp(Color("#ff7a6b"), 1.0 - _bar)
	if _bar < 0.25:
		c.a = 0.55 + 0.45 * sin(_t * 12.0)  # мигает, когда клиент вот-вот уйдёт
	return c

func _draw() -> void:
	var ratio := _ratio()
	# тень (меньше, когда клиент в воздухе) и кольцо выбора под ногами
	var lift := clampf(-_body.position.y / 60.0, 0.0, 0.5)
	var r0 := 70.0 * _size
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, r0 * (1.0 - lift * 0.6), Color(0, 0, 0, 0.28 * (1.0 - lift)))
	if _sel > 0.01:
		var r := r0 + 12.0 * Motion.back_out(_sel) + sin(_t * 5.0) * 3.0
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(0.91, 0.73, 0.29, _sel), 8.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# свёрнутое окно выбранного клиента: только полоска терпения над головой
	if _mini > 0.01:
		var ms := Motion.back_out(_mini, 2.0)
		draw_set_transform(Vector2(sin(_t * 60.0) * 6.0 * _hit, _top - 6.0), 0.0, Vector2(ms, ms))
		var border := Color("#e8b94a")
		if ratio < 0.35 or _hit > 0.3:
			border = Color("#ff7a6b")
		draw_style_box(UiStyle.chalk(border), Rect2(-48, -20, 96, 20))
		draw_rect(Rect2(-40, -13, 80, 6), Color("#4a5a53"))
		draw_rect(Rect2(-40, -13, 80.0 * clampf(_bar, 0.0, 1.0), 6), _bar_color())
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# диалоговое окно: лицо, иконка напитка, название, терпение (или ход варки)
	if _bubble > 0.01 and recipe != null:
		var s := Motion.back_out(_bubble, 2.2)
		var nervous := ratio < 0.35 and not _brewing()
		if nervous:
			s *= 1.0 + 0.04 * sin(_t * 10.0)  # «нервно» пульсирует
		var off := Vector2(sin(_t * 60.0) * 9.0 * _hit, _top - 16.0 + sin(_t * 2.0) * 2.0)
		draw_set_transform(off, 0.0, Vector2(s, s))
		var font: Font = UiStyle.FONT
		var border := Color("#e8b94a") if (vip or serving) else Color("#9a6a3a")
		if nervous or _hit > 0.3:
			border = Color("#ff7a6b")
		draw_style_box(UiStyle.chalk(border), Rect2(-70, -88, 140, 88))
		draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(10, 0), Vector2(0, 12)]), border)
		var face := ctype.face_angry if nervous else ctype.face_neutral
		if serving and not nervous:
			face = ctype.face_happy if ctype.face_happy != null else face
		draw_texture_rect(face, Rect2(-62, -80, 40, 40), false)
		var icon_x := 4.0 if pastry != null else 24.0
		if recipe.icon != null:
			draw_texture_rect(recipe.icon, _icon_rect(recipe.icon, Vector2(icon_x, -58), 54.0), false)
		if pastry != null and pastry.icon != null:
			draw_texture_rect(pastry.icon, _icon_rect(pastry.icon, Vector2(50, -50), 34.0), false)
		if ctype.ability_name != "":
			draw_style_box(UiStyle.box(Color("#9a6a3a"), 6), Rect2(-70, -104, 96, 16))
			draw_string(font, Vector2(-70, -91), ctype.ability_name, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 12, Color("#f4f1ea"))
		if vip:
			draw_style_box(UiStyle.box(Color("#e8b94a"), 6), Rect2(30, -104, 40, 16))
			draw_string(font, Vector2(30, -91), "VIP", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 13, Color("#2a1a0f"))
		var title := recipe.display_name
		if serving:
			title = "Варим…" if brew_ratio > 0.0 else "В очереди"
		draw_string(font, Vector2(-70, -20), title, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 18, Color("#f4f1ea"))
		draw_rect(Rect2(-56, -14, 112, 7), Color("#4a5a53"))
		if _brewing():
			# варится: вместо терпения — сколько уже сварено
			draw_rect(Rect2(-56, -14, 112.0 * clampf(_brew_bar, 0.0, 1.0), 7), Color("#ffd166"))
		else:
			draw_rect(Rect2(-56, -14, 112.0 * clampf(_bar, 0.0, 1.0), 7), _bar_color())
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# значки у головы: «венка» злости, когда терпение на исходе; искры и сердечко — радость
	var head := Vector2(0, _top + _body.position.y)
	if _anger > 0.01:
		Emote.draw(self, "anger", head + Vector2(46 * _size, 38), Motion.back_out(_anger) * (1.0 + 0.12 * sin(_t * 9.0)), _anger, _t)
	if _joy > 0.01:
		var js := Motion.back_out(_joy)
		Emote.draw(self, "sparkle", head + Vector2(-52 * _size, 30 - 6 * sin(_t * 4.0)), js, _joy, _t)
		Emote.draw(self, "heart", head + Vector2(50 * _size, 18 - 5 * sin(_t * 5.0 + 1.0)), js * 0.9, _joy, _t)

	# облачко злости над головой
	if _cloud > 0.01 and not happy:
		var cs := _cloud * (1.0 + 0.25 * sin(_cloud * PI))
		draw_set_transform(Vector2(18, _top - 26.0), sin(_t * 30.0) * 0.05, Vector2(cs, cs))
		var w := 96.0
		var h := w * ANGRY_CLOUD.get_height() / ANGRY_CLOUD.get_width()
		draw_texture_rect(ANGRY_CLOUD, Rect2(-w * 0.5, -h * 0.5, w, h), false, Color(1, 1, 1, minf(1.0, _cloud * 1.5)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
