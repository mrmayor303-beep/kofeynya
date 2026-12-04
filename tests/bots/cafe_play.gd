extends Node
## Тестовый бот: сам собирает рецепты, иногда ошибается, переключает клиентов тапом.

var t := 0.0
var actions := 0
var mistakes := 0
var switches := 0
var switch_ok := 0
var pending: Customer = null
var max_layer := 0
var log_events := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	dismiss_menu.call_deferred()
	SignalBus.order_failed.connect(func() -> void: mistakes += 1)
	SignalBus.coins_fly.connect(func(_p: Vector2, _a: int) -> void: _count("coins_fly"))
	SignalBus.toast_requested.connect(func(_s: String) -> void: _count("toast"))
	SignalBus.ingredient_wrong.connect(func(_k: String) -> void: _count("wrong"))

func _count(k: String) -> void:
	log_events[k] = int(log_events.get(k, 0)) + 1

func _process(delta: float) -> void:
	dismiss_menu()
	if get_tree().paused:
		return
	var mgr := get_tree().root.find_child("CustomerManager", true, false) as CustomerManager
	if mgr == null or mgr.layer == null:
		return
	max_layer = maxi(max_layer, mgr.layer.get_child_count())
	t += delta
	if t < 1.3:
		return
	t = 0.0
	if pending != null:
		if is_instance_valid(pending) and mgr.current() == pending:
			switch_ok += 1
		pending = null
	var c := mgr.current()
	if c == null:
		return
	actions += 1
	# иногда тапаем по другому ожидающему клиенту
	if actions % 5 == 0:
		for o in mgr.customers:
			if o != c and o.is_waiting():
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = true
				ev.position = o.position + Vector2(0, -120)
				ev.global_position = ev.position
				# сервер без окна не доставляет события — подаём прямо в обработчик
				mgr._unhandled_input(ev)
				pending = o
				switches += 1
				return
	var steps := c.steps()
	if actions % 9 == 0:
		SignalBus.ingredient_pressed.emit("s" if steps[c.progress] != "s" else "c")
	else:
		SignalBus.ingredient_pressed.emit(steps[c.progress])

func _exit_tree() -> void:
	print("BOT served=%d lost=%d coins=%d combo=%d rating=%.2f mistakes=%d switches=%d/%d max_layer_children=%d events=%s" % [
		GameManager.served, GameManager.lost, GameManager.coins, GameManager.combo, GameManager.rating,
		mistakes, switch_ok, switches, max_layer, str(log_events)])

func dismiss_menu() -> void:
	var mm = get_tree().root.find_child("MainMenu", true, false)
	if mm != null and mm.visible:
		mm._start_game()
