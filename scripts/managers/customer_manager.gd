class_name CustomerManager
extends Node
## Очередь клиентов: появление, места, выбор клиента, заказ (напиток + выпечка),
## варка, особые способности и эффекты.
## Клиенты входят по «задней» дорожке (за спинами очереди), а уходят по «передней»,
## поэтому не проходят сквозь тех, кто стоит в очереди.
## Очередь варки: собранный заказ уходит бариста, а игрок сразу принимает следующий —
## без простоя, пока варится напиток. Бариста варит заказы по одному, по порядку.

const CUSTOMER_SCENE := preload("res://scenes/customers/customer.tscn")
## Ноги гостей — на полу перед стойкой (пол на фоне начинается с y≈915, панель интерфейса — с 958)
const SLOT_Y := 936.0
## Три места у стойки (среднее открывается с 3-го дня, см. GameManager.active_slots)
const SLOT_XS := [175.0, 375.0, 575.0]
const LANE_BACK_Y := SLOT_Y - 24.0   # дорожка входа (за очередью)
const LANE_FRONT_Y := SLOT_Y + 14.0  # дорожка выхода (перед очередью)
const ENTRY := Vector2(50, LANE_BACK_Y)
const FLY_TIME := 0.45                     # полёт напитка от бариста к клиенту
## Реплики при приёме заказа и действие бариста к каждой
const TAKE_PHRASES := [["Принял: %s!", "thumbs"], ["%s? Сейчас!", "nod"], ["Так, %s…", "think"]]
const SERVE_PHRASES := ["Держите!", "Приятного аппетита!", "Готово!", "Ваш %s!"]

var layer: Node2D
var barista: Barista
var customers: Array[Customer] = []
var selected: Customer = null
var brew_left := 0.0
var brew_total := 1.0
var _brewing: Customer = null
var _brew_queue: Array[Customer] = []
var _spawn_timer := 0.0
var _announced: Customer = null

static func slot_pos(i: int) -> Vector2:
	return Vector2(SLOT_XS[i], SLOT_Y)

## Где встать бариста, обслуживая гостя: в просвете между местами, а не за спиной
## гостя — иначе голова гостя закрывает лицо бариста.
static func barista_x(slot_index: int) -> float:
	return 275.0 if slot_index == 0 else 475.0

func _ready() -> void:
	SignalBus.ingredient_pressed.connect(_on_ingredient)
	SignalBus.progress_reset.connect(_on_reset)
	SignalBus.treat_all.connect(_on_treat_all)

## Гости приходят по расписанию, даже когда все места заняты: тогда ждут у входа
## (door_wait — сколько каждый уже ждёт). Прождал DOOR_PATIENCE — уходит, рейтинг падает.
const DOOR_PATIENCE := 15.0
const DOOR_MAX := 4
var door_wait: Array[float] = []

func _process(delta: float) -> void:
	if layer == null or GameManager.is_over:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = GameManager.spawn_interval()
		if door_wait.size() < DOOR_MAX:
			door_wait.append(0.0)
	# у входа: стареют, самые нетерпеливые уходят, первый в очереди занимает свободное место
	for i in door_wait.size():
		door_wait[i] += delta
	while not door_wait.is_empty() and door_wait[0] >= DOOR_PATIENCE:
		door_wait.pop_front()
		GameManager.register_walkaway()
	if not door_wait.is_empty() and _spawn():
		door_wait.pop_front()
	_update_brew(delta)

func current() -> Customer:
	if selected != null and is_instance_valid(selected) and selected in customers and selected.is_orderable():
		return selected
	return null

func is_brewing() -> bool:
	return _brewing != null

func _progress() -> int:
	var c := current()
	return c.progress if c != null else 0

## Гость занимает место до конца выхода, включая анимацию на коврике.
func _free_slot() -> int:
	var used := {}
	for n in layer.get_children():
		var c := n as Customer
		if c == null or c.is_queued_for_deletion():
			continue
		if c.slot >= 0:
			used[c.slot] = true
		if c.reserved_slot >= 0:
			used[c.reserved_slot] = true
	for i in GameManager.active_slots():
		if not used.has(i):
			return i
	return -1

func _spawn() -> bool:
	var s := _free_slot()
	if s < 0:
		return false
	var c: Customer = CUSTOMER_SCENE.instantiate()
	layer.add_child(c)
	c.position = ENTRY
	var t := GameManager.pick_customer_type()
	var r := GameManager.pick_recipe_for(t)
	var vip := GameManager.is_vip()
	var p := GameManager.pick_pastry_for(t)
	var patience := GameManager.patience_for(r) * t.patience_mult * (0.7 if vip else 1.0)
	if p != null:
		patience += 3.0  # на выпечку нужно чуть больше времени
	c.setup(t, r, patience, s, vip)
	c.pastry = p
	var target := slot_pos(s)
	var path: Array[Vector2] = [Vector2(target.x - 50.0, LANE_BACK_Y), target]
	c.go_path(path)
	c.arrived.connect(_on_arrived.bind(c))
	c.patience_out.connect(_on_patience_out)
	customers.append(c)
	return true

