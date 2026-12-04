class_name RunnerFx
extends Node2D
## Подвижная часть уровня (перерисовывается каждый кадр, только то, что видно):
## монеты, ящики, лужи кофе, паровые клапаны, флажки-чекпоинты, дверь-финиш,
## эспрессо из ящика и выскакивающие монетки. Данные хранит Runner.

const T := RunnerLevels.TILE
const OUTLINE := Color("#2a160c")
const GOLD := Color("#ffcf4a")
const ESPRESSO := preload("res://assets/art/drinks/espresso/espresso_icon.png")

var runner: Node   # Runner (данные уровня)
var view := Rect2()
var t := 0.0

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _visible(p: Vector2, margin: float = 80.0) -> bool:
	return p.x > view.position.x - margin and p.x < view.end.x + margin

func _draw() -> void:
	if runner == null:
		return
	for pd in runner.puddles:
		var r: Rect2 = pd
		if _visible(r.position):
			_draw_puddle(r)
	for v in runner.vents:
		if _visible(v["p"]):
			_draw_vent(v)
	for cell in runner.crates:
		var cr: Dictionary = runner.crates[cell]
		var p := Vector2(cell.x * T, cell.y * T)
		if _visible(p):
			_draw_crate(p, cr)
	for c in runner.coins:
		if not c["taken"] and _visible(c["p"]):
			_draw_coin(c["p"], c["ph"])
	for f in runner.flags:
		if _visible(f["p"]):
			_draw_flag(f["p"], f["on"])
	if _visible(runner.finish_pos, 200.0):
		_draw_door(runner.finish_pos)
	for it in runner.items:
		if not it["taken"]:
			var ip: Vector2 = it["p"]
			var k := 40.0 / ESPRESSO.get_height()
			var size := Vector2(ESPRESSO.get_width(), ESPRESSO.get_height()) * k
			var bob := sin(t * 3.0) * 3.0
			draw_circle(ip + Vector2(0, -size.y * 0.5 + bob), 28, Color(1.0, 0.9, 0.6, 0.25 + 0.1 * sin(t * 5.0)))
			draw_texture_rect(ESPRESSO, Rect2(ip + Vector2(-size.x * 0.5, -size.y + bob), size), false)
	for pp in runner.pops:
		var a := 1.0 - clampf(float(pp["t"]) / 0.6, 0.0, 1.0)
		_draw_coin(pp["p"], 0.0, a)

func _draw_coin(p: Vector2, ph: float, a: float = 1.0) -> void:
	# монета «вертится»: ширина по косинусу
	var w := absf(cos(t * 3.2 + ph))
	draw_set_transform(p, 0.0, Vector2(maxf(w, 0.12), 1.0))
	draw_circle(Vector2.ZERO, 15, Color(OUTLINE, a))
	draw_circle(Vector2.ZERO, 13, Color(GOLD, a))
	draw_circle(Vector2.ZERO, 9, Color(1.0, 0.88, 0.45, a))
	# кофейное зёрнышко на монете
	draw_set_transform(p, 0.5, Vector2(maxf(w, 0.12) * 0.5, 0.8))
	draw_circle(Vector2.ZERO, 7, Color(0.55, 0.32, 0.12, a))
	draw_line(Vector2(0, -6), Vector2(0, 6), Color(1.0, 0.85, 0.4, a), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_crate(p: Vector2, cr: Dictionary) -> void:
	var lift := sin(PI * clampf(float(cr["bump"]), 0.0, 1.0)) * 10.0
	var r := Rect2(p + Vector2(2, 2 - lift), Vector2(T - 4, T - 4))
	var empty: bool = cr["left"] <= 0
	var wood := Color("#9a6a3c") if not empty else Color("#6e5442")
	draw_rect(r, wood)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 5)), wood.lightened(0.2))
	draw_line(r.position + Vector2(4, 4), r.end - Vector2(4, 4), wood.darkened(0.3), 3.0)
	draw_line(Vector2(r.position.x + 4, r.end.y - 4), Vector2(r.end.x - 4, r.position.y + 4), wood.darkened(0.3), 3.0)
	draw_rect(r, OUTLINE, false, 3.0)
	if not empty:
		# зёрнышко на ящике; у ящика с эспрессо — чашечка
		var c := r.get_center()
		if cr["kind"] == "X":
			draw_rect(Rect2(c + Vector2(-9, -6), Vector2(18, 14)), Color("#f3e3c8"))
			draw_rect(Rect2(c + Vector2(-9, -6), Vector2(18, 4)), Color("#5a3218"))
			draw_arc(c + Vector2(10, 1), 4, -PI * 0.5, PI * 0.5, 8, Color("#f3e3c8"), 2.0)
		else:
			draw_set_transform(c, 0.5, Vector2(0.75, 1.0))
			draw_circle(Vector2.ZERO, 9, Color("#5a3218"))
			draw_line(Vector2(0, -8), Vector2(0, 8), Color("#c99a5e"), 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_puddle(r: Rect2) -> void:
	# горячий кофе: тёмная лужа с бликом, пузырьки и лёгкий пар
	draw_rect(r, Color("#3a1d0e"))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color("#7a4524"))
	for i in int(r.size.x / 24.0):
		var bx := r.position.x + 12 + i * 24
		var ph := fposmod(t * 0.9 + i * 0.37, 1.0)
		draw_circle(Vector2(bx, r.position.y + 6 - ph * 6), 3.0 * (1.0 - ph), Color(0.75, 0.48, 0.28, 0.8 * (1.0 - ph)))
		var sy := r.position.y - 6 - ph * 30
		draw_circle(Vector2(bx + sin(t * 2 + i) * 4, sy), 6 + ph * 6, Color(1, 1, 1, 0.18 * (1.0 - ph)))

