extends CanvasLayer
## Настройки в стиле макетов: вывеска «Настройки», вкладки с иконками, разделы
## на тёмном дереве с медной окантовкой, переключатели-таблетки и ползунки.
## Вкладки: Общие (игра, сохранение), Звук, Графика (яркость/контраст/насыщенность,
## эффекты), Другое (достижения, главное меню, удаление прогресса).
## Всё, что здесь есть, реально работает и сохраняется.

const MENU := "res://assets/art/ui/menu/"
const TABS := [
	["general", "Общие", "icon_general.png"],
	["sound", "Звук", "icon_sound.png"],
	["graphics", "Графика", "icon_graphics.png"],
	["other", "Другое", "icon_other.png"],
]

var _root: Control
var _panel: PanelContainer
var _pages := {}
var _tab_buttons := {}
var _current := ""
var _was_paused := false
var _sliders := {}
var _toggles := {}
var _ach: RichTextLabel
var _best: Label
var _reset: Button
var _confirm := false
var _anim: Tween

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.size = Vector2(720, 1280)
	_root.pivot_offset = Vector2(360, 640)
	add_child(_root)
	var bg := TextureRect.new()
	bg.texture = load(MENU + "cafe_bg_blur.jpg")
	bg.size = Vector2(720, 1280)
	bg.position = Vector2(0, 0)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	_root.add_child(bg)
	var footer := TextureRect.new()
	footer.texture = load(MENU + "footer.png")
	footer.position = Vector2(320, 1058)
	footer.size = Vector2(400, 222)
	footer.stretch_mode = TextureRect.STRETCH_SCALE
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(footer)
	var header := TextureRect.new()
	header.texture = load(MENU + "header.png")
	header.size = Vector2(720, 190)
	header.stretch_mode = TextureRect.STRETCH_SCALE
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(header)
	_build_tabs()
	_panel = PanelContainer.new()
	_panel.position = Vector2(20, 318)
	_panel.size = Vector2(680, 780)
	_panel.add_theme_stylebox_override("panel", UiStyle.menu_panel())
	_root.add_child(_panel)
	_pages["general"] = _page_general()
	_pages["sound"] = _page_sound()
	_pages["graphics"] = _page_graphics()
	_pages["other"] = _page_other()
	for id in _pages:
		_panel.add_child(_pages[id])
	var back := Button.new()
	back.text = "←  Назад"
	back.position = Vector2(24, 1126)
	back.size = Vector2(250, 84)
	UiStyle.menu_pill(back, "dark", 34)
	back.pressed.connect(close)
	_root.add_child(back)
	_show_tab("general", false)
	SignalBus.settings_requested.connect(open)

# ---------- вкладки ----------
func _build_tabs() -> void:
	for i in TABS.size():
		var t: Array = TABS[i]
		var b := Button.new()
		b.text = t[1]
		b.icon = load(MENU + t[2])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 46)
		b.position = Vector2(20 + i * 172, 196)
		b.size = Vector2(164, 112)
		b.pivot_offset = b.size * 0.5
		b.add_theme_font_size_override("font_size", 24)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, UiStyle.MENU_CREAM)
		b.add_theme_color_override("icon_normal_color", UiStyle.MENU_CREAM)
		b.focus_mode = Control.FOCUS_NONE
		var id: String = t[0]
		b.pressed.connect(func() -> void: _show_tab(id, true))
		_root.add_child(b)
		_tab_buttons[id] = b

func _show_tab(id: String, animate: bool) -> void:
	if id == _current and animate:
		return
	_current = id
	for tid in _tab_buttons:
		var b: Button = _tab_buttons[tid]
		var st := UiStyle.menu_tab(tid == id)
		for s in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, st)
	for pid in _pages:
		_pages[pid].visible = pid == id
	if animate:
		SignalBus.sfx_requested.emit("click")
		var page: Control = _pages[id]
		page.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(page, "modulate:a", 1.0, 0.18)
		var b: Button = _tab_buttons[id]
		b.scale = Vector2(1.08, 1.08)
		tw.parallel().tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------- строительные блоки ----------
func _page() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	return v

