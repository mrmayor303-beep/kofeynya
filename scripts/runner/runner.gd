extends Node2D
## Режим «Забег бариста» — платформер. Бариста бежит по уровню, собирает монеты,
## бьёт снизу ящики с зёрнами, прыгает на недовольных гостей (сверху — гость
## «сдувается», сбоку — бариста обжигается), обходит лужи горячего кофе и паровые
## клапаны, ездит на подносах и добегает до двери кофейни.
## 3 жизни на уровень; флажок — место возрождения. Уровни — scripts/runner/runner_levels.gd.

const T := RunnerLevels.TILE
const LIVES := 3
## Камера чуть приближена (герои крупнее, уровень на весь экран); по вертикали стоит так,
## что низ уровня — над кнопками управления
const ZOOM := 1.25
const CAM_Y := 480.0
const HALF_W := 360.0 / ZOOM
const VENT_CYCLE := 3.0
const VENT_ON := 1.2
const VENT_WARN := 0.5
const ESPRESSO_TIME := 10.0
const SFX_DIR := "res://assets/audio/sfx/"

var level := 0
var grid := PackedStringArray()
var coins: Array = []
var crates := {}
var puddles: Array = []
var vents: Array = []
var flags: Array = []
var items: Array = []
var pops: Array = []
var finish_pos := Vector2.ZERO
var enemies: Array = []

var _crate_bodies := {}
var _coins_got := 0
## Всего монет на уровне: россыпью и в ящиках с зёрнами (по 3 в каждом)
var _coins_total := 0
var _lives := LIVES
var _time := 0.0
var _start := Vector2.ZERO
var _checkpoint := Vector2.ZERO
var _state := "select"   # select / play / dead / done / over
var _dead_left := 0.0
var _cols := 0

var _world := Node2D.new()
var _tiles: RunnerTiles
var _fx: RunnerFx
var _player: RunnerPlayer
var _camera := Camera2D.new()
var _bg: RunnerBg
var _hud: RunnerHud
var _sfx := {}

func _ready() -> void:
	get_tree().paused = false
	_bg = RunnerBg.new()
	add_child(_bg)
	add_child(_world)
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_camera.position = Vector2(HALF_W, CAM_Y)
	add_child(_camera)
	_camera.make_current()
	_hud = RunnerHud.new()
	add_child(_hud)
	_hud.level_chosen.connect(start_level)
	_hud.resume_pressed.connect(_resume)
	_hud.restart_pressed.connect(func() -> void: start_level(level))
	_hud.levels_pressed.connect(_show_levels)
	_hud.next_pressed.connect(func() -> void: start_level(level + 1))
	_hud.cafe_pressed.connect(_to_cafe)
	_hud.pause_pressed.connect(_pause)
	SignalBus.sfx_requested.connect(_play_sfx)
	_bg.set_theme(RunnerLevels.INFO[0]["sky"][0], RunnerLevels.INFO[0]["sky"][1], 1)
	_show_levels()

# ---------- уровень ----------
func start_level(i: int) -> void:
	get_tree().paused = false
	level = clampi(i, 0, RunnerLevels.count() - 1)
	for ch in _world.get_children():
		ch.queue_free()
	coins = []
	crates = {}
	puddles = []
	vents = []
	flags = []
	items = []
	pops = []
	enemies = []
	_crate_bodies = {}
	_coins_got = 0
	_coins_total = 0
	_lives = LIVES
	_time = 0.0
	grid = RunnerLevels.map(level)
	_cols = 0
	for row in grid:
		_cols = maxi(_cols, row.length())
	var info: Dictionary = RunnerLevels.INFO[level]
	_bg.set_theme(info["sky"][0], info["sky"][1], level + 1)
	_tiles = RunnerTiles.new()
	_tiles.setup(grid, info["top"], info["body"])
	_world.add_child(_tiles)
	_build_bodies()
	_fx = RunnerFx.new()
	_fx.runner = self
	_world.add_child(_fx)
	_parse_objects()
	_player = RunnerPlayer.new()
	_player.position = _start
	_world.add_child(_player)
	_checkpoint = _start
	_camera.limit_left = 0
	_camera.limit_right = _cols * T
	_camera.position = Vector2(_start.x, CAM_Y)
	_camera.reset_smoothing()
	_state = "play"
	_hud.hide_overlay()
	_hud.controls_on = true
	SignalBus.sfx_requested.emit("bell")