func _exit_path(c: Customer) -> Array[Vector2]:
	var path: Array[Vector2] = [Vector2(c.position.x - 26.0, LANE_FRONT_Y), Vector2(ENTRY.x + 62.0, LANE_FRONT_Y), ENTRY]
	return path

func _on_arrived(c: Customer) -> void:
	SignalBus.sfx_requested.emit("bell")
	if c.vip:
		SignalBus.barista_mood.emit("surprise")
		SignalBus.barista_say.emit("О, VIP-гость!", 2.0, "wave")
	_refresh_order()

## Следующий клиент для заказа — тот, кто ждёт дольше всех (меньше всего терпения в запасе).
func _next_orderable() -> Customer:
	var best: Customer = null
	for c in customers:
		if c.is_orderable() and (best == null or c.patience < best.patience):
			best = c
	return best

func _refresh_order() -> void:
	if current() == null:
		selected = _next_orderable()
	var cur := current()
	for c in customers:
		c.set_selected(c == cur)
	var prog := _progress()
	if cur != null and barista != null:
		barista.move_to_x(barista_x(cur.slot))
	# после закрытия кофейни бариста не принимает заказы (не перебивает «Мы закрываемся…»)
	if cur != null and cur != _announced and not GameManager.is_over:
		_announced = cur
		var ph: Array = TAKE_PHRASES.pick_random()
		SignalBus.barista_say.emit(String(ph[0]) % cur.recipe.display_name, 1.6, ph[1])
	SignalBus.order_changed.emit(cur, prog, is_brewing())

func _unhandled_input(event: InputEvent) -> void:
	if layer == null or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	# координата берётся из самого события касания (а не из курсора окна)
	# и переводится в систему слоя клиентов — с учётом растяжения экрана и тряски
	var local := layer.make_input_local(mb) as InputEventMouseButton
	var p := local.position
	# клиенты крупные и могут перекрываться — выбираем того, кто ближе к пальцу
	var best: Customer = null
	var best_d := INF
	for c in customers:
		if not c.is_orderable():
			continue
		var d := c.hit_distance(p)
		if d >= 0.0 and d < best_d:
			best = c
			best_d = d
	if best == null:
		return
	best.poke()
	if best != current():
		# прогресс заказа хранится у клиента — переключаться можно без потерь
		selected = best
		SignalBus.sfx_requested.emit("click")
		GameManager.haptic(10)
		_refresh_order()
	get_viewport().set_input_as_handled()

## Нажатие ингредиента. Каждое нажатие тратит порцию со склада — и ошибочное тоже.
## Пусто — начинается пополнение (за монеты). Без заказа нажатие доливает запас заранее.
func _on_ingredient(key: String) -> void:
	if GameManager.is_over:
		return
	if key == "p" and not GameManager.pastry_unlocked():
		return  # выпечка ещё под замком
	if GameManager.is_restocking(key):
		SignalBus.sfx_requested.emit("wrong")
		return
	var c := current()
	if c == null or int(GameManager.stock[key]) <= 0:
		if GameManager.start_restock(key):
			var nm: String = GameManager.INGREDIENT_NAMES[key]
			SignalBus.barista_say.emit(("Нужно больше: %s!" if c != null else "Доливаю: %s") % nm.to_lower(), 1.4, "busy")
		return
	GameManager.use_stock(key)
	var steps := c.steps()
	if c.progress < steps.size() and steps[c.progress] == key:
		c.progress += 1
		# звук повышается с каждым шагом, как мелодия
		SignalBus.sfx_requested.emit("rustle" if key == "p" else "click:%.2f" % (1.0 + 0.12 * c.progress))
		SignalBus.ingredient_ok.emit(key, c.progress)
		GameManager.haptic(15)
		barista.tap_pulse()
		if c.progress >= steps.size():
			_queue_brew(c)
	else:
		c.progress = 0
		c.shake_bubble()
		SignalBus.sfx_requested.emit("wrong")
		SignalBus.ingredient_wrong.emit(key)
		SignalBus.order_failed.emit()
		GameManager.haptic(60)
		GameManager.register_mistake()
	_refresh_order()

## Заказ собран: клиент ждёт бариста (терпение «заморожено»), игрок берёт следующего.
func _queue_brew(c: Customer) -> void:
	c.serving = true
	c.brew_ratio = 0.0
	_brew_queue.append(c)
	SignalBus.order_completed.emit()
	if _brewing == null:
		_start_next_brew()
	elif _brew_queue.size() >= 2:
		SignalBus.barista_say.emit("Уже несу! Ещё %d в очереди" % _brew_queue.size(), 1.4, "busy")

func _start_next_brew() -> void:
	while not _brew_queue.is_empty():
		var c: Customer = _brew_queue.pop_front()
		if is_instance_valid(c) and c in customers:
			_brewing = c
			brew_total = GameManager.brew_time(c.recipe)
			brew_left = brew_total
			barista.work(brew_total + 0.15)
			SignalBus.sfx_requested.emit("pour")
			return
	_brewing = null

