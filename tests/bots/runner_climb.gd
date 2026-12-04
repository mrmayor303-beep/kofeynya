extends Node
## Проверка: может ли бариста запрыгнуть на полку и на ящики (уровень 1).
## Сценарии: [уровень, старт x (клетка), y пола (строка), куда бежать, ожидаемая высота опоры (строка)]
const CASES := [
	["полка 24–28 (уровень 1)", 0, 25.5, 14, 0.0, 10],
	["ящики 32–34 (уровень 1)", 0, 30.2, 14, 1.0, 10],
	["ящики 69–70 (уровень 2)", 1, 67.5, 8, 1.0, 4],
	["ящик 28 (уровень 3)", 2, 26.5, 11, 1.0, 7],
	["полка 90–92 над лужами (уровень 2)", 1, 89.0, 14, 1.0, 10],
]
var runner: Node
var case_i := 0
var phase := 0
var t := 0.0
var started := false
var best_y := 99999.0
var peak_y := 99999.0
var vy_min := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _physics_process(delta: float) -> void:
	if runner == null:
		runner = get_tree().root.find_child("Runner", true, false)
		if runner == null:
			var mm = get_tree().root.find_child("MainMenu", true, false)
			if mm != null and not started:
				started = true
				mm._start_runner()
		return
	if case_i >= CASES.size():
		get_tree().quit()
		return
	var c: Array = CASES[case_i]
	var hud = runner._hud
	if phase == 0:
		runner.start_level(int(c[1]))
		phase = 1
		t = 0.0
		return
	var p = runner._player
	if phase == 1:
		# ставим под нужное место, ждём приземления
		p.position = Vector2(float(c[2]) * 48.0, float(c[3]) * 48.0)
		p.velocity = Vector2.ZERO
		p.invuln = 99.0
		for e in runner.enemies:
			if is_instance_valid(e):
				e.queue_free()
		runner.enemies = []
		t += delta
		if t > 0.3:
			phase = 2
			t = 0.0
			best_y = 99999.0
			peak_y = 99999.0
			vy_min = 0.0
			hud._jump_pressed = true
		return
	if phase == 2:
		t += delta
		hud._touches.clear()
		if t < 0.7:
			hud._touches[1] = "jump"
		if float(c[4]) > 0.0 and t < 0.32:
			hud._touches[2] = "right"
		p.invuln = 99.0
		if p.is_on_floor():
			best_y = minf(best_y, p.position.y)
		peak_y = minf(peak_y, p.position.y)
		vy_min = minf(vy_min, p.velocity.y)
		if t > 1.4:
			var target_y: float = float(c[5]) * 48.0
			var ok: bool = absf(best_y - target_y) < 2.0
			print("CLIMB %s: опора y=%.0f, нужно %.0f, взлёт до %.0f, скорость %.0f -> %s" % [c[0], best_y, target_y, peak_y, vy_min, "ЗАПРЫГНУЛ" if ok else "НЕ ДОСТАЛ"])
			case_i += 1
			phase = 0