func _cell(x: int, y: int) -> String:
	if y < 0 or y >= grid.size() or x < 0 or x >= grid[y].length():
		return " "
	return grid[y][x]

## Твёрдое ли в клетке (для врагов: развернуться у края обрыва)
func is_solid(cell: Vector2i) -> bool:
	return _cell(cell.x, cell.y) in ["#", "B", "X", "="]

## Земля и полки: подряд идущие клетки в строке — одним прямоугольником.
func _build_bodies() -> void:
	var ground := StaticBody2D.new()
	ground.collision_layer = 1
	_world.add_child(ground)
	# невидимые стены по краям уровня — за край не уйти
	for wx in [-T * 0.5, _cols * T + T * 0.5]:
		var wall := CollisionShape2D.new()
		var ws := RectangleShape2D.new()
		ws.size = Vector2(T, grid.size() * T * 3.0)
		wall.shape = ws
		wall.position = Vector2(wx, 0)
		ground.add_child(wall)
	for y in grid.size():
		var row := grid[y]
		var x := 0
		while x < row.length():
			var c := row[x]
			if c == "#" or c == "=":
				var x1 := x
				while x1 + 1 < row.length() and row[x1 + 1] == c:
					x1 += 1
				var w := (x1 - x + 1) * T
				var cs := CollisionShape2D.new()
				var rs := RectangleShape2D.new()
				if c == "#":
					rs.size = Vector2(w, T)
					cs.position = Vector2(x * T + w * 0.5, y * T + T * 0.5)
				else:
					rs.size = Vector2(w, 12)
					cs.position = Vector2(x * T + w * 0.5, y * T + 6)
					cs.one_way_collision = true   # на полку запрыгивают снизу
				cs.shape = rs
				ground.add_child(cs)
				x = x1 + 1
			else:
				x += 1

func _parse_objects() -> void:
	for y in grid.size():
		var row := grid[y]
		for x in row.length():
			var c := row[x]
			var bottom := Vector2(x * T + T * 0.5, (y + 1) * T)
			match c:
				"P":
					_start = bottom
				"F":
					finish_pos = bottom
				"o":
					coins.append({"p": Vector2(x * T + T * 0.5, y * T + T * 0.5), "taken": false, "ph": randf() * TAU})
					_coins_total += 1
				"B", "X":
					var body := StaticBody2D.new()
					body.collision_layer = 1
					var cs := CollisionShape2D.new()
					var rs := RectangleShape2D.new()
					rs.size = Vector2(T, T)
					cs.shape = rs
					body.position = Vector2(x * T + T * 0.5, y * T + T * 0.5)
					body.add_child(cs)
					_world.add_child(body)
					var cell := Vector2i(x, y)
					crates[cell] = {"kind": c, "left": 3 if c == "B" else 1, "bump": 0.0}
					if c == "B":
						_coins_total += 3
					_crate_bodies[body] = cell
				"^":
					puddles.append(Rect2(x * T, (y + 1) * T - 8, T, 14))
				"S":
					vents.append({"p": bottom, "ph": randf() * VENT_CYCLE})
				"C":
					flags.append({"p": bottom, "on": false})
				"M", "N", "V":
					var tray := RunnerTray.new()
					if c == "V":
						tray.setup(Vector2(x * T, y * T), Vector2.UP, T * 6.0)
					else:
						tray.setup(Vector2(x * T, y * T), Vector2.RIGHT, T * (3.0 if c == "M" else 5.0))
					_world.add_child(tray)
				"w", "r", "j":
					var e := RunnerEnemy.new()
					e.position = bottom
					e.setup(c, is_solid)
					_world.add_child(e)
					enemies.append(e)

