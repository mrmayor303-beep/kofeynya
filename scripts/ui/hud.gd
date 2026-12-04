extends CanvasLayer
## Верхняя панель, текущий заказ, кнопки ингредиентов и выпечки, всплывающие сообщения.
## Анимации: кнопки пружинят и срабатывают сразу при касании, счётчик монет
## «докручивается», монеты летят от клиента в копилку, сообщения идут очередью
## и не перекрывают друг друга.

## Портрет бариста в панели заказа. Настроение показывает значок рядом (см. _on_mood).
const BARISTA_FACE := preload("res://assets/art/characters/portraits/barista_face.png")
const FACES := {
	"neutral": BARISTA_FACE,
	"smile": preload("res://assets/art/characters/portraits/barista_happy.png"),
	"surprise": BARISTA_FACE,
	"sad": preload("res://assets/art/characters/portraits/barista_sad.png"),
}
const MOOD_EMOTES := {"smile": "sparkle", "surprise": "excl", "sad": "drop"}
const KEYS := ["c", "m", "s", "p"]
const BTN := {"c": "coffee", "m": "milk", "s": "syrup"}
const UI := "res://assets/art/ui/"
const GOLD := Color("#ffd166")
const CREAM := Color("#f7efdc")
const TOAST_Y := 152.0
const BTN_Y := 1068.0
const COIN_TARGET := Vector2(39, 29)  # центр иконки монеты
## Пока обслужено меньше клиентов, следующая нужная кнопка мягко подсвечивается
const HINT_UNTIL := 12
const MAX_TOASTS := 4

var _coins: Label
var _rating: Label
var _clients: Label
var _title: Label
var _steps: RichTextLabel
var _station: BrewStation
var _mood_node := Node2D.new()
var _mood_kind := ""
var _mood_left := 0.0
var _mood_a := 0.0
var _toast: Label
var _combo: Label
var _rush: Label
var _phase: Label
var _flash: ColorRect
var _face: TextureRect
var _coin_icon: TextureRect
var _star_icon: TextureRect
var _coin_tex: Texture2D
var _buttons: Array[BaseButton] = []
var _btn_scale_tw := {}
var _btn_fx_tw := {}
var _btn_shake_tw := {}
var _pop_tw := {}
var _tween: Tween
var _face_tween: Tween
var _flash_tween: Tween
var _coins_tween: Tween
var _combo_tween: Tween
var _shake_tween: Tween
var _coins_shown := 0.0
var _toasts: Array[String] = []
var _toast_busy := false
var _last_cust: Customer = null
var _last_combo := 0
var _last_rating := -1.0
var _last_served := -1
var _hint_key := ""
var _t := 0.0
## Склад на кнопках: остаток порций, надпись «Пусто / Пополняю…», полоска пополнения
var _badges := {}
var _overs := {}
var _fills := {}
var _locks := {}
var _last_progress := 0
var _last_brewing := false

func _ready() -> void:
	_build()
	_set_coins(float(GameManager.coins))
	_on_rating(GameManager.rating, GameManager.served)
	_on_order(null, 0, false)
	_on_combo(GameManager.combo)
	_on_rush(GameManager.rush_left)
	_set_phase_text()
	for k in KEYS:
		_refresh_stock(k)
	SignalBus.stock_changed.connect(func(k: String, _left: int) -> void: _refresh_stock(k))
	SignalBus.restock_changed.connect(func(k: String, _r: float) -> void: _refresh_stock(k))
	SignalBus.levels_changed.connect(_refresh_all_stock)
	SignalBus.progress_reset.connect(_refresh_all_stock)
	SignalBus.day_started.connect(func(_d: int) -> void:
		_set_phase_text()
		_pop(_phase, 1.4, 0.45))
	SignalBus.coins_changed.connect(_on_coins)
	SignalBus.rating_changed.connect(_on_rating)
	SignalBus.order_changed.connect(_on_order)
	SignalBus.toast_requested.connect(_show_toast)
	SignalBus.barista_mood.connect(_on_mood)
	SignalBus.combo_changed.connect(_on_combo)
	SignalBus.rush_changed.connect(_on_rush)
	SignalBus.phase_changed.connect(_on_phase)
	SignalBus.ingredient_ok.connect(_on_ok)
	SignalBus.ingredient_wrong.connect(_on_wrong)
	SignalBus.flash_requested.connect(_on_flash)
	SignalBus.coins_fly.connect(_on_coins_fly)

