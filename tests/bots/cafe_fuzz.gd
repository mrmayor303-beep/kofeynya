extends Node
## Хаос-тест: случайные действия игрока в ускоренной игре — ищем ошибки скриптов.
var t := 0.0
var el := 0.0
var counts := {}
var settings_open_left := -1.0
var started := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _count(k: String) -> void:
	counts[k] = int(counts.get(k, 0)) + 1

func _process(delta: float) -> void:
	var root := get_tree().root
	if not started:
		started = true
		Engine.time_scale = 4.0
	el += delta
	var mm = root.find_child("MainMenu", true, false)
	var settings = root.find_child("SettingsMenu", true, false)
	var go = root.find_child("GameOver", true, false)
	var hud = root.find_child("Hud", true, false)
	var um = root.find_child("UpgradeMenu", true, false)
	var mgr := root.find_child("CustomerManager", true, false) as CustomerManager
	if settings_open_left >= 0.0:
		settings_open_left -= delta
		if settings_open_left < 0.0:
			settings.close()
		return
	t += delta
	if t < 0.12:
		return
	t = 0.0
	if mm.visible:
		mm._start_game()
		_count("menu_start")
		return
	if GameManager.is_over:
		if go.visible and randf() < 0.3:
			go._on_restart()
			_count("restart")
		return
	var r := randf()
	var c := mgr.current()
	if r < 0.32 and c != null:
		SignalBus.ingredient_pressed.emit(c.steps()[c.progress])
		_count("good_tap")
	elif r < 0.5:
		SignalBus.ingredient_pressed.emit(["c", "m", "s", "p"].pick_random())
		_count("random_tap")
	elif r < 0.6 and not mgr.customers.is_empty():
		var o: Customer = mgr.customers.pick_random()
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = mgr.layer.get_global_transform_with_canvas() * (o.position + Vector2(0, -160))
		ev.global_position = ev.position
		mgr._unhandled_input(ev)
		_count("tap_guest")
	elif r < 0.65:
		var ev2 := InputEventMouseButton.new()
		ev2.button_index = MOUSE_BUTTON_LEFT
		ev2.pressed = true
		hud._on_panel_input(ev2)
		_count("peek")
	elif r < 0.72:
		var u: UpgradeData = GameManager.upgrades.pick_random()
		um._on_buy(u.id, um._buttons[u.id])
		_count("buy")
	elif r < 0.735:
		settings.open()
		settings._show_tab(["general", "sound", "graphics", "other"].pick_random(), true)
		settings_open_left = 0.4
		_count("settings")
	elif r < 0.74:
		SignalBus.main_menu_requested.emit()
		_count("main_menu")
	elif r < 0.745:
		GameManager.rating = maxf(0.0, GameManager.rating - 1.5)  # подтолкнуть к концу игры
		GameManager._check_rating()
		_count("rating_drop")
	elif r < 0.75:
		GameManager.coins += 2000
		GameManager._emit_all()
		_count("cheat_coins")

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	print("FUZZ el=%.0f day=%d served=%d lost=%d coins=%d stock=%s lv=%s counts=%s" % [el, GameManager.day, GameManager.served, GameManager.lost, GameManager.coins, str(GameManager.stock), str(GameManager.levels), str(counts)])
