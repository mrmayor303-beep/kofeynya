extends Node2D
## Коврик у входа, места в очереди на полу (эллипсы под ногами клиентов)
## и счётчик гостей, ждущих свободного места у входа (с полоской терпения первого).

const DOOR_BADGE := Vector2(60, 868)

var _mgr: CustomerManager
var _waiting := 0
var _t := 0.0

func _ready() -> void:
	SignalBus.levels_changed.connect(queue_redraw)
	SignalBus.progress_reset.connect(queue_redraw)
	SignalBus.day_started.connect(func(_d: int) -> void: queue_redraw())
	_mgr = get_parent().get_node_or_null("CustomerManager") as CustomerManager

func _process(delta: float) -> void:
	_t += delta
	var n := _mgr.door_wait.size() if _mgr != null else 0
	if n > 0 or n != _waiting:
		_waiting = n
		queue_redraw()

func _draw() -> void:
	var mat := CustomerManager.ENTRY
	draw_set_transform(mat, 0.0, Vector2(1.0, 0.34))
	draw_rect(Rect2(-60, -44, 120, 88), Color("#6d4936"))
	draw_rect(Rect2(-53, -37, 106, 74), Color("#be9566"), false, 3.0)
	for x in range(-42, 43, 12):
		draw_line(Vector2(x, -27), Vector2(x, 27), Color("#946e4e"), 3.0)
	var active := GameManager.active_slots()
	for i in CustomerManager.SLOT_XS.size():
		var p := CustomerManager.slot_pos(i)
		draw_set_transform(p, 0.0, Vector2(1.0, 0.3))
		if i in active:
			draw_arc(Vector2.ZERO, 76.0, 0.0, TAU, 40, Color(1, 1, 1, 0.4), 5.0)
			continue
		# место ещё закрыто: пунктирный круг, замок и «с 3-го дня»
		for s in 16:
			var a0 := s * TAU / 16.0
			draw_arc(Vector2.ZERO, 76.0, a0, a0 + TAU / 32.0, 4, Color(1, 1, 1, 0.3), 4.0)
		draw_set_transform(p, 0.0, Vector2.ONE)
		var lock := LockIcon.texture(64)
		draw_texture_rect(lock, Rect2(-20, -58, 40, 40), false)
		var tag := "с %d-го дня" % GameManager.THIRD_SLOT_DAY
		draw_style_box(UiStyle.box(Color(0.1, 0.06, 0.03, 0.75), 10), Rect2(-50, -16, 100, 26))
		draw_string(UiStyle.FONT, Vector2(-50, 3), tag, HORIZONTAL_ALIGNMENT_CENTER, 100.0, 17, Color("#f4e3c0"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _mgr == null or _mgr.door_wait.is_empty():
		return
	_waiting = _mgr.door_wait.size()
	# «у входа: N» и полоска: сколько ещё готов ждать тот, кто пришёл раньше всех
	var left := 1.0 - _mgr.door_wait[0] / CustomerManager.DOOR_PATIENCE
	var urgent := left < 0.35
	var pulse := 1.0 + (0.06 * sin(_t * 10.0) if urgent else 0.0)
	draw_set_transform(DOOR_BADGE, 0.0, Vector2(pulse, pulse))
	var border := Color("#ff7a6b") if urgent else Color("#e8b94a")
	draw_style_box(UiStyle.chalk(border), Rect2(-46, -30, 92, 46))
	draw_string(UiStyle.FONT, Vector2(-46, -8), "у входа: %d" % _waiting, HORIZONTAL_ALIGNMENT_CENTER, 92.0, 17, Color("#f4f1ea"))
	draw_rect(Rect2(-36, 2, 72, 6), Color("#4a5a53"))
	draw_rect(Rect2(-36, 2, 72.0 * clampf(left, 0.0, 1.0), 6), Color("#5bd18a").lerp(Color("#ff7a6b"), 1.0 - left))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
