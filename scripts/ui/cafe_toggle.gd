class_name CafeToggle
extends Button
## Переключатель «Вкл / Выкл» в стиле макетов меню: таблетка с кружком.
## Включён — светло-оранжевая, кружок слева, надпись «Вкл»;
## выключен — тёмная, кружок справа, «Выкл». Кружок переезжает плавно.

const ON_BG := Color("#f6c58a")
const ON_BG2 := Color("#e8954a")
const OFF_BG := Color("#3a2418")
const BORDER := Color("#c88a4a")
const KNOB := Color("#6a3a1c")
const TEXT_ON := Color("#3a1f10")
const TEXT_OFF := Color("#e8d6bd")

var _k := 1.0   # 1 — включён, 0 — выключен (с анимацией)

func _init() -> void:
	toggle_mode = true
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(116, 46)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggled.connect(func(_on: bool) -> void: GameManager.haptic(8))

func _ready() -> void:
	_k = 1.0 if button_pressed else 0.0

func _process(delta: float) -> void:
	var target := 1.0 if button_pressed else 0.0
	if not is_equal_approx(_k, target):
		_k = move_toward(_k, target, delta * 7.0)
		queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var h := r.size.y
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(h * 0.5))
	sb.bg_color = OFF_BG.lerp(ON_BG, _k)
	sb.border_color = BORDER
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	draw_style_box(sb, r)
	# лёгкий градиент на включённой таблетке
	if _k > 0.01:
		var g := StyleBoxFlat.new()
		g.set_corner_radius_all(int(h * 0.5) - 3)
		g.bg_color = Color(ON_BG2, 0.55 * _k)
		draw_style_box(g, Rect2(3, h * 0.55, r.size.x - 6, h * 0.45 - 3))
	var knob_x := lerpf(r.size.x - h * 0.5, h * 0.5, _k)
	draw_circle(Vector2(knob_x, h * 0.5), h * 0.36, Color("#2a1a12"))
	draw_circle(Vector2(knob_x, h * 0.5), h * 0.32, KNOB.lerp(Color("#d07a34"), _k * 0.6))
	draw_circle(Vector2(knob_x - h * 0.1, h * 0.38), h * 0.09, Color(1, 1, 1, 0.35))
	var font: Font = UiStyle.FONT
	var txt := "Вкл" if _k >= 0.5 else "Выкл"
	var col := TEXT_OFF.lerp(TEXT_ON, _k)
	var fs := 20
	var tx := h * 0.95 if _k >= 0.5 else 10.0
	var tw := r.size.x - h - 6.0
	draw_string(font, Vector2(tx, h * 0.5 + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, tw, fs, col)
