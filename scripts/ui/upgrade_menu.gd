extends CanvasLayer
## Четыре кнопки улучшений внизу экрана (кофемашина, кофемолка, уютный зал, склад).
## Под каждой — полоска «сколько накоплено до покупки»; доступное улучшение
## мягко «дышит», чтобы его было видно.

## Цвет кнопки каждого улучшения (текстуры assets/art/ui/buttons/button_<цвет>_*.png)
const COLORS := {"m": "green", "g": "orange", "q": "blue", "st": "red"}
## Неактивная кнопка (не хватает монет / максимум) — тот же цвет, только приглушённый
const DIM := Color(0.58, 0.56, 0.56)

var _buttons := {}
var _bars := {}
var _locks := {}
var _t := 0.0

func _ready() -> void:
	for i in GameManager.upgrades.size():
		var u := GameManager.upgrades[i]
		var b := Button.new()
		b.position = Vector2(12 + i * 176, 1172)
		b.size = Vector2(168, 100)
		var kind: String = COLORS.get(u.id, "dark")
		UiStyle.style_button(b, kind, 18)
		b.add_theme_stylebox_override("disabled",
			UiStyle.tex_style(UiStyle.UI + "buttons/button_%s_normal.png" % kind, DIM))
		# неактивная кнопка читается: текст не сливается с фоном
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.78))
		b.pivot_offset = b.size * 0.5
		b.pressed.connect(_on_buy.bind(u.id, b))
		add_child(b)
		_buttons[u.id] = b
		# полоска «накоплено до покупки» (простые прямоугольники: у ProgressBar
		# в теме по умолчанию слишком большая минимальная высота)
		var bg := ColorRect.new()
		bg.color = Color(0, 0, 0, 0.45)
		bg.position = Vector2(20, 82)
		bg.size = Vector2(128, 5)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bg)
		var fill := ColorRect.new()
		fill.color = Color("#fff1c9")  # кремовая — видна на любом цвете кнопки
		fill.size = Vector2(0, 5)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(fill)
		_bars[u.id] = fill
		# замок в углу — пока не хватает монет
		var lock := TextureRect.new()
		lock.texture = LockIcon.texture(64)
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock.position = Vector2(b.size.x - 30, -8)
		lock.size = Vector2(34, 34)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(lock)
		_locks[u.id] = lock
	SignalBus.coins_changed.connect(func(_c: int) -> void: _refresh())
	SignalBus.levels_changed.connect(_refresh)
	SignalBus.progress_reset.connect(_refresh)
	_refresh()

func _process(delta: float) -> void:
	_t += delta
	var glow := 0.5 + 0.5 * sin(_t * 3.0)
	for id in _buttons:
		var b: Button = _buttons[id]
		b.self_modulate = Color.WHITE.lerp(Color(1.25, 1.2, 1.0), glow * 0.5) if not b.disabled else Color.WHITE

## Удачная покупка — кнопка «подпрыгивает» и вспыхивает золотом.
func _on_buy(id: String, b: Button) -> void:
	if not GameManager.buy(id):
		return
	b.scale = Vector2(1.15, 1.15)
	b.modulate = Color(1.4, 1.3, 0.9)
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(b, "modulate", Color.WHITE, 0.4)

func _refresh() -> void:
	for u in GameManager.upgrades:
		var lvl: int = GameManager.levels[u.id]
		var b: Button = _buttons[u.id]
		var fill: ColorRect = _bars[u.id]
		var maxed := lvl >= u.max_level
		var cost := u.cost(lvl)
		b.disabled = maxed or GameManager.coins < cost
		(_locks[u.id] as TextureRect).visible = not maxed and GameManager.coins < cost
		var price := "максимум" if maxed else "%d мон." % cost
		b.text = "%s\n%d/%d · %s" % [u.display_name, lvl, u.max_level, price]
		var bg := fill.get_parent() as ColorRect
		bg.visible = not maxed
		var ratio := 1.0 if maxed else clampf(float(GameManager.coins) / float(cost), 0.0, 1.0)
		fill.size = Vector2(bg.size.x * ratio, bg.size.y)