## 0 — тихо, 1 — вот-вот пыхнет (струйка), 2 — столб пара (обжигает)
func vent_state(v: Dictionary) -> int:
	var k := fposmod(_time + float(v["ph"]), VENT_CYCLE)
	if k < VENT_ON:
		return 2
	if k > VENT_CYCLE - VENT_WARN:
		return 1
	return 0

# ---------- игра ----------
func _physics_process(delta: float) -> void:
	if _state == "dead":
		_dead_left -= delta
		if _dead_left <= 0.0:
			if _lives > 0:
				_player.respawn(_checkpoint)
				_state = "play"
			else:
				_state = "over"
				_hud.show_result(false, _coins_got, _coins_total, _time, false, false)
		return
	if _state != "play":
		return
	_time += delta
	_player.input_x = _hud.input_x
	_player.jump_held = _hud.jump_held
	if _hud.take_jump():
		_player.jump_pressed = true
	_check_crates()
	_check_pickups()
	_check_hazards()
	_check_enemies()
	_check_flags()
	if Rect2(finish_pos + Vector2(-40, -120), Vector2(80, 120)).has_point(_player.position + Vector2(0, -10)):
		_finish()
	if _player.position.y > grid.size() * T + 100:
		_hurt(true)

func _process(delta: float) -> void:
	for p in pops:
		p["t"] = float(p["t"]) + delta
		p["p"] = p["p"] + Vector2(0, -160 * delta)
	pops = pops.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 0.6)
	for it in items:
		if float(it["rise"]) > 0.0:
			var dy := minf(float(it["rise"]), 120.0 * delta)
			it["rise"] = float(it["rise"]) - dy
			it["p"] = it["p"] + Vector2(0, -dy)
	for c in crates.values():
		c["bump"] = maxf(0.0, float(c["bump"]) - delta * 4.0)
	if _player != null and is_instance_valid(_player):
		# камера: за бариста с небольшим «заглядыванием» вперёд
		var target := _player.position.x + _player.facing * 70.0
		_camera.position.x = lerpf(_camera.position.x, target, Motion.follow(6.0, delta))
		_camera.position.x = clampf(_camera.position.x, HALF_W, maxf(HALF_W, _cols * T - HALF_W))
		_camera.position.y = CAM_Y
	var cam_x := _camera.position.x
	_bg.cam_x = cam_x
	if _fx != null and is_instance_valid(_fx):
		_fx.view = Rect2(cam_x - HALF_W, 0, HALF_W * 2.0, 1280)
	for e in enemies:
		if is_instance_valid(e):
			e.on_screen = absf(e.position.x - cam_x) < 460.0
	if _state == "play":
		_hud.set_info("%d. %s" % [level + 1, RunnerLevels.INFO[level]["name"]], _coins_got, _coins_total, _lives, _time, _player.espresso)

func _player_rect() -> Rect2:
	return Rect2(_player.position.x - 16.0, _player.position.y - 94.0, 32.0, 94.0)

## Ящик ударили снизу головой: монета (или эспрессо) выскакивает, ящик подпрыгивает.
func _check_crates() -> void:
	for i in _player.get_slide_collision_count():
		var col := _player.get_slide_collision(i)
		var body := col.get_collider()
		if body == null or not _crate_bodies.has(body) or col.get_normal().y < 0.6:
			continue
		var cell: Vector2i = _crate_bodies[body]
		var cr: Dictionary = crates[cell]
		if float(cr["bump"]) > 0.0:
			continue
		cr["bump"] = 1.0
		if int(cr["left"]) <= 0:
			SignalBus.sfx_requested.emit("click:0.6")
			continue
		cr["left"] = int(cr["left"]) - 1
		var top := Vector2(cell.x * T + T * 0.5, cell.y * T)
		if cr["kind"] == "X":
			items.append({"p": top, "rise": 50.0, "taken": false})
			SignalBus.sfx_requested.emit("pour")
		else:
			_coins_got += 1
			pops.append({"p": top + Vector2(0, -10), "t": 0.0})
			SignalBus.sfx_requested.emit("coin")
		break

