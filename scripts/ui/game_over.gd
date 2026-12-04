extends CanvasLayer
## Экран «Игра окончена»: рейтинг упал до нуля — кофейня закрылась.
## Показывает итоги смены и рекорд, кнопка «Открыть кофейню заново» начинает новую смену
## (деньги, гости, улучшения и рейтинг — с нуля; достижения и рекорд сохраняются).

const SAD_FACE := preload("res://assets/art/characters/portraits/barista_sad.png")
const INTRO_DELAY := 1.2   # сначала видно, как бариста грустит, потом экран

var _dim: ColorRect
var _box: Control
var _title: Label
var _subtitle: Label
var _served: Label
var _earned: Label
var _lost: Label
var _best: Label
var _record: Label
var _button: Button
var _sound := AudioStreamPlayer.new()
var _t := 0.0
var _shown := false

func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_dim = ColorRect.new()
	_dim.color = Color(0.05, 0.03, 0.02, 1.0)
	_dim.position = Vector2(-200, -200)
	_dim.size = Vector2(1120, 1680)
	_dim.modulate.a = 0.0
	add_child(_dim)
	# всё содержимое — в одном контейнере, его и анимируем
	_box = Control.new()
	_box.size = Vector2(720, 1280)
	_box.pivot_offset = Vector2(360, 640)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var panel := Panel.new()
	panel.position = Vector2(60, 330)
	panel.size = Vector2(600, 690)
	panel.add_theme_stylebox_override("panel", UiStyle.panel_style())
	_box.add_child(panel)
	_title = UiStyle.make_label("ИГРА ОКОНЧЕНА", Vector2(60, 360), Vector2(600, 72), 52, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(_title, Color("#ff7a6b"), 12)
	_title.pivot_offset = Vector2(300, 36)
	_box.add_child(_title)
	_subtitle = UiStyle.make_label("Рейтинг упал до нуля —\nкофейня закрылась", Vector2(60, 436), Vector2(600, 70), 24, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(_subtitle, Color("#f7efdc"), 5)
	_box.add_child(_subtitle)
	var frame := Panel.new()
	frame.position = Vector2(292, 512)
	frame.size = Vector2(136, 136)
	frame.add_theme_stylebox_override("panel", UiStyle.chalk(Color("#ff7a6b")))
	_box.add_child(frame)
	var face := TextureRect.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture = SAD_FACE
	face.position = Vector2(298, 518)
	face.size = Vector2(124, 124)
	_box.add_child(face)
	_served = _stat_label(664)
	_earned = _stat_label(704)
	_lost = _stat_label(744)
	_best = UiStyle.make_label("", Vector2(60, 786), Vector2(600, 40), 26, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(_best, Color("#ffd166"), 6)
	_box.add_child(_best)
	_record = UiStyle.make_label("Новый рекорд!", Vector2(240, 826), Vector2(240, 34), 22, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(_record, Color("#2a1a0f"), 0)
	_record.add_theme_color_override("font_color", Color("#2a1a0f"))
	_record.add_theme_stylebox_override("normal", UiStyle.box(Color("#ffd166"), 14))
	_record.pivot_offset = Vector2(120, 17)
	_box.add_child(_record)
	_button = Button.new()
	_button.text = "Открыть кофейню заново"
	_button.position = Vector2(100, 870)
	_button.size = Vector2(520, 84)
	UiStyle.style_button(_button, "green", 28)
	_button.pivot_offset = _button.size * 0.5
	_button.pressed.connect(_on_restart)
	_box.add_child(_button)
	var hint := UiStyle.make_label("Достижения и рекорд сохраняются", Vector2(60, 962), Vector2(600, 28), 17, HORIZONTAL_ALIGNMENT_CENTER)
	hint.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86, 0.7))
	_box.add_child(hint)
	_sound.process_mode = Node.PROCESS_MODE_ALWAYS
	_sound.bus = "SFX"
	var path := "res://assets/audio/sfx/customer_left.wav"
	if ResourceLoader.exists(path):
		_sound.stream = load(path)
	add_child(_sound)
	SignalBus.game_over.connect(_on_game_over)

func _stat_label(y: float) -> Label:
	var l := UiStyle.make_label("", Vector2(60, y), Vector2(600, 38), 26, HORIZONTAL_ALIGNMENT_CENTER)
	UiStyle.outline(l, Color("#f7efdc"), 5)
	_box.add_child(l)
	return l

func _process(delta: float) -> void:
	if not _shown:
		return
	_t += delta
	# кнопка мягко «дышит», «Новый рекорд!» покачивается
	var k := 1.0 + 0.03 * sin(_t * 4.0)
	_button.scale = Vector2(k, k)
	_record.rotation = sin(_t * 5.0) * 0.06

func _on_game_over() -> void:
	visible = true
	_shown = false
	_t = 0.0
	_box.visible = false
	# затемнение сразу перекрывает экран: тапы по игре больше не проходят
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_dim, "modulate:a", 0.35, INTRO_DELAY)
	tw.tween_callback(_show_panel)

func _show_panel() -> void:
	get_tree().paused = true
	var run: Dictionary = GameManager.last_run
	_record.visible = bool(run.get("record", false))
	_best.text = "Рекорд: %d гостей" % int(run.get("best", 0))
	_set_stats(0.0, run)
	_box.visible = true
	_shown = true
	if _sound.stream != null:
		_sound.play()
	_box.position = Vector2(0, -900)
	_title.scale = Vector2(2.6, 2.6)
	_title.rotation = -0.25
	_title.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_dim, "modulate:a", 0.82, 0.35)
	tw.parallel().tween_property(_box, "position:y", 0.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# штамп «ИГРА ОКОНЧЕНА» с размаху «падает» на панель
	tw.tween_property(_title, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(_title, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_title, "rotation", -0.05, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_thump)
	# итоги «докручиваются»
	tw.tween_method(_set_stats.bind(run), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Удар штампа: панель вздрагивает.
func _thump() -> void:
	var tw := create_tween()
	for dy in [10.0, -6.0, 3.0, 0.0]:
		tw.tween_property(_box, "position:y", dy, 0.05)

func _set_stats(k: float, run: Dictionary) -> void:
	_served.text = "Продержались: %d дн. · гостей: %d" % [int(run.get("day", 1)), roundi(int(run.get("served", 0)) * k)]
	_earned.text = "Заработано: %d монет" % roundi(int(run.get("earned", 0)) * k)
	_lost.text = "Ушли недовольными: %d" % roundi(int(run.get("lost", 0)) * k)

func _on_restart() -> void:
	_shown = false
	_button.disabled = true
	GameManager.restart_run()
	get_tree().paused = false
	SignalBus.barista_mood.emit("smile")
	SignalBus.barista_say.emit("Открываемся снова!", 2.4, "wave")
	SignalBus.toast_requested.emit("Новая смена! Рейтинг 3,0")
	var tw := create_tween()
	tw.tween_property(_box, "position:y", -900.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_dim, "modulate:a", 0.0, 0.45)
	tw.tween_callback(_hide)

func _hide() -> void:
	visible = false
	_button.disabled = false
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
