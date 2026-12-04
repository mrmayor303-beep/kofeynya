extends CanvasLayer
## Главное меню: зал кофейни, название «Кофейня» на стойке, кнопки «Играть» и
## «Настройки», рекорд. Пар над кофемашиной, кнопка «Играть» мягко «дышит».
## Показывается при запуске (игра стоит на паузе) и из настроек («Главное меню»).

const MENU := "res://assets/art/ui/menu/"

var _root: Control
var _play: Button
var _settings: Button
var _modes_btn: Button
var _modes: Control
var _best: Label
var _steam := CPUParticles2D.new()
var _t := 0.0
var _anim: Tween

func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.size = Vector2(720, 1280)
	add_child(_root)
	var bg := TextureRect.new()
	bg.texture = load(MENU + "cafe_bg.jpg")
	bg.size = Vector2(720, 1280)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	_root.add_child(bg)
	# снизу темнее — чтобы кнопки читались на картине
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(0.08, 0.04, 0.02, 0.0), Color(0.08, 0.04, 0.02, 0.85)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	shade.texture = gt
	shade.position = Vector2(0, 760)
	shade.size = Vector2(720, 520)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	_setup_steam()
	# название — на деревянной стойке (на картине зала вывески с текстом нет)
	var title := UiStyle.make_label("Кофейня", Vector2(0, 736), Vector2(720, 120), 92, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(title, Color("#fff1d6"), 14)
	title.add_theme_color_override("font_outline_color", Color("#4a2412"))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.pivot_offset = title.size * 0.5
	_root.add_child(title)
	var card := Panel.new()
	card.position = Vector2(110, 880)
	card.size = Vector2(500, 330)
	var cs := UiStyle.menu_panel()
	cs.bg_color.a = 0.82
	card.add_theme_stylebox_override("panel", cs)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(card)
	_play = Button.new()
	_play.text = "Играть"
	_play.position = Vector2(150, 898)
	_play.size = Vector2(420, 94)
	_play.pivot_offset = _play.size * 0.5
	UiStyle.menu_pill(_play, "orange", 44)
	_play.pressed.connect(_on_play)
	_root.add_child(_play)
	_settings = Button.new()
	_settings.text = "Настройки"
	_settings.position = Vector2(150, 1084)
	_settings.size = Vector2(420, 70)
	_settings.pivot_offset = _settings.size * 0.5
	UiStyle.menu_pill(_settings, "dark", 32)
	_settings.pressed.connect(func() -> void: SignalBus.settings_requested.emit())
	_root.add_child(_settings)
	# «Режимы»: обычная кофейня или платформер «Забег бариста»
	_modes_btn = Button.new()
	_modes_btn.text = "Режимы"
	_modes_btn.position = Vector2(150, 1006)
	_modes_btn.size = Vector2(420, 70)
	_modes_btn.pivot_offset = _modes_btn.size * 0.5
	UiStyle.menu_pill(_modes_btn, "dark", 32)
	_modes_btn.pressed.connect(_open_modes)
	_root.add_child(_modes_btn)
	_best = UiStyle.make_label("", Vector2(110, 1160), Vector2(500, 40), 22, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(_best, Color("#ffd166"), 5)
	_root.add_child(_best)
	var hint := UiStyle.make_label("Готовьте кофе, пока гости не заскучали", Vector2(40, 1220), Vector2(640, 36), 20, HORIZONTAL_ALIGNMENT_CENTER)
	hint.add_theme_color_override("font_color", Color(0.97, 0.9, 0.78, 0.8))
	_root.add_child(hint)
	_build_modes()
	SignalBus.main_menu_requested.connect(show_menu)
	show_menu.call_deferred()

## Окно «Режимы»: две карточки — «Кофейня» и «Забег бариста».
func _build_modes() -> void:
	_modes = Control.new()
	_modes.size = Vector2(720, 1280)
	_modes.visible = false
	_root.add_child(_modes)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.72)
	dim.size = Vector2(720, 1280)
	_modes.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(50, 300)
	panel.size = Vector2(620, 700)
	panel.add_theme_stylebox_override("panel", UiStyle.menu_panel())
	_modes.add_child(panel)
	var title := UiStyle.make_label("Режимы", Vector2(50, 318), Vector2(620, 70), 48, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(title, UiStyle.MENU_CREAM, 8)
	title.add_theme_color_override("font_outline_color", Color("#3a1a0c"))
	_modes.add_child(title)
	_mode_card("Кофейня", "Обслуживайте гостей: рецепты, запасы, аренда, дни", 410, "orange", _start_cafe)
	_mode_card("Забег бариста", "Бегайте и прыгайте: монеты, ящики с зёрнами,\nнедовольные гости, лужи кофе — 3 уровня", 640, "dark", _start_runner)
	var back := Button.new()
	back.text = "Назад"
	back.position = Vector2(210, 890)
	back.size = Vector2(300, 74)
	UiStyle.menu_pill(back, "dark", 30)
	back.pressed.connect(func() -> void: _modes.visible = false)
	_modes.add_child(back)

func _mode_card(caption: String, desc: String, y: float, kind: String, action: Callable) -> void:
	var b := Button.new()
	b.text = caption
	b.position = Vector2(90, y)
	b.size = Vector2(540, 120)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.menu_pill(b, kind, 40)
	b.pressed.connect(action)
	_modes.add_child(b)
	var d := UiStyle.make_label(desc, Vector2(70, y + 126), Vector2(580, 90), 20, HORIZONTAL_ALIGNMENT_CENTER)
	d.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	d.add_theme_color_override("font_color", Color(0.97, 0.9, 0.78, 0.9))
	_modes.add_child(d)

func _open_modes() -> void:
	SignalBus.sfx_requested.emit("click")
	_modes.visible = true
	_modes.modulate.a = 0.0
	create_tween().tween_property(_modes, "modulate:a", 1.0, 0.2)

func _start_cafe() -> void:
	_modes.visible = false
	_on_play()

## Платформер — отдельная сцена; обратно в кофейню — через меню паузы платформера.
func _start_runner() -> void:
	SignalBus.sfx_requested.emit("bell")
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/runner/runner.tscn")

## Пар над кофемашиной на картине (слева, за стойкой).
func _setup_steam() -> void:
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var soft := GradientTexture2D.new()
	soft.gradient = gr
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.0)])
	_steam.texture = soft
	_steam.color_ramp = fade
	_steam.amount = 10
	_steam.lifetime = 2.2
	_steam.direction = Vector2(0, -1)
	_steam.spread = 12.0
	_steam.gravity = Vector2(4, -10)
	_steam.initial_velocity_min = 14.0
	_steam.initial_velocity_max = 26.0
	_steam.scale_amount_min = 0.3
	_steam.scale_amount_max = 0.55
	_steam.position = Vector2(157, 548)
	_root.add_child(_steam)

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var k := 1.0 + 0.035 * sin(_t * 3.2)
	_play.scale = Vector2(k, k)