func _check_pickups() -> void:
	var c := _player.body_center()
	for coin in coins:
		if not coin["taken"] and c.distance_to(coin["p"]) < 42.0:
			coin["taken"] = true
			_coins_got += 1
			SignalBus.sfx_requested.emit("coin:%.2f" % randf_range(1.0, 1.2))
	for it in items:
		if not it["taken"] and float(it["rise"]) <= 0.0 and c.distance_to(it["p"] + Vector2(0, -20)) < 50.0:
			it["taken"] = true
			_player.espresso = ESPRESSO_TIME
			SignalBus.sfx_requested.emit("bell")

func _check_hazards() -> void:
	if _player.invuln > 0.0:
		return
	var feet := _player.position
	for r in puddles:
		var pr: Rect2 = r
		if feet.x > pr.position.x + 8 and feet.x < pr.end.x - 8 and feet.y >= pr.position.y and feet.y <= pr.end.y + 4:
			_hurt()
			return
	var body := _player_rect()
	for v in vents:
		if vent_state(v) == 2:
			var p: Vector2 = v["p"]
			if body.intersects(Rect2(p.x - 18, p.y - T * 3.0, 36, T * 3.0)):
				_hurt()
				return

## Сверху — гость «сдувается» и бариста отскакивает; сбоку — бариста обжигается.
func _check_enemies() -> void:
	var pr := _player_rect()
	for e in enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var er: Rect2 = e.body_rect()
		if not pr.intersects(er):
			continue
		var from_above: bool = _player.velocity.y > 40.0 and _player.position.y < e.position.y - e.height * 0.5
		if from_above:
			e.stomp()
			_player.bounce()
			SignalBus.sfx_requested.emit("rustle")
		elif _player.invuln <= 0.0:
			_hurt()
			return

func _check_flags() -> void:
	for f in flags:
		if not f["on"] and _player.position.x >= float(f["p"].x) - 10.0 and absf(_player.position.y - float(f["p"].y)) < 200.0:
			f["on"] = true
			_checkpoint = f["p"]
			SignalBus.sfx_requested.emit("bell")

## Обжёгся или упал: минус жизнь, через секунду — с последнего флажка.
func _hurt(fell: bool = false) -> void:
	if _state != "play":
		return
	if not fell and _player.invuln > 0.0:
		return
	_lives -= 1
	_player.die()
	_state = "dead"
	_dead_left = 1.3
	SignalBus.sfx_requested.emit("wrong")
	GameManager.haptic(80)

func _finish() -> void:
	_state = "done"
	_hud.controls_on = false
	var key := str(level)
	var best: int = int(GameManager.runner_best.get(key, -1))
	var record := _coins_got > best
	if record:
		GameManager.runner_best[key] = _coins_got
	GameManager.runner_unlocked = maxi(GameManager.runner_unlocked, mini(level + 2, RunnerLevels.count()))
	GameManager.save_game()
	SignalBus.sfx_requested.emit("bell")
	var has_next := level + 1 < RunnerLevels.count()
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		_hud.show_result(true, _coins_got, _coins_total, _time, record and best >= 0, has_next))

# ---------- меню ----------
func _show_levels() -> void:
	_state = "select"
	get_tree().paused = false
	_hud.show_levels()

func _pause() -> void:
	if _state != "play":
		return
	get_tree().paused = true
	_hud.show_pause()

func _resume() -> void:
	get_tree().paused = false
	_hud.hide_overlay()
	_hud.controls_on = true

func _to_cafe() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/main.tscn")

# ---------- звуки ----------
func _play_sfx(sfx_name: String) -> void:
	var parts := sfx_name.split(":")
	var stream: AudioStream = _sfx.get(parts[0])
	if stream == null:
		var path := SFX_DIR + parts[0] + ".wav"
		if not ResourceLoader.exists(path):
			return
		stream = load(path)
		_sfx[parts[0]] = stream
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "SFX"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.pitch_scale = parts[1].to_float() if parts.size() > 1 else randf_range(0.95, 1.05)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