func _section(page: VBoxContainer, title: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiStyle.menu_section())
	page.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 30)
	UiStyle.outline(l, UiStyle.MENU_CREAM, 5)
	v.add_child(l)
	var line := ColorRect.new()
	line.color = Color("#7a4c2c")
	line.custom_minimum_size = Vector2(0, 2)
	v.add_child(line)
	return v

func _row(sec: VBoxContainer, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, 50)
	h.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 23)
	l.add_theme_color_override("font_color", UiStyle.MENU_CREAM)
	h.add_child(l)
	sec.add_child(h)
	return h

func _toggle(sec: VBoxContainer, text: String, key: String, on_change: Callable) -> void:
	var h := _row(sec, text)
	var t := CafeToggle.new()
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.toggled.connect(on_change)
	h.add_child(t)
	_toggles[key] = t

func _slider(sec: VBoxContainer, text: String, key: String, lo: float, hi: float, on_change: Callable) -> void:
	var h := _row(sec, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.custom_minimum_size = Vector2(250, 40)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.menu_slider(s)
	var val := Label.new()
	val.custom_minimum_size = Vector2(78, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.add_theme_font_size_override("font_size", 22)
	val.add_theme_color_override("font_color", UiStyle.MENU_CREAM)
	s.value_changed.connect(_on_slider.bind(val, on_change))
	h.add_child(s)
	h.add_child(val)
	_sliders[key] = [s, val]

func _on_slider(v: float, val: Label, on_change: Callable) -> void:
	val.text = "%d%%" % roundi(v * 100.0)
	on_change.call(v)

func _reset_picture() -> void:
	for k in ["brightness", "contrast", "saturation"]:
		var arr: Array = _sliders[k]
		(arr[0] as HSlider).value = 1.0

func _to_main_menu() -> void:
	close()
	SignalBus.main_menu_requested.emit()

# ---------- страницы ----------
func _page_general() -> VBoxContainer:
	var p := _page()
	var game := _section(p, "Игра")
	_toggle(game, "Подсказки для новичков", "hints", func(v: bool) -> void: GameManager.set_option("hints", v))
	_toggle(game, "Уведомления о событиях", "notifications", func(v: bool) -> void: GameManager.set_option("notifications", v))
	_toggle(game, "Показывать прибыль «+N»", "profit_popups", func(v: bool) -> void: GameManager.set_option("profit_popups", v))
	_toggle(game, "Вибрация при касаниях", "vibration", GameManager.set_vibration)
	var save := _section(p, "Сохранение")
	var h := _row(save, "Прогресс сохраняется сам — после каждой продажи и при выходе")
	(h.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(h.get_child(0) as Label).add_theme_font_size_override("font_size", 20)
	var hb := _row(save, "Рекорд")
	_best = Label.new()
	_best.add_theme_font_size_override("font_size", 23)
	UiStyle.outline(_best, Color("#ffd166"), 4)
	hb.add_child(_best)
	return p

func _page_sound() -> VBoxContainer:
	var p := _page()
	var s := _section(p, "Звук")
	_slider(s, "Общая громкость", "master", 0.0, 1.0, GameManager.set_volume)
	_slider(s, "Музыка", "music", 0.0, 1.0, GameManager.set_music_volume)
	_slider(s, "Звуки (эффекты)", "sfx", 0.0, 1.0, GameManager.set_sfx_volume)
	_toggle(s, "Выключить звук", "muted", GameManager.set_muted)
	return p

func _page_graphics() -> VBoxContainer:
	var p := _page()
	var img := _section(p, "Изображение")
	_slider(img, "Яркость", "brightness", 0.5, 1.5, func(v: float) -> void: GameManager.set_option("brightness", v))
	_slider(img, "Контрастность", "contrast", 0.5, 1.5, func(v: float) -> void: GameManager.set_option("contrast", v))
	_slider(img, "Насыщенность", "saturation", 0.0, 1.5, func(v: float) -> void: GameManager.set_option("saturation", v))
	var reset := Button.new()
	reset.text = "Вернуть как было"
	UiStyle.menu_pill(reset, "dark", 22)
	reset.custom_minimum_size = Vector2(0, 54)
	reset.pressed.connect(_reset_picture)
	img.add_child(reset)
	var fx := _section(p, "Эффекты")
	_toggle(fx, "Пар и брызги", "effects", func(v: bool) -> void: GameManager.set_option("effects", v))
	_toggle(fx, "Тряска экрана при ошибке", "shake", func(v: bool) -> void: GameManager.set_option("shake", v))
	_toggle(fx, "Смена дня и ночи", "day_night", func(v: bool) -> void: GameManager.set_option("day_night", v))
	return p

func _page_other() -> VBoxContainer:
	var p := _page()
	var a := _section(p, "Достижения")
	_ach = RichTextLabel.new()
	_ach.bbcode_enabled = true
	_ach.fit_content = true
	_ach.scroll_active = false
	_ach.custom_minimum_size = Vector2(0, 250)
	_ach.add_theme_font_size_override("normal_font_size", 19)
	a.add_child(_ach)
	var misc := _section(p, "Прочее")
	var about := _row(misc, "Кофейня · Godot 4 · для ОС «Аврора»")
	(about.get_child(0) as Label).add_theme_font_size_override("font_size", 20)
	var menu := Button.new()
	menu.text = "Главное меню"
	UiStyle.menu_pill(menu, "dark", 24)
	menu.custom_minimum_size = Vector2(0, 60)
	menu.pressed.connect(_to_main_menu)
	misc.add_child(menu)
	_reset = Button.new()
	_reset.text = "Удалить прогресс"
	UiStyle.menu_pill(_reset, "red", 24)
	_reset.custom_minimum_size = Vector2(0, 60)
	_reset.pressed.connect(_on_reset)
	misc.add_child(_reset)
	return p

# ---------- открыть / закрыть ----------
func _sync() -> void:
	var vals := {"master": GameManager.volume, "music": GameManager.music_volume, "sfx": GameManager.sfx_volume,
		"brightness": GameManager.brightness, "contrast": GameManager.contrast, "saturation": GameManager.saturation}
	for k in vals:
		var arr: Array = _sliders[k]
		(arr[0] as HSlider).set_value_no_signal(vals[k])
		(arr[1] as Label).text = "%d%%" % roundi(float(vals[k]) * 100.0)
	var flags := {"hints": GameManager.hints, "notifications": GameManager.notifications,
		"profit_popups": GameManager.profit_popups, "vibration": GameManager.vibration,
		"muted": GameManager.muted, "effects": GameManager.effects, "shake": GameManager.shake,
		"day_night": GameManager.day_night}
	for k in flags:
		(_toggles[k] as CafeToggle).set_pressed_no_signal(flags[k])
	_best.text = "%d гостей" % GameManager.best_served
	# полученные — золотой звездой, ещё закрытые — под замком с условием
	_ach.clear()
	for a in GameManager.ACHIEVEMENTS:
		if GameManager.achievements.has(a["name"]):
			_ach.append_text("[color=#ffd166]★ %s[/color]\n" % a["name"])
		else:
			_ach.add_image(LockIcon.texture(64), 20, 20, Color(1, 1, 1, 0.85), INLINE_ALIGNMENT_CENTER)
			_ach.append_text(" [color=#a8907a]%s — %s[/color]\n" % [a["name"], a["desc"]])
	_confirm = false
	_reset.text = "Удалить прогресс"

func open() -> void:
	_sync()
	_was_paused = get_tree().paused
	visible = true
	get_tree().paused = true
	# окно «выезжает»: вкладки и панель с лёгкой пружинкой
	if _anim:
		_anim.kill()
	_root.modulate.a = 0.0
	_root.scale = Vector2(0.94, 0.94)
	_anim = create_tween()
	_anim.tween_property(_root, "modulate:a", 1.0, 0.18)
	_anim.parallel().tween_property(_root, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func close() -> void:
	if _anim:
		_anim.kill()
	_anim = create_tween()
	_anim.tween_property(_root, "modulate:a", 0.0, 0.14)
	_anim.tween_callback(func() -> void: visible = false)
	get_tree().paused = _was_paused
	GameManager.save_game()

func _on_reset() -> void:
	if not _confirm:
		_confirm = true
		_reset.text = "Точно удалить? Нажмите ещё раз"
		return
	GameManager.reset_progress()
	close()
