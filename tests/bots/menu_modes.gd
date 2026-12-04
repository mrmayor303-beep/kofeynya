extends Node
## Меню режимов: открываем «Режимы», затем «Забег бариста» и проверяем, что сцена сменилась.
var frame := 0
var reported := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	frame += 1
	var mm = get_tree().root.find_child("MainMenu", true, false)
	if frame == 12 and mm != null:
		mm._open_modes()
		print("MODES panel_visible=%s" % mm._modes.visible)
	elif frame == 32 and mm != null:
		mm._start_runner()
	elif frame > 60 and not reported:
		reported = true
		var runner = get_tree().root.find_child("Runner", true, false)
		print("MODES runner_loaded=%s" % (runner != null))
		get_tree().quit()
