extends Node
## Бот для «Забега бариста»: бежит вправо, прыгает перед ямой/стеной/врагом/лужей,
## ждёт, пока паровой клапан впереди не утихнет. Аргумент level=N (0..2), speed=K.
var level := 0
var speed := 1.0
var runner: Node
var started := false
var jump_hold := 0.0
var max_x := 0.0
var deaths := 0
var last_lives := 3
var el := 0.0
var result := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("level="):
			level = int(a.substr(6))
		elif a.begins_with("speed="):
			speed = float(a.substr(6))

func _physics_process(delta: float) -> void:
	el += delta
	if runner == null:
		runner = get_tree().root.find_child("Runner", true, false)
		if runner == null:
			# мы в главном меню — открываем режим как игрок
			var mm = get_tree().root.find_child("MainMenu", true, false)
			if mm != null and el > 0.5 and not started:
				started = true
				mm._start_runner()
			return
		return
	if runner._state == "select" and el > 1.0:
		Engine.time_scale = speed
		runner.start_level(level)
		return
	if runner._state == "done" or runner._state == "over":
		if result == "":
			result = runner._state
			print("RUN level=%d result=%s time=%.1f coins=%d/%d deaths=%d max_x=%.0f/%d" % [level, result, runner._time, runner._coins_got, runner.coins.size(), deaths, max_x, runner._cols * 48])
			get_tree().create_timer(1.0 * speed).timeout.connect(get_tree().quit)
		return
	var hud = runner._hud
	var p: RunnerPlayer = runner._player
	if p == null or not is_instance_valid(p):
		return
	if runner._lives < last_lives:
		deaths += 1
		last_lives = runner._lives
		print("DEATH at col %.1f row %.1f vy=%.0f" % [p.position.x / 48.0, p.position.y / 48.0, p.velocity.y])
	max_x = maxf(max_x, p.position.x)
	var T := 48.0
	var go := 1.0
	var want_jump := false
	var fx := p.position.x
	var fy := p.position.y
	# паровой клапан впереди — ждём
	for v in runner.vents:
		var vp: Vector2 = v["p"]
		if vp.x - fx > -10 and vp.x - fx < 150 and absf(vp.y - fy) < 60 and runner.vent_state(v) != 0:
			go = 0.0
	# стоим на подносе: если это лифт — ждём, пока поднимется; горизонтальный — едем и прыгаем, когда рядом земля
	var on_tray: RunnerTray = null
	for i in p.get_slide_collision_count():
		var col := p.get_slide_collision(i)
		if col.get_collider() is RunnerTray and col.get_normal().y < -0.5:
			on_tray = col.get_collider()
	if on_tray != null and p.is_on_floor():
		if on_tray._axis == Vector2.UP:
			if on_tray.position.y > on_tray._start.y - on_tray._range + 4:
				go = 0.0
		else:
			var ahead_x := floori((fx + 120.0) / T)
			var land := false
			for dy in range(-2, 3):
				if runner.is_solid(Vector2i(ahead_x, floori(fy / T) + dy)):
					land = true
			var next_tray := false
			for n in runner._world.get_children():
				if n is RunnerTray and n != on_tray and n.position.x - fx > 20 and n.position.x - fx < 120:
					next_tray = true
			go = 1.0 if (land or next_tray) else 0.0
			if land or next_tray:
				want_jump = true
	elif p.is_on_floor():
		var ax := fx + 60.0
		var cx := floori(ax / T)
		var below := floori((fy + 10.0) / T)
		var foot := floori((fy - 10.0) / T)
		var gap: bool = not runner.is_solid(Vector2i(cx, below))
		var wall: bool = runner.is_solid(Vector2i(cx, foot)) or runner.is_solid(Vector2i(cx, foot - 1))
		var puddle := false
		for r in runner.puddles:
			var pr: Rect2 = r
			if pr.position.x - fx > 0 and pr.position.x - fx < 70 and absf(pr.position.y - fy) < 30:
				puddle = true
		var enemy := false
		for e in runner.enemies:
			var ed: float = e.position.x - fx if is_instance_valid(e) else 9999.0
			var closing: float = 330.0 - (e.dir * e._speed if is_instance_valid(e) else 0.0)
			# толкаемся заранее с учётом встречной скорости гостя: ~0,25 с до встречи
			if is_instance_valid(e) and e.alive and ed > 0 and ed < closing * 0.33 + 40.0 and ed > closing * 0.18 and absf(e.position.y - fy) < 60:
				enemy = true
		want_jump = go > 0.0 and (gap or wall or puddle or enemy)
		if gap:
			# в пропасти ездит поднос? ждём его у края; лифт внизу вровень с полом — просто заходим
			var tray_near := false
			var tray_ready := false
			for n in runner._world.get_children():
				if n is RunnerTray:
					var tx: float = n.position.x
					var ty: float = n.position.y
					if tx - fx > -150 and tx - fx < 400 and absf(ty - fy) < 330:
						tray_near = true
						if tx - fx > -40 and tx - fx < 120 and ty - fy > -100 and ty - fy < 20:
							tray_ready = true
							if absf(ty - fy) < 6 and n._axis == Vector2.UP:
								want_jump = false   # лифт вровень с полом
			if tray_near and not tray_ready:
				go = 0.0
				want_jump = false
	if want_jump and jump_hold <= 0.0:
		jump_hold = 0.32
		hud._jump_pressed = true
	jump_hold -= delta
	hud._touches.clear()
	if go > 0.0:
		hud._touches[99] = "right"
	if jump_hold > 0.0:
		hud._touches[98] = "jump"
	if el > 240.0 and result == "":
		print("RUN level=%d result=timeout deaths=%d max_x=%.0f" % [level, deaths, max_x])
		get_tree().quit()
