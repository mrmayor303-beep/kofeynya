class_name Emote
extends RefCounted
## Значки эмоций в стиле листов персонажей: злость, искры, сердечко, «!!», «…»,
## капля пота. Рисуются кодом (чёткие при любом масштабе) на любом CanvasItem.
## kind: "anger", "sparkle", "heart", "excl", "dots", "drop".

const INK := Color("#2a1a12")

static func draw(ci: CanvasItem, kind: String, pos: Vector2, s: float, a: float = 1.0, t: float = 0.0) -> void:
	if a <= 0.01 or s <= 0.01:
		return
	ci.draw_set_transform(pos, 0.0, Vector2(s, s))
	match kind:
		"anger":
			_anger(ci, a)
		"sparkle":
			_star(ci, Vector2(0, 0), 13.0, Color(1.0, 0.84, 0.3, a), a)
			_star(ci, Vector2(14, -13), 8.0 * (0.8 + 0.2 * sin(t * 9.0)), Color(1.0, 0.92, 0.5, a), a)
			_star(ci, Vector2(-11, -15), 6.0, Color(1.0, 0.95, 0.65, a), a)
		"heart":
			_heart(ci, Color(1.0, 0.45, 0.55, a), a)
		"excl":
			_excl(ci, Vector2(-7, 0), a)
			_excl(ci, Vector2(7, 0), a)
		"dots":
			_dots(ci, a, t)
		"drop":
			_drop(ci, a)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Красная «венка» злости: четыре изогнутых уголка.
static func _anger(ci: CanvasItem, a: float) -> void:
	var red := Color(0.9, 0.2, 0.18, a)
	var ink := Color(INK, a)
	for i in 4:
		var ang := i * PI * 0.5 + PI * 0.25
		var dir := Vector2(cos(ang), sin(ang))
		var side := Vector2(-dir.y, dir.x)
		var p0 := dir * 4.0 + side * 6.0
		var p1 := dir * 13.0
		var p2 := dir * 4.0 - side * 6.0
		var pts := PackedVector2Array([p0, p0.lerp(p1, 0.5) + dir * 3.0, p1, p1.lerp(p2, 0.5) + dir * 3.0, p2])
		ci.draw_polyline(pts, ink, 7.0, true)
		ci.draw_polyline(pts, red, 4.0, true)

static func _star(ci: CanvasItem, c: Vector2, r: float, col: Color, a: float) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var ang := i * PI / 4.0 - PI * 0.5
		var rr := r if i % 2 == 0 else r * 0.32
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_colored_polygon(pts, col)
	ci.draw_polyline(outline, Color(INK, a * 0.8), 2.0, true)

static func _heart(ci: CanvasItem, col: Color, a: float) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var t := i / 40.0 * TAU
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(Vector2(x, y) * 0.8)
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_colored_polygon(pts, col)
	ci.draw_polyline(outline, Color(INK, a), 2.5, true)
	ci.draw_circle(Vector2(-5, -5), 3.0, Color(1, 1, 1, 0.6 * a))

static func _excl(ci: CanvasItem, c: Vector2, a: float) -> void:
	var red := Color(0.92, 0.22, 0.2, a)
	var bar := PackedVector2Array([c + Vector2(-4, -18), c + Vector2(4, -18), c + Vector2(2, 2), c + Vector2(-2, 2)])
	var outline := bar.duplicate()
	outline.append(bar[0])
	ci.draw_colored_polygon(bar, red)
	ci.draw_polyline(outline, Color(INK, a), 2.0, true)
	ci.draw_circle(c + Vector2(0, 9), 3.6, Color(INK, a))
	ci.draw_circle(c + Vector2(0, 9), 2.4, red)

static func _dots(ci: CanvasItem, a: float, t: float) -> void:
	var rect := Rect2(-24, -16, 48, 30)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, a)
	sb.border_color = Color(INK, a)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	ci.draw_style_box(sb, rect)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-10, 12), Vector2(-2, 12), Vector2(-14, 22)]), Color(1, 1, 1, a))
	for i in 3:
		var bob := sin(t * 6.0 - i * 0.9) * 2.0
		ci.draw_circle(Vector2(-12 + i * 12, -1 + bob), 3.6, Color(INK, a))

static func _drop(ci: CanvasItem, a: float) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var t := i / 24.0 * TAU
		var r := 8.0
		var p := Vector2(sin(t) * r, cos(t) * r)
		if p.y < 0.0:
			p.x *= 1.0 + p.y / 8.0 * 0.9
			p.y *= 2.0
		pts.append(p)
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_colored_polygon(pts, Color(0.55, 0.8, 1.0, a))
	ci.draw_polyline(outline, Color(INK, a), 2.0, true)
	ci.draw_circle(Vector2(-2.5, 1), 2.0, Color(1, 1, 1, 0.8 * a))
