class_name RunnerBg
extends CanvasLayer
## Фон «Забега бариста»: небо (градиент по уровню), дальние дома с огоньками окон,
## ближние витрины кофеен с полосатыми маркизами и фонарями. Слои сдвигаются
## медленнее камеры — получается глубина (параллакс). Всё рисуется кодом.

const W := 720.0
const FAR_K := 0.15
const NEAR_K := 0.4
## Где на экране линия земли уровня (с учётом приближения камеры)
const GROUND_Y := 880.0

var cam_x := 0.0
var _sky := TextureRect.new()
var _far := Node2D.new()
var _near := Node2D.new()
var _seed := 1

func _ready() -> void:
	layer = -1
	_sky.size = Vector2(720, 1280)
	_sky.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_sky)
	_far.draw.connect(_draw_far)
	add_child(_far)
	_near.draw.connect(_draw_near)
	add_child(_near)

func set_theme(top: Color, bottom: Color, level_seed: int) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([top, bottom])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = 256
	_sky.texture = t
	_seed = level_seed
	_far.queue_redraw()
	_near.queue_redraw()

func _process(_delta: float) -> void:
	_far.position.x = -fposmod(cam_x * FAR_K, W)
	_near.position.x = -fposmod(cam_x * NEAR_K, W)

## Дальние дома: силуэты и тёплые окна. Рисуем две копии подряд, чтобы стыковались.
func _draw_far() -> void:
	var rng := RandomNumberGenerator.new()
	for copy in 2:
		rng.seed = _seed * 31 + 7
		var x := 0.0
		while x < W:
			var w := rng.randf_range(70, 130)
			var h := rng.randf_range(220, 420)
			var base := Vector2(copy * W + x, GROUND_Y)
			var col := Color(0.32, 0.18, 0.16, 0.55)
			_far.draw_rect(Rect2(base.x, base.y - h, w - 6, h), col)
			# крыши-треугольники у некоторых домов
			if rng.randf() < 0.4:
				_far.draw_colored_polygon(PackedVector2Array([base + Vector2(-4, -h), base + Vector2(w - 2, -h), base + Vector2((w - 6) * 0.5, -h - 40)]), col)
			for wy in range(int(base.y - h + 24), int(base.y - 30), 46):
				for wx in range(int(base.x + 12), int(base.x + w - 24), 28):
					if rng.randf() < 0.55:
						_far.draw_rect(Rect2(wx, wy, 12, 18), Color(1.0, 0.85, 0.5, 0.55))
			x += w

## Ближние витрины: фасады, полосатые маркизы, вывески-чашки, фонари.
func _draw_near() -> void:
	var rng := RandomNumberGenerator.new()
	var awnings := [Color("#b8483a"), Color("#3f6b4a"), Color("#c9823a"), Color("#5a4a7a")]
	for copy in 2:
		rng.seed = _seed * 17 + 3
		var x := 0.0
		while x < W:
			var w := rng.randf_range(150, 220)
			var bx := copy * W + x
			var top := rng.randf_range(GROUND_Y - 200.0, GROUND_Y - 120.0)
			_near.draw_rect(Rect2(bx, top, w - 10, GROUND_Y + 20.0 - top), Color(0.42, 0.25, 0.18, 0.75))
			# витрина
			_near.draw_rect(Rect2(bx + 16, top + 90, w - 42, 80), Color(1.0, 0.82, 0.52, 0.55))
			# маркиза в полоску
			var ac: Color = awnings[rng.randi() % awnings.size()]
			var aw := w - 10
			for s in range(0, int(aw), 20):
				var c := ac if (s / 20) % 2 == 0 else Color("#f3e3c8")
				_near.draw_colored_polygon(PackedVector2Array([Vector2(bx + s, top + 50), Vector2(bx + minf(s + 20, aw), top + 50),
					Vector2(bx + minf(s + 20, aw) + 6, top + 78), Vector2(bx + s + 6, top + 78)]), Color(c, 0.9))
			# вывеска-чашка
			var sc := Vector2(bx + aw * 0.5, top + 26)
			_near.draw_circle(sc, 16, Color("#f3e3c8"))
			_near.draw_rect(Rect2(sc.x - 8, sc.y - 6, 16, 12), Color("#6b3a22"))
			_near.draw_arc(sc + Vector2(9, 0), 4, -PI * 0.5, PI * 0.5, 8, Color("#6b3a22"), 2.0)
			# фонарь
			var lx := bx + w - 6
			_near.draw_line(Vector2(lx, GROUND_Y + 20.0), Vector2(lx, top - 20), Color(0.2, 0.12, 0.08, 0.8), 3.0)
			_near.draw_circle(Vector2(lx, top - 24), 7, Color(1.0, 0.86, 0.5, 0.95))
			_near.draw_circle(Vector2(lx, top - 24), 16, Color(1.0, 0.8, 0.4, 0.18))
			x += w
