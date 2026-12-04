class_name RunnerHud
extends CanvasLayer
## Экран «Забега бариста»: верхняя панель (уровень, монеты, жизни, время, эспрессо, пауза),
## кнопки управления (◀ ▶ слева, прыжок справа; держать «вправо» и жать прыжок можно
## одновременно — мультитач), окна: выбор уровня, пауза, итоги.
## На компьютере: стрелки / A D — бег, пробел / W / ↑ — прыжок, Esc — пауза.

signal level_chosen(index: int)
signal resume_pressed
signal restart_pressed
signal levels_pressed
signal cafe_pressed
signal next_pressed
signal pause_pressed

const LEFT := Vector2(100, 1160)
const RIGHT := Vector2(270, 1160)
const JUMP := Vector2(610, 1140)
const BTN_R := 76.0
const JUMP_R := 96.0
const CREAM := Color("#fff1c9")

var input_x := 0.0
var jump_held := false
var _jump_pressed := false
var _touches := {}       # номер пальца -> "left" / "right" / "jump"
var _keys := {}
var _controls := Control.new()
var _top: Label
var _coins: Label
var _time: Label
var _hearts := Node2D.new()
var _lives := 3
var _espresso := 0.0
var _overlay := Control.new()
var _t := 0.0
var controls_on := false

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bar := Panel.new()
	bar.position = Vector2(8, 6)
	bar.size = Vector2(704, 92)
	bar.add_theme_stylebox_override("panel", UiStyle.panel_style())
	add_child(bar)
	_top = UiStyle.make_label("", Vector2(24, 10), Vector2(470, 40), 24)
	UiStyle.outline(_top, CREAM, 5)
	add_child(_top)
	_coins = UiStyle.make_label("", Vector2(24, 50), Vector2(200, 40), 24)
	UiStyle.outline(_coins, Color("#ffd166"), 5)
	add_child(_coins)
	_time = UiStyle.make_label("", Vector2(230, 50), Vector2(200, 40), 22)
	UiStyle.outline(_time, CREAM, 4)
	add_child(_time)
	_hearts.position = Vector2(400, 70)
	_hearts.draw.connect(_draw_hearts)
	add_child(_hearts)
	var pause := Button.new()
	pause.text = "II"
	pause.position = Vector2(604, 14)
	pause.size = Vector2(96, 76)
	UiStyle.style_button(pause, "green", 34)
	pause.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(pause)
	_controls.size = Vector2(720, 1280)
	_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls.draw.connect(_draw_controls)
	add_child(_controls)
	_overlay.size = Vector2(720, 1280)
	_overlay.visible = false
	add_child(_overlay)

func set_info(level_name: String, coins: int, total: int, lives: int, seconds: float, espresso: float) -> void:
	_top.text = level_name
	_coins.text = "Монеты %d/%d" % [coins, total]
	_time.text = "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
	_lives = lives
	_espresso = espresso
	_hearts.queue_redraw()

## Ввод за кадр: x (-1..1), держат ли прыжок, нажали ли прыжок (один раз)
func take_jump() -> bool:
	var j := _jump_pressed
	_jump_pressed = false
	return j

func _process(delta: float) -> void:
	_t += delta
	var x := 0.0
	var jump := false
	for k in _touches.values():
		if k == "left":
			x -= 1.0
		elif k == "right":
			x += 1.0
		elif k == "jump":
			jump = true
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		x += 1.0
	if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		jump = true
	input_x = clampf(x, -1.0, 1.0)
	jump_held = jump
	_controls.queue_redraw()

func _zone(p: Vector2) -> String:
	if p.y < 980.0:
		return ""
	if p.x < 185.0:
		return "left"
	if p.x < 370.0:
		return "right"
	if p.x > 440.0:
		return "jump"
	return ""

func _input(event: InputEvent) -> void:
	if not controls_on:
		_touches.clear()
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var z := _zone(st.position)
			if z != "":
				_touches[st.index] = z
				if z == "jump":
					_jump_pressed = true
		else:
			_touches.erase(st.index)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _touches.has(sd.index):
			var z := _zone(sd.position)
			if z != "" and z != "jump" and _touches[sd.index] != "jump":
				_touches[sd.index] = z   # палец съехал с ◀ на ▶ — бежим в другую сторону
	elif event is InputEventMouseButton and not DisplayServer.is_touchscreen_available():
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var z := _zone(mb.position)
				if z != "":
					_touches[-1] = z
					if z == "jump":
						_jump_pressed = true
			else:
				_touches.erase(-1)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.physical_keycode in [KEY_SPACE, KEY_W, KEY_UP]:
				_jump_pressed = true
			elif k.physical_keycode == KEY_ESCAPE:
				pause_pressed.emit()

func _draw_controls() -> void:
	if not controls_on:
		return
	var held := {}
	for v in _touches.values():
		held[v] = true
	_btn(LEFT, BTN_R, held.has("left") or input_x < -0.5, "left")
	_btn(RIGHT, BTN_R, held.has("right") or input_x > 0.5, "right")
	_btn(JUMP, JUMP_R, jump_held, "jump")

