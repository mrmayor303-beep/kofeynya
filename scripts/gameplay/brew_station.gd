class_name BrewStation
extends Node2D
## Чашка в панели заказа (справа): пустая фарфоровая чашка наполняется по шагам рецепта —
## поверхность напитка поднимается, цвет смешивается (кофе, молоко, сироп), брызги на тапах,
## готовый напиток с молоком — сердечко на пенке,
## выпечка «выпрыгивает» на блюдце, собранный заказ — «пружинка» и галочка.
## Раньше чашка стояла на стойке, но крупные клиенты её загораживали.
## Начало координат — центр основания чашки. Узел создаёт HUD.

const CUP_H := 54.0
const CUP_TEX := preload("res://assets/art/props/empty_cup.png")
## Отверстие чашки в долях картинки: поверхность напитка почти пустой и полной чашки
## (центр и полуоси эллипса)
const LIQ_LOW := [Vector2(0.40, 0.43), Vector2(0.20, 0.085)]
const LIQ_HIGH := [Vector2(0.395, 0.30), Vector2(0.335, 0.21)]
const COFFEE := Color("#4a2816")
const MILK := Color("#d9b48c")
const SYRUP := Color("#c07a3a")
const PASTRY_H := 24.0
const SPLASH := {"c": Color("#6b4226"), "m": Color("#f4f1ea"), "s": Color("#ffb347"), "p": Color("#f0c27a")}
const HOLD_TIME := 0.45   # сколько показываем собранный заказ перед следующим

var _cup := Node2D.new()
var _cup_sprite := Sprite2D.new()
var _liquid := Node2D.new()
var _liquid_color := COFFEE
var _target_color := COFFEE
var _has_milk := false
var _pastry_ghost := Sprite2D.new()
var _pastry_fill := Sprite2D.new()
var _burst := CPUParticles2D.new()
var _check := Node2D.new()
var _cust: Customer
var _goal := 0.0
var _shown := 0.0
var _pastry_done := false
var _wobble := 0.0
var _t := 0.0
var _appear := 0.0
var _pastry_pop := 0.0
var _done := 0.0
var _hold := 0.0
var _pending: Array = []   # заказ, пришедший во время показа «готово»: [клиент, шаг]

func _ready() -> void:
	visible = false
	# выпечка ещё не положена — светлый полупрозрачный силуэт
	var ghost := Color(0.95, 0.9, 0.82, 0.28)
	_cup_sprite.texture = CUP_TEX
	_cup_sprite.centered = false
	var k := CUP_H / CUP_TEX.get_height()
	_cup_sprite.scale = Vector2(k, k)
	# отверстие чашки (0,39 ширины) — по центру узла, ручка уходит вправо
	_cup_sprite.position = Vector2(-CUP_TEX.get_width() * k * 0.39, -CUP_H)
	_cup.add_child(_cup_sprite)
	_liquid.draw.connect(_draw_liquid)
	_cup.add_child(_liquid)
	add_child(_cup)
	_pastry_ghost.centered = false
	_pastry_ghost.modulate = ghost
	_pastry_fill.centered = false
	add_child(_pastry_ghost)
	add_child(_pastry_fill)

	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var soft := GradientTexture2D.new()
	soft.gradient = g
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	_burst.texture = soft
	_burst.emitting = false
	_burst.one_shot = true
	_burst.amount = 16
	_burst.lifetime = 0.55
	_burst.explosiveness = 1.0
	_burst.direction = Vector2(0, -1)
	_burst.spread = 70.0
	_burst.gravity = Vector2(0, 420)
	_burst.initial_velocity_min = 110.0
	_burst.initial_velocity_max = 200.0
	_burst.scale_amount_min = 0.1
	_burst.scale_amount_max = 0.2
	_burst.position = Vector2(0, -CUP_H * 0.9)
	add_child(_burst)
	_check.draw.connect(_draw_check)
	add_child(_check)

	SignalBus.ingredient_ok.connect(_on_ok)
	SignalBus.order_changed.connect(_on_order)
	SignalBus.order_completed.connect(_on_completed)

func _on_order(c: Customer, progress: int, _brewing: bool) -> void:
	if _hold > 0.0:
		_pending = [c, progress]   # покажем после «галочки»
		return
	update_order(c, progress)

func update_order(c: Customer, progress: int) -> void:
	if c == null or not is_instance_valid(c):
		visible = false
		_cust = null
		return
	if c != _cust:
		_cust = c
		_shown = 0.0
		_setup_cup(c.pastry != null)
		_setup_pastry(c.pastry)
		_appear = 0.0
		scale = Vector2(0.01, 0.01)
	visible = true
	var n := c.recipe.ingredients.size()
	_goal = clampf(float(mini(progress, n)) / float(n), 0.0, 1.0)
	_target_color = _mix(c.recipe.ingredients, mini(progress, n))
	var done := c.pastry != null and progress >= c.steps().size()
	if done and not _pastry_done:
		_pastry_pop = 1.0
	_pastry_done = done

## Заказ собран: чашка полная, «пружинка» и зелёная галочка, затем — следующий заказ.
func _on_completed() -> void:
	if not visible:
		return
	_goal = 1.0
	# последний шаг сюда не доходит через order_changed (сразу «готово») — досмешиваем весь рецепт
	if _cust != null and is_instance_valid(_cust):
		_target_color = _mix(_cust.recipe.ingredients, _cust.recipe.ingredients.size())
	_pastry_done = _pastry_ghost.visible
	_done = 1.0
	_hold = HOLD_TIME
	_pending = []
	_wobble = 1.0