func show_menu() -> void:
	if not is_inside_tree():
		return  # уже ушли в другой режим, пока ждали показа меню
	visible = true
	get_tree().paused = true
	_best.text = "Рекорд: %d гостей" % GameManager.best_served if GameManager.best_served > 0 else "Первая смена — удачи!"
	_steam.emitting = true
	if _anim:
		_anim.kill()
	_root.modulate.a = 0.0
	_modes.visible = false
	_play.position.y = 950.0
	_modes_btn.position.y = 1050.0
	_settings.position.y = 1130.0
	_anim = create_tween()
	_anim.tween_property(_root, "modulate:a", 1.0, 0.35)
	_anim.parallel().tween_property(_play, "position:y", 898.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim.parallel().tween_property(_modes_btn, "position:y", 1006.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim.parallel().tween_property(_settings, "position:y", 1084.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_play() -> void:
	SignalBus.sfx_requested.emit("bell")
	GameManager.haptic(20)
	_play.disabled = true
	if _anim:
		_anim.kill()
	_anim = create_tween()
	_anim.tween_property(_play, "scale", Vector2(1.12, 1.12), 0.08)
	_anim.tween_property(_root, "modulate:a", 0.0, 0.35)
	_anim.tween_callback(_start_game)

func _start_game() -> void:
	visible = false
	_steam.emitting = false
	_play.disabled = false
	get_tree().paused = false