func _icon(file: String, pos: Vector2, sz: float) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # сначала режимы, потом размер
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = load(file)
	t.position = pos
	t.size = Vector2(sz, sz)
	t.pivot_offset = t.size * 0.5
	return t

func _build() -> void:
	# верхняя панель: монеты, рейтинг, клиенты
	var top := Panel.new()
	top.position = Vector2(8, 6)
	top.size = Vector2(452, 88)
	top.add_theme_stylebox_override("panel", UiStyle.panel_style())
	add_child(top)
	_coin_icon = _icon(UI + "icons/icon_coin.png", Vector2(22, 12), 34)
	_coin_tex = _coin_icon.texture
	add_child(_coin_icon)
	_coins = UiStyle.make_label("", Vector2(66, 8), Vector2(380, 42), 28)
	UiStyle.outline(_coins, GOLD)
	add_child(_coins)
	_star_icon = _icon(UI + "icons/icon_star.png", Vector2(22, 52), 32)
	add_child(_star_icon)
	_rating = UiStyle.make_label("", Vector2(66, 48), Vector2(210, 40), 24)
	UiStyle.outline(_rating, CREAM, 5)
	add_child(_rating)
	add_child(_icon(UI + "icons/icon_people.png", Vector2(290, 52), 32))
	_clients = UiStyle.make_label("", Vector2(328, 48), Vector2(120, 40), 24)
	UiStyle.outline(_clients, CREAM, 5)
	add_child(_clients)
	var menu := Button.new()
	menu.text = "Меню"
	menu.position = Vector2(472, 10)
	menu.size = Vector2(240, 78)
	UiStyle.style_button(menu, "green", 32)
	menu.pressed.connect(func() -> void: SignalBus.settings_requested.emit())
	add_child(menu)

	# панель заказа
	var panel := Panel.new()
	panel.position = Vector2(15, 958)
	panel.size = Vector2(690, 100)
	panel.add_theme_stylebox_override("panel", UiStyle.panel_style())
	# касание по панели — подсмотреть выученный рецепт (комбо сгорает)
	panel.gui_input.connect(_on_panel_input)
	add_child(panel)
	var frame := Panel.new()
	frame.position = Vector2(28, 967)
	frame.size = Vector2(82, 82)
	frame.add_theme_stylebox_override("panel", UiStyle.chalk())
	add_child(frame)
	_face = TextureRect.new()
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # иначе рамка раздувается до размера картинки
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.texture = FACES["neutral"]
	_face.position = Vector2(32, 971)
	_face.size = Vector2(74, 74)
	add_child(_face)
	_title = UiStyle.make_label("", Vector2(116, 964), Vector2(492, 36), 24, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_title)
	_steps = RichTextLabel.new()
	_steps.bbcode_enabled = true
	_steps.scroll_active = false
	_steps.autowrap_mode = TextServer.AUTOWRAP_OFF
	_steps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steps.position = Vector2(116, 1006)
	_steps.size = Vector2(492, 40)
	_steps.pivot_offset = Vector2(246, 20)
	add_child(_steps)
	_set_steps_font(24)
	# справа — чашка, которая наполняется по шагам рецепта (раньше стояла на стойке,
	# но крупные клиенты её загораживали)
	var cup_frame := Panel.new()
	cup_frame.position = Vector2(612, 967)
	cup_frame.size = Vector2(82, 82)
	cup_frame.add_theme_stylebox_override("panel", UiStyle.chalk())
	add_child(cup_frame)
	_station = BrewStation.new()
	_station.position = Vector2(653, 1040)
	add_child(_station)
	_mood_node.position = Vector2(102, 976)
	_mood_node.draw.connect(_draw_mood)
	add_child(_mood_node)

	# кнопки: кофе, молоко, сироп (графика из вашего макета) и выпечка
	for i in KEYS.size():
		var k: String = KEYS[i]
		var b: BaseButton
		if k == "p":
			var pb := Button.new()
			pb.text = "Выпечка"
			UiStyle.style_button(pb, "pastry", 26)
			b = pb
		else:
			var base: String = UI + "buttons/button_ing_%s_" % BTN[k]
			var tb := TextureButton.new()
			tb.ignore_texture_size = true
			tb.stretch_mode = TextureButton.STRETCH_SCALE
			tb.texture_normal = load(base + "normal.png")
			tb.texture_hover = tb.texture_normal
			tb.texture_pressed = load(base + "pressed.png")
			tb.texture_disabled = load(base + "disabled.png")
			b = tb
		b.position = Vector2(12 + i * 176, BTN_Y)
		b.size = Vector2(168, 80)
		b.pivot_offset = b.size * 0.5
		b.focus_mode = Control.FOCUS_NONE
		# срабатывает в момент касания, а не при отпускании — быстрые тапы не теряются
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.pressed.connect(func() -> void: SignalBus.ingredient_pressed.emit(k))
		b.button_down.connect(_on_btn_down.bind(b))
		b.button_up.connect(_on_btn_up.bind(b))
		add_child(b)
		_buttons.append(b)
		_add_stock_widgets(k, b)

	# комбо, время суток, час пик
	_combo = UiStyle.make_label("", Vector2(15, 102), Vector2(175, 42), 26, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(_combo, GOLD, 5)
	_combo.add_theme_stylebox_override("normal", UiStyle.box(Color(0, 0, 0, 0.55), 14))
	add_child(_combo)
	_phase = UiStyle.make_label("", Vector2(240, 102), Vector2(240, 42), 24, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(_phase, CREAM, 4)
	_phase.add_theme_stylebox_override("normal", UiStyle.box(Color(0, 0, 0, 0.45), 14))
	add_child(_phase)
	_rush = UiStyle.make_label("", Vector2(520, 102), Vector2(190, 42), 24, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(_rush, Color("#ffb4a8"), 5)
	_rush.add_theme_stylebox_override("normal", UiStyle.box(Color(0, 0, 0, 0.55), 14))
	add_child(_rush)
	_toast = UiStyle.make_label("", Vector2(40, TOAST_Y), Vector2(640, 56), 24, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.add_theme_stylebox_override("normal", UiStyle.box(Color(0, 0, 0, 0.75), 24))
	_toast.pivot_offset = _toast.size * 0.5
	_toast.modulate.a = 0.0
	add_child(_toast)
	# вспышка фотоаппарата блогера
	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.size = Vector2(720, 1280)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	add_child(_flash)

func _process(delta: float) -> void:
	_t += delta
	_mood_left = maxf(0.0, _mood_left - delta)
	_mood_a = move_toward(_mood_a, 1.0 if _mood_left > 0.0 else 0.0, delta * 5.0)
	_mood_node.queue_redraw()
	# мягкая подсветка следующей нужной кнопки (для новичков)
	for i in _buttons.size():
		var b := _buttons[i]
		var glow := 0.0
		if KEYS[i] == _hint_key and not b.disabled:
			glow = 0.5 + 0.5 * sin(_t * 6.0)
		# без гостя кнопки приглушены: касание лишь доливает запас
		var base := Color.WHITE if (_last_cust != null and is_instance_valid(_last_cust)) else Color(0.78, 0.78, 0.78)
		if KEYS[i] == "p" and not GameManager.pastry_unlocked():
			base = Color(0.62, 0.62, 0.62)  # под замком
		b.self_modulate = base.lerp(Color(1.3, 1.25, 1.05), glow * 0.6)
	# последние секунды часа пик мигают
	if _rush.visible:
		_rush.self_modulate.a = 0.55 + 0.45 * sin(_t * 10.0) if GameManager.rush_left < 5.0 else 1.0
	# рейтинг ниже 1 — опасно: на нуле кофейня закроется
	if GameManager.rating < 1.0 and not GameManager.is_over:
		var k := 0.5 + 0.5 * sin(_t * 8.0)
		_rating.self_modulate = Color.WHITE.lerp(Color(1.0, 0.4, 0.35), k)
		_star_icon.rotation = sin(_t * 30.0) * 0.12 * k
	else:
		_rating.self_modulate = Color.WHITE
		_star_icon.rotation = 0.0

# ---------- анимации-помощники ----------
func _make_tween(store: Dictionary, key: Object) -> Tween:
	var old: Tween = store.get(key)
	if old != null:
		old.kill()
	var tw := create_tween()
	store[key] = tw
	return tw

## «Пружинка»: элемент резко увеличивается и мягко возвращается к обычному размеру.
func _pop(c: Control, amount: float = 1.25, time: float = 0.3) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(amount, amount)
	var tw := _make_tween(_pop_tw, c)
	tw.tween_property(c, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_btn_down(b: BaseButton) -> void:
	var tw := _make_tween(_btn_scale_tw, b)
	tw.tween_property(b, "scale", Vector2(0.88, 0.88), 0.06).set_ease(Tween.EASE_OUT)

func _on_btn_up(b: BaseButton) -> void:
	var tw := _make_tween(_btn_scale_tw, b)
	tw.tween_property(b, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------- значения ----------
func _set_coins(x: float) -> void:
	_coins_shown = x
	_coins.text = "Монеты: %d" % roundi(x)

## Счётчик монет плавно «докручивается» до нового значения.
func _on_coins(v: int) -> void:
	if _coins_tween:
		_coins_tween.kill()
	var up := float(v) > _coins_shown
	_coins_tween = create_tween()
	var m := _coins_tween.tween_method(_set_coins, _coins_shown, float(v), 0.7 if up else 0.35)
	m.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not up and float(v) < _coins_shown:
		# потеря или покупка: короткая красная вспышка
		_coins.modulate = Color(1.0, 0.5, 0.45)
		_coins_tween.parallel().tween_property(_coins, "modulate", Color.WHITE, 0.35)

func _on_rating(r: float, served: int) -> void:
	_rating.text = "Рейтинг %s" % ("%.1f" % r).replace(".", ",")
	_refresh_stock("p")  # выпечка открывается по числу гостей
	_clients.text = str(served)
	if _last_rating >= 0.0 and absf(r - _last_rating) > 0.001:
		_pop(_star_icon, 1.4 if r > _last_rating else 0.7, 0.35)
	if _last_served >= 0 and served != _last_served:
		_pop(_clients, 1.3)
	_last_rating = r
	_last_served = served

func _on_combo(c: int) -> void:
	if c > 1:
		if _combo_tween:
			_combo_tween.kill()
		_combo.visible = true
		_combo.modulate.a = 1.0
		_combo.text = "Комбо ×%d" % c
		if c > _last_combo:
			_pop(_combo, 1.35, 0.35)
	elif _combo.visible:
		if _last_combo > 1:
			# комбо сорвалось: надпись краснеет и тает
			if _combo_tween:
				_combo_tween.kill()
			_combo.modulate = Color(1.0, 0.45, 0.4, 1.0)
			_combo_tween = create_tween()
			_combo_tween.tween_property(_combo, "modulate:a", 0.0, 0.45)
			_combo_tween.tween_callback(_hide_combo)
		else:
			_combo.visible = false
	_last_combo = c

func _hide_combo() -> void:
	_combo.visible = false
	_combo.modulate = Color.WHITE

func _on_rush(left: float) -> void:
	var was := _rush.visible
	_rush.visible = left > 0.0
	_rush.text = "Час пик %d с" % ceili(left)
	if _rush.visible and not was:
		_pop(_rush, 1.4, 0.4)

func _on_phase(_p: String) -> void:
	_set_phase_text()
	_pop(_phase, 1.3, 0.4)

func _set_phase_text() -> void:
	_phase.text = "День %d · %s" % [GameManager.day, GameManager.PHASE_NAMES.get(GameManager.phase, "")]

# ---------- склад на кнопках ----------
func _add_stock_widgets(k: String, b: BaseButton) -> void:
	# остаток порций — кружок в правом верхнем углу кнопки
	var badge := UiStyle.make_label("", Vector2(b.size.x - 46, -12), Vector2(52, 32), 20, HORIZONTAL_ALIGNMENT_CENTER)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_stylebox_override("normal", UiStyle.box(Color(0.12, 0.07, 0.04, 0.9), 16))
	UiStyle.outline(badge, CREAM, 4)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(badge)
	_badges[k] = badge
	# «Пусто — долить» / «Пополняю…» поверх кнопки
	var over := UiStyle.make_label("", Vector2.ZERO, b.size, 19, HORIZONTAL_ALIGNMENT_CENTER)
	over.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	over.add_theme_stylebox_override("normal", UiStyle.box(Color(0.08, 0.04, 0.02, 0.72), 18))
	UiStyle.outline(over, CREAM, 4)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.visible = false
	b.add_child(over)
	_overs[k] = over
	var fill := ColorRect.new()
	fill.color = GOLD
	fill.position = Vector2(10, b.size.y - 12)
	fill.size = Vector2(0, 6)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(fill)
	_fills[k] = fill
	var lock := TextureRect.new()
	lock.texture = LockIcon.texture(64)
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.position = Vector2(8, (b.size.y - 40.0) * 0.5)
	lock.size = Vector2(40, 40)
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.visible = false
	b.add_child(lock)
	_locks[k] = lock

func _refresh_all_stock() -> void:
	for k in KEYS:
		_refresh_stock(k)

func _refresh_stock(k: String) -> void:
	if not _badges.has(k):
		return
	var left := int(GameManager.stock[k])
	var badge: Label = _badges[k]
	var over: Label = _overs[k]
	var fill: ColorRect = _fills[k]
	var old := badge.text
	badge.text = str(left)
	badge.add_theme_color_override("font_color", Color("#ff8a7a") if left <= 1 else CREAM)
	if old != "" and old != badge.text:
		_pop(badge, 1.3, 0.2)
	var r := GameManager.restock_ratio(k)
	fill.visible = r >= 0.0
	# выпечка под замком до 4-го гостя
	var locked := k == "p" and not GameManager.pastry_unlocked()
	_locks[k].visible = locked
	badge.visible = not locked
	# под замком: плотный фон, текст правее замка
	var bw: float = _buttons[KEYS.find(k)].size.x
	over.position.x = 44.0 if locked else 0.0
	over.size.x = bw - over.position.x
	var sb := over.get_theme_stylebox("normal") as StyleBoxFlat
	sb.bg_color.a = 0.0 if locked else 0.72
	var pb := _buttons[KEYS.find(k)] as Button
	if pb != null:
		pb.text = "" if locked else "Выпечка"  # своя надпись кнопки не просвечивает
	over.add_theme_font_size_override("font_size", 17 if locked else 19)
	if locked:
		over.visible = true
		over.text = "Выпечка\nс %d-го гостя" % GameManager.PASTRY_FROM
	elif r >= 0.0:
		over.visible = true
		over.text = "Пополняю…"
		fill.size.x = (_buttons[KEYS.find(k)].size.x - 20.0) * r
	elif left <= 0:
		over.visible = true
		over.text = "Пусто\nдолить · %d" % GameManager.restock_cost(k)
	else:
		over.visible = false

## Касание по панели заказа: подсмотреть выученный рецепт — комбо сгорает.
func _on_panel_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var c := _last_cust
	if c == null or not is_instance_valid(c) or c.peeked or not GameManager.is_learned(c.recipe.id):
		return
	c.peeked = true
	GameManager.peek_recipe()
	_on_order(c, _last_progress, _last_brewing)
	_pop(_steps, 1.2, 0.3)

func _set_steps_font(sz: int) -> void:
	_steps.add_theme_font_size_override("normal_font_size", sz)
	_steps.add_theme_font_size_override("bold_font_size", sz)

## brewing — бариста сейчас варит чей-то заказ. Кнопки при этом не блокируются:
## пока варится один напиток, можно собирать следующий.
## Кнопки не блокируются и без гостя: тогда касание доливает запас ингредиента.
func _on_order(c: Customer, progress: int, brewing: bool) -> void:
	_last_progress = progress
	_last_brewing = brewing
	var disable := GameManager.is_over
	for b in _buttons:
		if disable and not b.disabled:
			_on_btn_up(b)  # кнопку «заморозили» под пальцем — вернуть ей размер
		b.disabled = disable
	_hint_key = ""
	if c != _last_cust:
		_last_cust = c
		if c != null:
			_pop(_title, 1.15, 0.3)
	if c == null:
		_title.text = "Бариста готовит заказ…" if brewing else "Ждём клиента…"
		_steps.text = ""
		return
	var name_text := c.recipe.display_name
	var price := GameManager.drink_price(c.recipe)
	if c.pastry != null:
		name_text += " + " + c.pastry.display_name
		price += c.pastry.price
	_title.text = "%s%s · %d монет" % ["VIP · " if c.vip else "", name_text, price]
	var steps := c.steps()
	# выученный рецепт — по памяти: шаги скрыты, пока не подсмотрели
	var hidden := GameManager.is_learned(c.recipe.id) and not c.peeked
	if GameManager.hints and GameManager.served < HINT_UNTIL and progress < steps.size() and not hidden:
		_hint_key = steps[progress]
	var parts := PackedStringArray()
	var plain := 0
	for i in steps.size():
		var nm: String = GameManager.INGREDIENT_NAMES[steps[i]]
		if steps[i] == "p":
			nm = c.pastry.display_name
		elif hidden and i >= progress:
			nm = "?"
		plain += nm.length() + 3
		if i < progress:
			parts.append("[color=#7cfc9a][b]%s[/b][/color]" % nm)
		elif i == progress:
			parts.append("[color=#ffffff][u]%s[/u][/color]" % nm)  # следующий шаг
		else:
			parts.append("[color=#b8b8b8]%s[/color]" % nm)
	# длинный рецепт (раф с выпечкой) уменьшаем, чтобы влез в одну строку
	var tail := ""
	if hidden:
		tail = "   [color=#e8b94a][font_size=17](касание — подсказка)[/font_size][/color]"
		plain += 22
	_set_steps_font(24 if plain <= 32 else (21 if plain <= 38 else 18))
	_steps.text = "[center]" + " › ".join(parts) + tail + "[/center]"

## Верный тап: цепочка шагов «подпрыгивает», кнопка вспыхивает.
func _on_ok(key: String, _progress: int) -> void:
	_pop(_steps, 1.12, 0.2)
	var i := KEYS.find(key)
	if i < 0:
		return
	var b := _buttons[i]
	b.modulate = Color(1.45, 1.4, 1.2)
	var tw := _make_tween(_btn_fx_tw, b)
	tw.tween_property(b, "modulate", Color.WHITE, 0.25)

## Ошибка: кнопка краснеет и «мотает головой», цепочка шагов тоже вздрагивает.
func _on_wrong(key: String) -> void:
	var i := KEYS.find(key)
	if i >= 0:
		var b := _buttons[i]
		var x0 := 12.0 + i * 176.0
		b.modulate = Color(1.6, 0.55, 0.5)
		var tw := _make_tween(_btn_fx_tw, b)
		tw.tween_property(b, "modulate", Color.WHITE, 0.4)
		b.position.x = x0
		var sh := _make_tween(_btn_shake_tw, b)
		for dx in [12.0, -10.0, 7.0, -4.0, 0.0]:
			sh.tween_property(b, "position:x", x0 + dx, 0.045)
	if _shake_tween:
		_shake_tween.kill()
	_steps.position.x = 116.0
	_shake_tween = create_tween()
	for dx in [10.0, -8.0, 5.0, 0.0]:
		_shake_tween.tween_property(_steps, "position:x", 116.0 + dx, 0.05)

## Монеты вылетают от клиента и по дуге летят к счётчику.
func _on_coins_fly(from: Vector2, amount: int) -> void:
	var n := clampi(amount / 8, 3, 8)
	for i in n:
		var s := Sprite2D.new()
		s.texture = _coin_tex
		s.scale = Vector2(0.55, 0.55)
		var start := from + Vector2(randf_range(-30.0, 30.0), randf_range(-20.0, 20.0))
		var ctrl := Vector2(lerpf(start.x, COIN_TARGET.x, 0.2) + randf_range(-140.0, 140.0), start.y - randf_range(120.0, 220.0))
		s.position = start
		s.modulate.a = 0.0
		add_child(s)
		var tw := create_tween()
		tw.tween_interval(i * 0.05)
		tw.tween_property(s, "modulate:a", 1.0, 0.08)
		var m := tw.tween_method(_coin_step.bind(s, start, ctrl), 0.0, 1.0, 0.6)
		m.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(_coin_arrived.bind(s))

func _coin_step(t: float, s: Sprite2D, start: Vector2, ctrl: Vector2) -> void:
	s.position = start.lerp(ctrl, t).lerp(ctrl.lerp(COIN_TARGET, t), t)
	var k := lerpf(0.55, 0.4, t)
	s.scale = Vector2(k, k)
	s.rotation = t * TAU

func _coin_arrived(s: Sprite2D) -> void:
	s.queue_free()
	_pop(_coin_icon, 1.35, 0.25)

func _on_flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.modulate.a = 0.85
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, 0.35)

func _on_mood(mood: String) -> void:
	_face.texture = FACES.get(mood, FACES["neutral"])
	_pop(_face, 1.2, 0.3)
	# настроение — значком у портрета (искры / «!!» / капля)
	_mood_kind = MOOD_EMOTES.get(mood, "")
	_mood_left = 1.6

func _draw_mood() -> void:
	if _mood_kind == "" or _mood_a <= 0.01:
		return
	Emote.draw(_mood_node, _mood_kind, Vector2(0, 0), 0.8 * Motion.back_out(_mood_a), _mood_a, _t)

# ---------- сообщения ----------
## Сообщения показываются по очереди: если за кадр пришло несколько
## (продажа, способность клиента, достижение), ни одно не потеряется.
func _show_toast(text: String) -> void:
	if not GameManager.notifications:
		return
	if _toasts.size() >= MAX_TOASTS:
		_toasts.pop_front()  # при завале отбрасываем самые старые
	_toasts.append(text)
	if not _toast_busy:
		_next_toast()

func _next_toast() -> void:
	if _toasts.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	_toast.text = _toasts.pop_front()
	# если в очереди ещё есть сообщения, показываем это чуть короче
	var hold := 1.0 if not _toasts.is_empty() else 1.6
	if _tween:
		_tween.kill()
	_toast.modulate.a = 0.0
	_toast.position.y = TOAST_Y + 16.0  # выезжает снизу и не наезжает на «Комбо»
	_toast.scale = Vector2(0.92, 0.92)
	_tween = create_tween()
	_tween.tween_property(_toast, "modulate:a", 1.0, 0.15)
	_tween.parallel().tween_property(_toast, "position:y", TOAST_Y, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_toast, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(hold)
	_tween.tween_property(_toast, "modulate:a", 0.0, 0.22)
	_tween.tween_callback(_next_toast)
