class_name RunnerPlayer
extends CharacterBody2D
## Бариста в режиме «Забег бариста». Точка узла — ноги.
## Разгон/торможение, прыжок с переменной высотой (отпустил кнопку — прыжок ниже),
## «запас» на краю (можно прыгнуть чуть после схода с края) и буфер прыжка
## (нажал чуть раньше приземления — прыжок всё равно сработает).
## С двойным эспрессо — второй прыжок в воздухе.

const MODEL := preload("res://scripts/gameplay/character_model.gd")
const HEIGHT := 104.0
const SPEED := 330.0
const ACCEL := 2400.0
const AIR_ACCEL := 1600.0
const FRICTION := 2800.0
## Прыжок: 1100²/(2·2600) ≈ 233 px ≈ 4,8 клетки вверх — на полки и ящики (4 клетки) запрыгнуть легко.
## Гравитация сильная — прыжок «пружинистый»: короткий полёт, легче попасть куда надо
const JUMP := 1100.0
const AIR_JUMP := 900.0
const GRAV_UP := 2600.0
const GRAV_DOWN := 3200.0
const GRAV_CUT := 4800.0     # кнопку отпустили на взлёте — подъём гасится быстрее
const MAX_FALL := 1300.0
const COYOTE := 0.1
const BUFFER := 0.13
## Первые доли секунды после толчка подъём не срезается, даже если кнопку уже отпустили:
## иначе в кадр нажатия (кнопка ещё не считается зажатой) прыжок срезался бы
const MIN_RISE := 0.1
const STOMP_BOUNCE := 720.0

## Ввод (заполняет RunnerHud каждый кадр)
var input_x := 0.0
var jump_held := false
var jump_pressed := false
## Двойной прыжок (секунды действия)
var espresso := 0.0
var dead := false
var invuln := 0.0
var facing := 1.0

var _model: Sprite2D = MODEL.new()
## Картинка героя отдельно от физического тела: «пружиним» её, а не столкновения
var _visual := Node2D.new()
var _coyote := 0.0
var _since_jump := 1.0
var _buffer := 0.0
var _air_jumps := 0
var _was_floor := true
var _squash := 0.0
var _moved := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 8.0
	var shape := CapsuleShape2D.new()
	shape.radius = 17.0
	shape.height = 92.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, -46)
	add_child(cs)
	_model.build("barista", HEIGHT, Vector2i(160, 240))
	_visual.add_child(_model)
	add_child(_visual)

## Центр тела (для подбора монет и столкновений с врагами)
func body_center() -> Vector2:
	return position + Vector2(0, -HEIGHT * 0.45)

func bounce() -> void:
	velocity.y = -STOMP_BOUNCE
	_air_jumps = 1 if espresso > 0.0 else 0
	_squash = -0.6

func die() -> void:
	dead = true
	velocity = Vector2(0, -760)
	collision_layer = 0
	collision_mask = 0

func respawn(at: Vector2) -> void:
	dead = false
	position = at
	velocity = Vector2.ZERO
	collision_layer = 2
	collision_mask = 1
	invuln = 1.5
	facing = 1.0

func _physics_process(delta: float) -> void:
	if dead:
		# классическое «подпрыгнул и упал сквозь пол»
		velocity.y = minf(velocity.y + GRAV_DOWN * delta, MAX_FALL)
		position += velocity * delta
		return
	espresso = maxf(0.0, espresso - delta)
	invuln = maxf(0.0, invuln - delta)
	var on_floor := is_on_floor()
	# разгон и торможение
	var target := input_x * SPEED
	var acc := (ACCEL if on_floor else AIR_ACCEL) if absf(input_x) > 0.01 else FRICTION
	velocity.x = move_toward(velocity.x, target, acc * delta)
	if absf(input_x) > 0.01:
		facing = signf(input_x)
	# прыжок: запас на краю и буфер нажатия
	_coyote = COYOTE if on_floor else maxf(0.0, _coyote - delta)
	_buffer = BUFFER if jump_pressed else maxf(0.0, _buffer - delta)
	jump_pressed = false
	if on_floor:
		_air_jumps = 1 if espresso > 0.0 else 0
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = -JUMP
		_since_jump = 0.0
		_buffer = 0.0
		_coyote = 0.0
		_squash = -0.5
		SignalBus.sfx_requested.emit("click:1.4")
	elif _buffer > 0.0 and not on_floor and _air_jumps > 0 and espresso > 0.0:
		velocity.y = -AIR_JUMP
		_since_jump = 0.0
		_air_jumps -= 1
		_buffer = 0.0
		_squash = -0.5
		SignalBus.sfx_requested.emit("click:1.8")
	# гравитация: на подъёме мягче, при падении — сильнее; отпустил кнопку — подъём короче
	var g := GRAV_UP if velocity.y < 0.0 else GRAV_DOWN
	_since_jump += delta
	if velocity.y < 0.0 and not jump_held and _since_jump > MIN_RISE:
		g = GRAV_CUT
	velocity.y = minf(velocity.y + g * delta, MAX_FALL)
	var before := position.x
	move_and_slide()
	_moved = absf(position.x - before)
	var now_floor := is_on_floor()
	if now_floor and not _was_floor:
		_squash = 0.5  # приземление — приплюснуло
	_was_floor = now_floor

func _process(delta: float) -> void:
	_squash = move_toward(_squash, 0.0, delta * 4.0)
	var s := _squash
	_visual.scale = Vector2(1.0 + 0.12 * s, 1.0 - 0.12 * s)
	# поворот: в сторону бега, вполоборота к зрителю
	_model.aim(facing * 1.25, delta)
	var running := clampf(absf(velocity.x) / SPEED, 0.0, 1.0) if is_on_floor() else 0.0
	var gesture := ""
	var amount := 0.0
	if not is_on_floor() and not dead:
		gesture = "cheer"
		amount = 0.55
	var mood := -1.0 if dead else 0.4
	_model.pose(delta, _moved * MODEL.MODEL_HEIGHT / HEIGHT, running, mood, gesture, amount)
	_moved = 0.0
	# неуязвимость после возрождения — мигаем
	_visual.modulate.a = 0.45 + 0.55 * absf(sin(invuln * 18.0)) if invuln > 0.0 else 1.0