func _setup_cup(with_pastry: bool) -> void:
	_cup.position.x = -14.0 if with_pastry else -4.0
	_liquid_color = COFFEE
	_target_color = COFFEE
	_has_milk = false

## Цвет напитка после первых n шагов: кофе, молоко светлит, сироп даёт карамельный оттенок.
func _mix(steps: PackedStringArray, n: int) -> Color:
	var c := COFFEE
	_has_milk = false
	for i in n:
		match steps[i]:
			"m":
				c = c.lerp(MILK, 0.55)
				_has_milk = true
			"s":
				c = c.lerp(SYRUP, 0.35)
	return c

## Поверхность напитка в чашке: эллипс поднимается и растёт с наполнением; блик,
## пенка по краю, если есть молоко, и сердечко латте-арт, когда заказ собран.
func _draw_liquid() -> void:
	var f := _shown
	if f < 0.02:
		return
	var k := _cup_sprite.scale.x
	var size := Vector2(CUP_TEX.get_width(), CUP_TEX.get_height()) * k
	var e := ease(f, 0.7)
	var cn: Vector2 = (LIQ_LOW[0] as Vector2).lerp(LIQ_HIGH[0], e) * size + _cup_sprite.position
	var r: Vector2 = (LIQ_LOW[1] as Vector2).lerp(LIQ_HIGH[1], e) * size
	_liquid.draw_set_transform(cn, 0.0, Vector2(1.0, r.y / r.x))
	_liquid.draw_circle(Vector2.ZERO, r.x, _liquid_color)
	if _has_milk:
		_liquid.draw_arc(Vector2.ZERO, r.x * 0.92, 0.0, TAU, 32, Color(0.98, 0.93, 0.84, 0.75), r.x * 0.12)
	# блик
	_liquid.draw_circle(Vector2(-r.x * 0.35, -r.x * 0.35), r.x * 0.22, Color(1, 1, 1, 0.18))
	if _has_milk and _done > 0.0 or (_has_milk and f >= 0.999):
		# сердечко на пенке
		var h := r.x * 0.32
		var col := Color(0.99, 0.95, 0.88, 0.95)
		_liquid.draw_circle(Vector2(-h * 0.5, -h * 0.15), h * 0.55, col)
		_liquid.draw_circle(Vector2(h * 0.5, -h * 0.15), h * 0.55, col)
		_liquid.draw_colored_polygon(PackedVector2Array([Vector2(-h * 1.02, 0.05 * h), Vector2(h * 1.02, 0.05 * h), Vector2(0, h * 1.15)]), col)
	_liquid.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _setup_pastry(p: PastryData) -> void:
	var has := p != null and p.icon != null
	_pastry_ghost.visible = has
	_pastry_fill.visible = false
	if not has:
		return
	var tex := p.icon
	var k := PASTRY_H / tex.get_height()
	for s in [_pastry_ghost, _pastry_fill]:
		s.texture = tex
		s.scale = Vector2(k, k)
		s.position = Vector2(26.0 - tex.get_width() * k * 0.5, -PASTRY_H)

func _on_ok(key: String, _progress: int) -> void:
	_wobble = 1.0
	if not GameManager.effects:
		return
	_burst.color = SPLASH.get(key, Color.WHITE)
	_burst.position.x = 26.0 if key == "p" else _cup.position.x
	_burst.restart()



func _process(delta: float) -> void:
	_t += delta
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			_done = 0.0
			if _pending.size() == 2:
				var pc: Customer = _pending[0]
				update_order(pc, int(_pending[1]))
			else:
				visible = false
				_cust = null
			_pending = []
	if not visible:
		return
	_shown = lerpf(_shown, _goal, Motion.follow(9.0, delta))
	if absf(_shown - _goal) < 0.002:
		_shown = _goal
	_wobble = move_toward(_wobble, 0.0, delta * 4.0)
	_appear = move_toward(_appear, 1.0, delta * 5.0)
	_pastry_pop = move_toward(_pastry_pop, 0.0, delta * 4.0)
	_cup.rotation = sin(_t * 34.0) * 0.1 * _wobble
	var s := Motion.back_out(_appear, 2.0) * (1.0 + 0.15 * sin(_done * PI))
	scale = Vector2(s, s)
	_liquid_color = _liquid_color.lerp(_target_color, Motion.follow(8.0, delta))
	_liquid.queue_redraw()
	_pastry_fill.visible = _pastry_done and _pastry_ghost.visible
	var ptex := _pastry_ghost.texture
	if _pastry_fill.visible and ptex != null:
		# растёт от низа по центру, а не от левого верхнего угла
		var ps := 1.0 + 0.3 * sin(_pastry_pop * PI)
		var gs := _pastry_ghost.scale
		var size := Vector2(ptex.get_width(), ptex.get_height()) * gs
		_pastry_fill.scale = gs * ps
		_pastry_fill.position = _pastry_ghost.position - size * (ps - 1.0) * Vector2(0.5, 1.0)
	if _done > 0.0:
		_done = move_toward(_done, 0.0, delta * 1.6)
	_check.queue_redraw()

func _draw_check() -> void:
	if _hold <= 0.0:
		return
	var a := clampf(_hold / 0.15, 0.0, 1.0)
	var k := Motion.back_out(clampf((HOLD_TIME - _hold) / 0.2, 0.0, 1.0), 2.5)
	var c := Vector2(22, -CUP_H + 8)
	_check.draw_circle(c, 13.0 * k, Color(0.24, 0.72, 0.42, a))
	_check.draw_polyline(PackedVector2Array([c + Vector2(-6, 0) * k, c + Vector2(-1.5, 5) * k, c + Vector2(7, -5) * k]),
		Color(1, 1, 1, a), 3.0 * k)
