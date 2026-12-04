class_name RunnerEnemy
extends CharacterBody2D
## Недовольный гость в «Забеге бариста». Точка узла — ноги.
##   w — ходит туда-сюда, у стены и у края обрыва разворачивается;
##   r — то же, но бегом;
##   j — ходит и подпрыгивает.
## Прыгнули сверху — сплющивается и исчезает; коснулись сбоку — бариста обжёгся.

const MODEL := preload("res://scripts/gameplay/character_model.gd")
const GRAVITY := 2200.0
const KINDS := {
	"w": {"speed": 70.0, "ids": ["student", "freelancer"], "height": 88.0},
	"r": {"speed": 150.0, "ids": ["tourist"], "height": 92.0},
	"j": {"speed": 60.0, "ids": ["intellectual"], "height": 90.0},
}

var kind := "w"
var alive := true
var on_screen := true
var height := 88.0
var dir := -1.0
## Проверка «в клетке твёрдое?» — передаёт уровень (для поворота у края обрыва)
var is_solid: Callable

var _model: Sprite2D = MODEL.new()
var _visual := Node2D.new()
var _speed := 70.0
var _hop := 1.0
var _t := 0.0
var _moved := 0.0
var _squash := 0.0

func setup(k: String, solid_check: Callable) -> void:
	kind = k
	is_solid = solid_check
	var info: Dictionary = KINDS.get(k, KINDS["w"])
	_speed = info["speed"]
	height = info["height"]
	_hop = randf_range(0.6, 1.6)
	var ids: Array = info["ids"]
	collision_layer = 4
	collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(34, height * 0.85)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, -height * 0.425)
	add_child(cs)
	_model.build(ids.pick_random(), height, Vector2i(128, 192))
	_visual.add_child(_model)
	add_child(_visual)

## Прямоугольник тела (для столкновения с бариста)
func body_rect() -> Rect2:
	return Rect2(position.x - 20.0, position.y - height * 0.9, 40.0, height * 0.9)

## Прыгнули сверху
func stomp() -> void:
	alive = false
	collision_layer = 0
	collision_mask = 0
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector2(1.35, 0.25), 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(_visual, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)

func _physics_process(delta: float) -> void:
	if not alive:
		return
	velocity.y = minf(velocity.y + GRAVITY * delta, 1100.0)
	velocity.x = dir * _speed
	if is_on_floor():
		# впереди обрыв — разворот
		var ahead := Vector2(position.x + dir * 24.0, position.y + 8.0)
		var cell := Vector2i(floori(ahead.x / RunnerLevels.TILE), floori(ahead.y / RunnerLevels.TILE))
		if is_solid.is_valid() and not is_solid.call(cell):
			dir = -dir
		if kind == "j":
			_hop -= delta
			if _hop <= 0.0:
				velocity.y = -640.0
				_hop = randf_range(1.2, 2.0)
				_squash = -0.5
	var before := position.x
	move_and_slide()
	_moved = absf(position.x - before)
	if is_on_wall():
		dir = -dir
	# вывалился за низ уровня — убираем, а не роняем бесконечно
	if position.y > RunnerLevels.ROWS * RunnerLevels.TILE + 300.0:
		alive = false
		queue_free()

func _process(delta: float) -> void:
	_t += delta
	if not alive or not on_screen:
		return  # за кадром модель не перерисовываем — бережём телефон
	_squash = move_toward(_squash, 0.0, delta * 4.0)
	_visual.scale = Vector2(1.0 + 0.1 * _squash, 1.0 - 0.1 * _squash)
	_model.aim(dir * 1.3, delta)
	_model.pose(delta, _moved * MODEL.MODEL_HEIGHT / height, 1.0 if is_on_floor() else 0.0, -0.9, "", 0.0)
	_moved = 0.0
	queue_redraw()

func _draw() -> void:
	if alive:
		# «венка» злости над головой
		Emote.draw(self, "anger", Vector2(16, -height - 8), 0.7 * (1.0 + 0.1 * sin(_t * 8.0)), 1.0, _t)