func _btn(c: Vector2, r: float, down: bool, kind: String) -> void:
	var k := 0.92 if down else 1.0
	var rr := r * k
	_controls.draw_circle(c + Vector2(0, 6), rr, Color(0, 0, 0, 0.25))
	_controls.draw_circle(c, rr, Color(0.16, 0.1, 0.06, 0.55 if not down else 0.75))
	_controls.draw_arc(c, rr, 0.0, TAU, 48, Color(1.0, 0.85, 0.55, 0.85), 4.0)
	var col := Color(1.0, 0.95, 0.85, 0.95)
	match kind:
		"left":
			_controls.draw_colored_polygon(PackedVector2Array([c + Vector2(-26, 0) * k, c + Vector2(16, -26) * k, c + Vector2(16, 26) * k]), col)
		"right":
			_controls.draw_colored_polygon(PackedVector2Array([c + Vector2(26, 0) * k, c + Vector2(-16, -26) * k, c + Vector2(-16, 26) * k]), col)
		"jump":
			_controls.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -34) * k, c + Vector2(30, 6) * k, c + Vector2(-30, 6) * k]), col)
			_controls.draw_rect(Rect2(c + Vector2(-12, 6) * k, Vector2(24, 24) * k), col)
			if _espresso > 0.0:
				_controls.draw_arc(c, rr + 8, -PI * 0.5, -PI * 0.5 + TAU * clampf(_espresso / 10.0, 0.0, 1.0), 48, Color("#ffcf4a"), 6.0)

func _draw_hearts() -> void:
	for i in 3:
		var a := 1.0 if i < _lives else 0.25
		Emote.draw(_hearts, "heart", Vector2(i * 46, 0), 1.0, a, _t)

# ---------- окна ----------
func hide_overlay() -> void:
	_overlay.visible = false
	for ch in _overlay.get_children():
		ch.queue_free()

func _panel(title: String, y: float, h: float) -> void:
	hide_overlay()
	_overlay.visible = true
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.7)
	dim.size = Vector2(720, 1280)
	_overlay.add_child(dim)
	var p := Panel.new()
	p.position = Vector2(40, y)
	p.size = Vector2(640, h)
	p.add_theme_stylebox_override("panel", UiStyle.menu_panel())
	_overlay.add_child(p)
	var l := UiStyle.make_label(title, Vector2(40, y + 18), Vector2(640, 70), 44, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(l, UiStyle.MENU_CREAM, 8)
	l.add_theme_color_override("font_outline_color", Color("#3a1a0c"))
	_overlay.add_child(l)
	_overlay.modulate.a = 0.0
	create_tween().tween_property(_overlay, "modulate:a", 1.0, 0.2)

func _button(text: String, y: float, kind: String, action: Callable, h: float = 84.0, size: int = 32) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(110, y)
	b.size = Vector2(500, h)
	UiStyle.menu_pill(b, kind, size)
	b.pressed.connect(action)
	_overlay.add_child(b)
	return b

func _text(text: String, y: float, size: int = 22, col: Color = Color(0.97, 0.9, 0.78, 0.92)) -> void:
	var l := UiStyle.make_label(text, Vector2(70, y), Vector2(580, 40), size, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # длинное описание — на две строки, а не за край
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.add_theme_color_override("font_color", col)
	_overlay.add_child(l)

## Выбор уровня: закрытые — под замком, у открытых — лучший результат.
func show_levels() -> void:
	controls_on = false
	_panel("Забег бариста", 150, 980)
	_text("Беги, прыгай на недовольных гостей, собирай монеты\nи доберись до двери кофейни", 240, 20)
	for i in RunnerLevels.count():
		var info: Dictionary = RunnerLevels.INFO[i]
		var y := 330.0 + i * 210.0
		var open := i < GameManager.runner_unlocked
		var b := _button("%d. %s" % [i + 1, info["name"]], y, "orange" if open else "dark", level_chosen.emit.bind(i), 96, 34)
		b.disabled = not open
		var best: int = int(GameManager.runner_best.get(str(i), -1))
		var sub: String = info["desc"]
		if not open:
			sub = "Откроется после уровня %d" % i
			var lock := TextureRect.new()
			lock.texture = LockIcon.texture(64)
			lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lock.position = Vector2(126, y + 22)
			lock.size = Vector2(52, 52)
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_overlay.add_child(lock)
		elif best >= 0:
			sub += "\nЛучший результат: %d монет" % best
		_text(sub, y + 102, 19)
	_button("В кофейню", 980, "dark", cafe_pressed.emit, 80, 30)

func show_pause() -> void:
	controls_on = false
	_panel("Пауза", 330, 560)
	_button("Продолжить", 440, "orange", resume_pressed.emit, 92, 36)
	_button("Начать уровень заново", 560, "dark", restart_pressed.emit)
	_button("Уровни", 670, "dark", levels_pressed.emit)
	_button("В кофейню", 780, "dark", cafe_pressed.emit)

## Итоги: прошли уровень или кончились жизни.
func show_result(win: bool, coins: int, total: int, seconds: float, record: bool, has_next: bool) -> void:
	controls_on = false
	_panel("Уровень пройден!" if win else "Смена сорвалась", 300, 640)
	_text("Монеты: %d из %d" % [coins, total], 400, 30, Color("#ffd166"))
	_text("Время: %d:%02d" % [int(seconds) / 60, int(seconds) % 60], 450, 26)
	if record:
		_text("Новый рекорд!", 500, 26, Color("#7cfc9a"))
	var y := 570.0
	if win and has_next:
		_button("Следующий уровень", y, "orange", next_pressed.emit, 92, 34)
		y += 110.0
	elif not win:
		_button("Ещё раз", y, "orange", restart_pressed.emit, 92, 34)
		y += 110.0
	_button("Уровни", y, "dark", levels_pressed.emit)
	_button("В кофейню", y + 100.0, "dark", cafe_pressed.emit)
