class_name RunnerTiles
extends Node2D
## Неподвижная часть уровня: земля (верх — плитка/доски, ниже — кладка) и полки.
## Рисуется один раз; цвета — по уровню (RunnerLevels.INFO).

const T := RunnerLevels.TILE
const OUTLINE := Color("#2a160c")

var grid := PackedStringArray()
var top_col := Color("#c9b49a")
var body_col := Color("#7d6a5a")

func setup(map: PackedStringArray, top: Color, body: Color) -> void:
	grid = map
	top_col = top
	body_col = body
	queue_redraw()

func _cell(x: int, y: int) -> String:
	if y < 0 or y >= grid.size() or x < 0 or x >= grid[y].length():
		return " "
	return grid[y][x]

func _draw() -> void:
	for y in grid.size():
		var row := grid[y]
		for x in row.length():
			var c := row[x]
			if c == "#":
				_draw_ground(x, y)
			elif c == "=":
				_draw_shelf(x, y)

func _draw_ground(x: int, y: int) -> void:
	var r := Rect2(x * T, y * T, T, T)
	var surface := _cell(x, y - 1) != "#"
	draw_rect(r, body_col)
	if surface:
		# верхний ряд: светлая плитка с бликом и тенью снизу
		draw_rect(Rect2(r.position, Vector2(T, 16)), top_col)
		draw_rect(Rect2(r.position, Vector2(T, 4)), top_col.lightened(0.25))
		draw_rect(Rect2(r.position + Vector2(0, 16), Vector2(T, 4)), body_col.darkened(0.25))
		draw_line(r.position + Vector2(T * 0.5, 4), r.position + Vector2(T * 0.5, 16), top_col.darkened(0.2), 2.0)
	# кладка: швы со сдвигом через ряд
	var off := 0.0 if y % 2 == 0 else T * 0.5
	var y0 := r.position.y + (22.0 if surface else 0.0)
	for k in 2:
		var ly := r.position.y + 24.0 * (k + 1)
		if ly > y0 and ly < r.end.y:
			draw_line(Vector2(r.position.x, ly), Vector2(r.end.x, ly), body_col.darkened(0.3), 2.0)
	var vx := r.position.x + fposmod(off + T * 0.5, T)
	draw_line(Vector2(vx, maxf(y0, r.position.y)), Vector2(vx, r.position.y + 24), body_col.darkened(0.3), 2.0)
	# контур только по краям массива земли
	if surface:
		draw_line(r.position, r.position + Vector2(T, 0), OUTLINE, 3.0)
	if _cell(x - 1, y) != "#":
		draw_line(r.position, r.position + Vector2(0, T), OUTLINE, 3.0)
	if _cell(x + 1, y) != "#":
		draw_line(r.position + Vector2(T, 0), r.end, OUTLINE, 3.0)

func _draw_shelf(x: int, y: int) -> void:
	var p := Vector2(x * T, y * T)
	draw_rect(Rect2(p, Vector2(T, 12)), Color("#b07a45"))
	draw_rect(Rect2(p, Vector2(T, 3)), Color("#d39a5e"))
	draw_rect(Rect2(p + Vector2(0, 10), Vector2(T, 3)), Color("#6b4428"))
	draw_line(p + Vector2(0, 12), p + Vector2(T, 12), OUTLINE, 2.0)
	if _cell(x - 1, y) != "=":
		draw_line(p, p + Vector2(0, 12), OUTLINE, 2.0)
		draw_line(p + Vector2(6, 12), p + Vector2(14, 26), Color("#5a3a22"), 3.0)  # кронштейн
	if _cell(x + 1, y) != "=":
		draw_line(p + Vector2(T, 0), p + Vector2(T, 12), OUTLINE, 2.0)
		draw_line(p + Vector2(T - 6, 12), p + Vector2(T - 14, 26), Color("#5a3a22"), 3.0)