func _draw_vent(v: Dictionary) -> void:
	var p: Vector2 = v["p"]   # середина низа клетки
	# решётка клапана
	draw_rect(Rect2(p + Vector2(-20, -10), Vector2(40, 10)), Color("#6d7278"))
	for i in 4:
		draw_line(p + Vector2(-16 + i * 10, -9), p + Vector2(-16 + i * 10, -1), Color("#3a3d42"), 2.0)
	draw_rect(Rect2(p + Vector2(-20, -10), Vector2(40, 10)), OUTLINE, false, 2.0)
	var state: int = runner.vent_state(v)
	if state == 0:
		return
	# 1 — предупреждение (тонкая струйка), 2 — столб пара на 3 клетки
	var height := T * 3.0 if state == 2 else T * 0.8
	var a := 0.75 if state == 2 else 0.4
	for i in 7:
		var ph := fposmod(t * 2.2 + i / 7.0, 1.0)
		var y := p.y - 10 - ph * height
		var w := (10.0 + ph * 18.0) * (1.0 if state == 2 else 0.5)
		draw_circle(Vector2(p.x + sin(t * 6 + i) * 5, y), w, Color(1, 1, 1, a * (1.0 - ph * 0.7)))

func _draw_flag(p: Vector2, on: bool) -> void:
	# столбик с флажком-чашкой; когда дошли — флажок поднят и светится
	draw_line(p, p + Vector2(0, -90), Color("#4a3020"), 4.0)
	var fy := -86.0 if on else -40.0
	var col := Color("#ffcf4a") if on else Color("#b09070")
	draw_colored_polygon(PackedVector2Array([p + Vector2(2, fy), p + Vector2(40, fy + 12), p + Vector2(2, fy + 24)]), col)
	draw_circle(p + Vector2(16, fy + 12), 6, Color("#6b3a22"))
	if on:
		draw_circle(p + Vector2(18, fy + 12), 30, Color(1.0, 0.85, 0.4, 0.15 + 0.08 * sin(t * 4.0)))

func _draw_door(p: Vector2) -> void:
	# дверь кофейни с маркизой и вывеской — финиш (p — середина низа)
	var w := 84.0
	var h := 120.0
	draw_rect(Rect2(p + Vector2(-w * 0.5 - 18, -h - 30), Vector2(w + 36, h + 30)), Color("#7a4a30"))
	draw_rect(Rect2(p + Vector2(-w * 0.5, -h), Vector2(w, h)), Color("#3d2416"))
	draw_rect(Rect2(p + Vector2(-w * 0.5 + 10, -h + 12), Vector2(w - 20, 50)), Color(1.0, 0.85, 0.5, 0.7 + 0.2 * sin(t * 2.5)))
	draw_circle(p + Vector2(w * 0.5 - 14, -h * 0.45), 4, Color("#ffcf4a"))
	for s in 6:
		var x0 := p.x - w * 0.5 - 22 + s * 21
		var c := Color("#b8483a") if s % 2 == 0 else Color("#f3e3c8")
		draw_colored_polygon(PackedVector2Array([Vector2(x0, p.y - h - 30), Vector2(x0 + 21, p.y - h - 30), Vector2(x0 + 25, p.y - h - 6), Vector2(x0 + 4, p.y - h - 6)]), c)
	draw_string(UiStyle.FONT, p + Vector2(-60, -h - 40), "КОФЕЙНЯ", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 20, Color("#fff1c9"))
	draw_rect(Rect2(p + Vector2(-w * 0.5 - 18, -h - 30), Vector2(w + 36, h + 30)), OUTLINE, false, 3.0)