func _update_brew(delta: float) -> void:
	if _brewing == null:
		return
	if not is_instance_valid(_brewing) or not (_brewing in customers):
		_brewing = null
		_start_next_brew()
		return
	brew_left -= delta
	var r := clampf(1.0 - brew_left / brew_total, 0.0, 1.0)
	_brewing.brew_ratio = maxf(r, 0.02)
	if brew_left <= 0.0:
		var c := _brewing
		_brewing = null
		brew_left = 0.0
		_serve(c)
		_start_next_brew()
		_refresh_order()

func _serve(c: Customer) -> void:
	var ratio := c.patience / c.max_patience
	var total := GameManager.register_sale(c.recipe, ratio, c.vip, c.ctype.tip_mult, c.pastry)
	GameManager.apply_ability(c.ctype, ratio)
	customers.erase(c)
	if selected == c:
		selected = null
	barista.celebrate()
	var line: String = SERVE_PHRASES.pick_random()
	if line.contains("%s"):
		line = line % c.recipe.display_name
	SignalBus.barista_say.emit(line, 1.6, "serve")
	GameManager.haptic(40)
	_fly_items(c)
	var head := c.position + Vector2(0, c.head_y() - 40.0)
	# «+N» и монеты появляются, когда напиток долетел до клиента
	_float_text(head, "+%d" % total, Color("#ffd166"), FLY_TIME)
	var coins_from := c.position + Vector2(0, c.head_y() * 0.6)
	if GameManager.profit_popups:
		get_tree().create_timer(FLY_TIME, false).timeout.connect(func() -> void: SignalBus.coins_fly.emit(coins_from, total))
	c.leave(true, _exit_path(c), FLY_TIME)

func _on_patience_out(c: Customer) -> void:
	customers.erase(c)
	_brew_queue.erase(c)
	if selected == c:
		selected = null
	_float_text(c.position + Vector2(0, c.head_y() - 40.0), "−5", Color("#ff7a6b"))
	c.leave(false, _exit_path(c))
	GameManager.register_loss()
	_refresh_order()

func _on_treat_all(seconds: float) -> void:
	for c in customers:
		if c.is_waiting():
			c.patience = minf(c.max_patience, c.patience + seconds)
			c.poke()

func _on_reset() -> void:
	if layer != null:
		for n in layer.get_children():
			if n is Customer:
				n.queue_free()
	customers.clear()
	_brew_queue.clear()
	_brewing = null
	selected = null
	brew_left = 0.0
	_spawn_timer = 0.0
	door_wait.clear()
	_announced = null
	if barista != null:
		barista.stop_work()
	_refresh_order()

# ---------- эффекты ----------
## Готовый напиток (и выпечка) летят из рук бариста к клиенту по дуге — в руки.
func _fly_items(c: Customer) -> void:
	var origin := barista.position + Vector2(0, -70)
	var items: Array[Texture2D] = []
	if c.recipe.icon != null:
		items.append(c.recipe.icon)
	if c.pastry != null and c.pastry.icon != null:
		items.append(c.pastry.icon)
	for i in items.size():
		var s := Sprite2D.new()
		s.texture = items[i]
		var k := (84.0 if i == 0 else 56.0) / maxf(s.texture.get_width(), s.texture.get_height())
		var base := Vector2(k, k)
		var from := origin + Vector2(i * 30.0, 0.0)
		# прямо в руки: там предмет и останется (Customer._take_items)
		var to := c.position + c.hold_offset(i)
		var peak := minf(from.y, to.y) - 120.0
		var spin := 0.35 * signf(to.x - from.x)
		s.scale = base
		s.position = from
		s.z_index = 10
		layer.add_child(s)
		var tw := create_tween()
		var fly := tw.tween_method(_fly_step.bind(s, from, to, peak, spin, base), 0.0, 1.0, FLY_TIME)
		fly.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(s, "scale", base * 0.3, 0.15).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(s, "modulate:a", 0.0, 0.15)
		tw.tween_callback(s.queue_free)

func _fly_step(t: float, s: Sprite2D, from: Vector2, to: Vector2, peak: float, spin: float, base: Vector2) -> void:
	s.position = Motion.arc(from, to, peak, t)
	s.rotation = sin(t * PI) * spin
	s.scale = base * (1.0 + 0.25 * sin(t * PI))

## Всплывающий текст («+18», «−5») над клиентом: выскакивает с пружинкой и уплывает вверх.
func _float_text(pos: Vector2, text: String, col: Color, delay: float = 0.0) -> void:
	if not GameManager.profit_popups:
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#2a1a0f"))
	l.add_theme_constant_override("outline_size", 10)
	l.size = Vector2(160, 50)
	l.pivot_offset = l.size * 0.5
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(clampf(pos.x - 80.0, 0.0, 560.0), pos.y)
	l.z_index = 10
	l.scale = Vector2(0.3, 0.3)
	l.modulate.a = 0.0
	layer.add_child(l)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(l, "modulate:a", 1.0, 0.1)
	tw.parallel().tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", pos.y - 90.0, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tw.tween_callback(l.queue_free)
