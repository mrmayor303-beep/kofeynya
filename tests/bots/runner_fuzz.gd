extends Node
## Хаос-тест «Забега бариста»: жмёт настоящие кнопки окон (выбор уровня, пауза, итоги),
## случайно бегает/прыгает, ставит паузу, уходит в кофейню и возвращается через «Режимы».
var t := 0.0
var counts := {}
var errors := 0
var levels_seen := {}
var scene_trips := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.time_scale = 3.0
	GameManager.runner_unlocked = 3

func _count(k: String) -> void:
	counts[k] = int(counts.get(k, 0)) + 1

## Нажать случайную видимую активную кнопку в окне HUD
func _press_overlay(hud: Node) -> bool:
	var buttons: Array = []
	for ch in hud._overlay.get_children():
		if ch is Button and ch.visible and not ch.disabled:
			buttons.append(ch)
	if buttons.is_empty():
		return false
	var b: Button = buttons.pick_random()
	b.pressed.emit()
	_count("btn:" + b.text)
	return true

func _process(delta: float) -> void:
	t += delta
	if t < 0.15:
		return
	t = 0.0
	var root := get_tree().root
	var runner = root.find_child("Runner", true, false)
	if runner == null:
		var mm = root.find_child("MainMenu", true, false)
		if mm != null:
			if not mm._modes.visible:
				mm._open_modes()
				_count("open_modes")
			else:
				mm._start_runner()
				scene_trips += 1
				_count("to_runner")
		return
	var hud = runner._hud
	if hud._overlay.visible:
		if randf() < 0.5:
			_press_overlay(hud)
		return
	if runner._state == "play":
		levels_seen[runner.level] = true
		var r := randf()
		hud._touches.clear()
		if r < 0.55:
			hud._touches[1] = "right"
		elif r < 0.7:
			hud._touches[1] = "left"
		if randf() < 0.35:
			hud._touches[2] = "jump"
			hud._jump_pressed = true
		if randf() < 0.01:
			runner._pause()
			_count("pause")
		if randf() < 0.003 and scene_trips < 4:
			runner._to_cafe()
			_count("to_cafe")

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	print("RFUZZ trips=%d levels=%s unlocked=%d best=%s counts=%s" % [scene_trips, str(levels_seen.keys()), GameManager.runner_unlocked, str(GameManager.runner_best), str(counts)])
