extends Node
## Тест конца игры: бездействуем, пока рейтинг не упадёт до нуля, жмём «заново», играем дальше.

var t := 0.0
var go_at := -1.0
var restarted := false
var after_served := 0
var elapsed := 0.0
var log := []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	dismiss_menu.call_deferred()
	process_mode = Node.PROCESS_MODE_ALWAYS
	SignalBus.game_over.connect(func() -> void:
		go_at = elapsed
		log.append("game_over at %.1fs rating=%.2f served=%d lost=%d run=%s" % [elapsed, GameManager.rating, GameManager.served, GameManager.lost, str(GameManager.last_run)]))
	SignalBus.rating_changed.connect(func(r: float, _s: int) -> void:
		if r < 1.0 and not log.has("warn"):
			log.append("warn"))

func _process(delta: float) -> void:
	dismiss_menu()
	elapsed += delta
	if go_at >= 0.0 and not restarted:
		if elapsed - go_at > 3.0:
			log.append("paused=%s overlay_visible=%s" % [get_tree().paused, get_tree().root.find_child("GameOver", true, false).visible])
			get_tree().root.find_child("GameOver", true, false)._on_restart()
			restarted = true
			log.append("after restart: rating=%.2f coins=%d served=%d best=%d is_over=%s paused=%s ach=%d" % [GameManager.rating, GameManager.coins, GameManager.served, GameManager.best_served, GameManager.is_over, get_tree().paused, GameManager.achievements.size()])
		return
	if not restarted:
		return
	# после перезапуска — играем
	t += delta
	if t < 0.4:
		return
	t = 0.0
	var mgr := get_tree().root.find_child("CustomerManager", true, false) as CustomerManager
	var c := mgr.current()
	if c == null:
		return
	var steps := c.steps()
	SignalBus.ingredient_pressed.emit(steps[c.progress])

func _exit_tree() -> void:
	for l in log:
		print("GO ", l)
	print("GO final: served=%d rating=%.2f paused=%s is_over=%s" % [GameManager.served, GameManager.rating, get_tree().paused, GameManager.is_over])

func dismiss_menu() -> void:
	var mm = get_tree().root.find_child("MainMenu", true, false)
	if mm != null and mm.visible:
		mm._start_game()
