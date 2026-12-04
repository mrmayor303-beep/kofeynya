class_name RunnerTray
extends AnimatableBody2D
## Поднос-платформа: ездит туда-обратно (по горизонтали или вверх-вниз) и везёт бариста.
## Точка узла — левый верх подноса. У краёв пути плавно замедляется.

const WIDTH := 96.0
const THICK := 16.0
const SPEED := 85.0

var _start := Vector2.ZERO
var _axis := Vector2.RIGHT
var _range := 144.0
var _t := 0.0

func setup(start: Vector2, axis: Vector2, range_px: float) -> void:
	_start = start
	_axis = axis
	_range = range_px
	position = start
	sync_to_physics = true
	collision_layer = 1
	collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(WIDTH, THICK)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(WIDTH * 0.5, THICK * 0.5)
	add_child(cs)

func _physics_process(delta: float) -> void:
	_t += delta
	# период — сколько едет туда и обратно; позиция — плавная «качель» (косинус)
	var period := 2.0 * _range / SPEED
	var k := 0.5 - 0.5 * cos(TAU * _t / period)
	position = _start + _axis * _range * k

func _draw() -> void:
	# серебряный поднос с бортиками и ручками
	var body := Rect2(0, 2, WIDTH, THICK - 4)
	draw_rect(Rect2(-6, 4, 8, 6), Color("#9aa0a6"))
	draw_rect(Rect2(WIDTH - 2, 4, 8, 6), Color("#9aa0a6"))
	draw_rect(body, Color("#c9ced3"))
	draw_rect(Rect2(0, 0, WIDTH, 4), Color("#eef1f3"))
	draw_rect(Rect2(0, THICK - 4, WIDTH, 3), Color("#8d939a"))
	draw_rect(Rect2(0, 0, WIDTH, THICK - 1), Color("#4a4e54"), false, 2.0)
	for i in 3:
		draw_line(Vector2(14 + i * 30, 6), Vector2(30 + i * 30, 6), Color(1, 1, 1, 0.5), 2.0)

func _ready() -> void:
	queue_redraw()
