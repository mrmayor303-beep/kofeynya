class_name UiStyle
extends RefCounted
## Общие стили интерфейса: шрифт Comfortaa, текстурные панели и кнопки.

const FONT := preload("res://assets/fonts/main_font.tres")
const UI := "res://assets/art/ui/"

static func box(color: Color, radius: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	return s

## Окно диалога в стиле меловой доски.
static func chalk(border: Color = Color("#9a6a3a")) -> StyleBoxFlat:
	var s := box(Color("#26322e"), 14)
	s.set_border_width_all(4)
	s.border_color = border
	return s

static func tex_style(path: String, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load(path)
	s.texture_margin_left = 36.0
	s.texture_margin_right = 36.0
	s.texture_margin_top = 36.0
	s.texture_margin_bottom = 36.0
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	s.modulate_color = tint
	return s

## Тёмно-зелёная панель с золотой рамкой.
static func panel_style() -> StyleBoxTexture:
	return tex_style(UI + "panels/panel_dark.png")

## kind: "green" (меню), "red" (сброс), "dark" (улучшения)
static func style_button(b: Button, kind: String = "green", font_size: int = 28) -> void:
	var base := UI + "buttons/button_%s_" % kind
	b.add_theme_stylebox_override("normal", tex_style(base + "normal.png"))
	b.add_theme_stylebox_override("hover", tex_style(base + "normal.png", Color(1.1, 1.1, 1.1)))
	b.add_theme_stylebox_override("pressed", tex_style(base + "pressed.png"))
	b.add_theme_stylebox_override("disabled", tex_style(base + "disabled.png"))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color("#fffaf0"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color("#e8e0d0"))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55))
	b.add_theme_color_override("font_outline_color", Color("#1a120b"))
	b.add_theme_constant_override("outline_size", 5)
	b.focus_mode = Control.FOCUS_NONE

static func make_label(text: String, pos: Vector2, sz: Vector2, font_size: int = 28, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.add_theme_font_size_override("font_size", font_size)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

# ---------- меню (в стиле макетов: тёмное дерево, медная окантовка) ----------
const MENU_CREAM := Color("#f3e2c6")
const MENU_COPPER := Color("#c88a4a")
const MENU_GLOW := Color("#f3a85a")

static func _flat(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s

## Большая панель содержимого.
static func menu_panel() -> StyleBoxFlat:
	var s := _flat(Color(0.13, 0.08, 0.05, 0.94), Color("#9a6236"), 2, 22)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 12
	s.set_content_margin_all(16)
	return s

## Раздел внутри панели («Звук», «Интерфейс»…).
static func menu_section() -> StyleBoxFlat:
	var s := _flat(Color(0.18, 0.11, 0.07, 0.96), Color("#7a4c2c"), 2, 16)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 14
	return s

## Вкладка: обычная / выбранная (светится медью).
static func menu_tab(selected: bool) -> StyleBoxFlat:
	if selected:
		var s := _flat(Color("#6a3a1a"), MENU_GLOW, 3, 16)
		s.shadow_color = Color(MENU_GLOW, 0.45)
		s.shadow_size = 10
		return s
	return _flat(Color(0.16, 0.1, 0.06, 0.95), Color("#8a5a34"), 2, 16)

## Кнопка-таблетка: "dark" (Назад, обычные), "orange" (главное действие), "red" (удаление).
static func menu_pill(b: Button, kind: String = "dark", font_size: int = 28) -> void:
	var bg := Color("#3a2214")
	var border := MENU_COPPER
	var font := MENU_CREAM
	match kind:
		"orange":
			bg = Color("#d9822f")
			border = Color("#ffd08a")
			font = Color("#2a1408")
		"red":
			bg = Color(0.2, 0.08, 0.06, 0.95)
			border = Color("#e0573f")
			font = Color("#ff8a72")
	var normal := _flat(bg, border, 2, 40)
	normal.shadow_color = Color(0, 0, 0, 0.4)
	normal.shadow_size = 6
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.15)
	pressed.shadow_size = 2
	for st in ["normal", "focus"]:
		b.add_theme_stylebox_override(st, normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, font)
	b.add_theme_color_override("font_outline_color", Color("#1a0d06"))
	b.add_theme_constant_override("outline_size", 4 if kind != "orange" else 0)
	b.focus_mode = Control.FOCUS_NONE

static var _grabber: Texture2D

## Ползунок: тёмная дорожка, кремовая заполненная часть, оранжевый «бегунок».
static func menu_slider(s: HSlider) -> void:
	var track := _flat(Color("#1a0f09"), Color("#5a3a22"), 2, 8)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := _flat(Color("#f3d9a8"), Color("#f3d9a8"), 0, 8)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	if _grabber == null:
		_grabber = _make_grabber(34)
	s.add_theme_icon_override("grabber", _grabber)
	s.add_theme_icon_override("grabber_highlight", _grabber)
	s.focus_mode = Control.FOCUS_NONE

static func _make_grabber(d: int) -> Texture2D:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(d, d) * 0.5
	for y in d:
		for x in d:
			var p := Vector2(x + 0.5, y + 0.5)
			var r := p.distance_to(c)
			var a := clampf(d * 0.5 - r, 0.0, 1.0)
			if a <= 0.0:
				continue
			var col := Color("#2a1a12")
			if r < d * 0.5 - 2.5:
				var light := 1.0 - (p.y / d) * 0.35
				col = Color("#e8954a") * light
				col.a = 1.0
				# косая полоска, как на макете
				if absf((p.x - c.x) + (p.y - c.y)) < 2.2:
					col = Color("#6a3a1c")
			col.a *= a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

## Текст с тёмной обводкой, как на кнопках.
static func outline(l: Label, col: Color, size: int = 6) -> void:
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#2a1a0f"))
	l.add_theme_constant_override("outline_size", size)
