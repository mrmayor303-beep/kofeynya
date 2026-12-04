extends Node2D
## Техника на задней стойке (позади бариста, затемняется ночью вместе с залом):
## кофемашина, кофемолка, кувшин для молока, медный чайник — с анимацией.
##   кофемашина — пока бариста варит: мелко дрожит, в чашки бегут струйки кофе, над ними пар;
##                на «Молоко» — пар из трубки капучинатора;
##   кофемолка  — на «Кофе»: вибрирует, из носика сыплется молотый кофе;
##   кувшин     — на «Молоко»: подпрыгивает и наклоняется, летят капли;
##   чайник     — из носика всё время чуть идёт пар; пока варится американо — наклоняется и льёт.
## Пополнение запаса кофе/молока — кофемолка/кувшин тоже подпрыгивают.
## Картинки готовит tools/props/prep_props.gd (assets/art/props/).

## Поверхность задней стойки на фоне зала (y) — на неё ставим низ предметов
const SHELF_Y := 525.0
## Предмет: картинка, центр по x, высота на экране
const MACHINE := ["res://assets/art/props/espresso_machine.png", 187.0, 134.0]
const GRINDER := ["res://assets/art/props/grinder.png", 296.0, 108.0]
const PITCHER := ["res://assets/art/props/milk_pitcher.png", 340.0, 40.0]
const KETTLE := ["res://assets/art/props/kettle.png", 480.0, 52.0]
## Точки на картинках (доли ширины/высоты): носики, рожки, чашки под ними
const MACHINE_SPOUTS := [Vector2(0.335, 0.6), Vector2(0.575, 0.6)]
const MACHINE_CUPS := [Vector2(0.32, 0.72), Vector2(0.545, 0.72)]
const MACHINE_WAND := Vector2(0.84, 0.74)
const GRINDER_SPOUT := Vector2(0.28, 0.58)
const PITCHER_SPOUT := Vector2(0.07, 0.14)
const KETTLE_SPOUT := Vector2(0.03, 0.22)

var _machine: Sprite2D
var _grinder: Sprite2D
var _pitcher: Sprite2D
var _kettle: Sprite2D
var _streams := Node2D.new()
var _cup_steam: Array[CPUParticles2D] = []
var _wand_steam: CPUParticles2D
var _powder: CPUParticles2D
var _drops: CPUParticles2D
var _kettle_steam: CPUParticles2D
var _mgr: CustomerManager
var _t := 0.0
var _brew := 0.0        # кофемашина работает (0 -> 1, плавно)
var _grind := 0.0       # кофемолка вибрирует (1 -> 0)
var _pour := 0.0        # кувшин наклоняется (1 -> 0)
var _kettle_tilt := 0.0 # чайник наклонён (0 -> 1)
var _hop := {}          # «подпрыжка» предметов при пополнении

func _ready() -> void:
	_machine = _place(MACHINE)
	_grinder = _place(GRINDER)
	_pitcher = _place(PITCHER)
	_kettle = _place(KETTLE)
	var soft := _soft_texture()
	for i in 2:
		var s := _particles(soft, Color(1, 1, 1, 0.5), 6, 1.4, Vector2(0, -1), 14.0, Vector2(2, -16), 10.0, 18.0, 0.06, 0.12)
		s.position = _at(_machine, MACHINE_CUPS[i]) + Vector2(0, -2)
		_cup_steam.append(s)
	_wand_steam = _particles(soft, Color(1, 1, 1, 0.6), 14, 0.8, Vector2(0.3, -1), 25.0, Vector2(0, -30), 25.0, 45.0, 0.08, 0.16)
	_wand_steam.position = _at(_machine, MACHINE_WAND)
	_wand_steam.one_shot = true
	_wand_steam.explosiveness = 0.3
	_powder = _particles(soft, Color("#5a3720"), 12, 0.45, Vector2(0, 1), 12.0, Vector2(0, 120), 10.0, 25.0, 0.02, 0.04)
	_powder.position = _at(_grinder, GRINDER_SPOUT)
	_powder.one_shot = true
	_powder.explosiveness = 0.4
	_drops = _particles(soft, Color(0.98, 0.96, 0.9, 0.95), 8, 0.4, Vector2(-1, -0.6), 30.0, Vector2(0, 260), 40.0, 70.0, 0.025, 0.04)
	_drops.one_shot = true
	_drops.explosiveness = 0.8
	_kettle_steam = _particles(soft, Color(1, 1, 1, 0.35), 5, 1.6, Vector2(-0.2, -1), 12.0, Vector2(-3, -10), 6.0, 12.0, 0.05, 0.1)
	_kettle_steam.position = _at(_kettle, KETTLE_SPOUT)
	_kettle_steam.emitting = true
	_streams.draw.connect(_draw_streams)
	add_child(_streams)
	_mgr = get_parent().get_node_or_null("CustomerManager") as CustomerManager
	SignalBus.ingredient_ok.connect(_on_ok)
	SignalBus.restock_changed.connect(_on_restock)

## Ставит предмет низом на заднюю стойку; точка узла — середина низа.
func _place(p: Array) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(p[0])
	var k: float = float(p[2]) / s.texture.get_height()
	s.scale = Vector2(k, k)
	s.centered = false
	s.offset = Vector2(-s.texture.get_width() * 0.5, -s.texture.get_height())
	s.position = Vector2(p[1], SHELF_Y)
	add_child(s)
	return s

## Точка на картинке предмета (доли) в координатах этого узла (без поворота предмета).
func _at(s: Sprite2D, uv: Vector2) -> Vector2:
	var size := Vector2(s.texture.get_width(), s.texture.get_height()) * s.scale
	return s.position + Vector2((uv.x - 0.5) * size.x, (uv.y - 1.0) * size.y)

## То же с учётом наклона предмета (вращение вокруг середины низа).
func _at_rot(s: Sprite2D, uv: Vector2) -> Vector2:
	return s.position + (_at(s, uv) - s.position).rotated(s.rotation)

func _soft_texture() -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t

func _particles(tex: Texture2D, col: Color, amount: int, life: float, dir: Vector2, spread: float,
		grav: Vector2, v_min: float, v_max: float, s_min: float, s_max: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = amount
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.gravity = grav
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.scale_amount_min = s_min
	p.scale_amount_max = s_max
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(col, 0.0), col, Color(col, 0.0)])
	p.color_ramp = fade
	p.emitting = false
	add_child(p)
	return p

func _on_ok(key: String, _progress: int) -> void:
	if key == "c":
		_grind = 1.0
		if GameManager.effects:
			_powder.restart()
	elif key == "m":
		_pour = 1.0
		if GameManager.effects:
			_drops.position = _at(_pitcher, PITCHER_SPOUT) + Vector2(-2, -10)
			_drops.restart()
			_wand_steam.restart()

func _on_restock(key: String, ratio: float) -> void:
	if ratio == 0.0:
		_hop[key] = 1.0

func _process(delta: float) -> void:
	_t += delta
	var brewing := _mgr != null and _mgr.is_brewing()
	_brew = move_toward(_brew, 1.0 if brewing else 0.0, delta * 3.0)
	_grind = move_toward(_grind, 0.0, delta * 2.8)
	_pour = move_toward(_pour, 0.0, delta * 2.2)
	for k in _hop.keys():
		_hop[k] = move_toward(float(_hop[k]), 0.0, delta * 2.0)
	var americano := brewing and _mgr._brewing != null and is_instance_valid(_mgr._brewing) and _mgr._brewing.recipe.id == "americano"
	_kettle_tilt = move_toward(_kettle_tilt, 1.0 if americano else 0.0, delta * 3.0)

	# кофемашина: мелкая дрожь, пока варит
	_machine.position = Vector2(MACHINE[1] + sin(_t * 61.0) * 0.7 * _brew, SHELF_Y + absf(sin(_t * 47.0)) * -0.5 * _brew)
	for s in _cup_steam:
		s.emitting = _brew > 0.5 and GameManager.effects
	# кофемолка: вибрация и «подпрыжка» при пополнении зёрен
	var gh := _hop_curve(float(_hop.get("c", 0.0)))
	_grinder.position = Vector2(GRINDER[1] + sin(_t * 75.0) * 1.4 * _grind, SHELF_Y - gh * 8.0)
	_grinder.rotation = sin(_t * 53.0) * 0.02 * _grind
	# кувшин: прыжок с наклоном носиком к машине
	var ph := maxf(_hop_curve(_pour), _hop_curve(float(_hop.get("m", 0.0))))
	_pitcher.position = Vector2(PITCHER[1], SHELF_Y - ph * 10.0)
	_pitcher.rotation = -0.45 * sin(PI * _pour)
	# чайник: наклон, пока варится американо
	_kettle.rotation = -0.32 * smoothstep(0.0, 1.0, _kettle_tilt) + sin(_t * 1.7) * 0.004
	_kettle_steam.position = _at_rot(_kettle, KETTLE_SPOUT)
	_kettle_steam.emitting = GameManager.effects
	_streams.queue_redraw()

## Подъём-опускание: 1 -> 0 даёт одну дугу.
func _hop_curve(v: float) -> float:
	return sin(PI * clampf(v, 0.0, 1.0))

## Струйки кофе из рожков в чашки и струя воды из чайника.
func _draw_streams() -> void:
	if _brew > 0.05:
		for i in 2:
			var a := _at(_machine, MACHINE_SPOUTS[i])
			var b := _at(_machine, MACHINE_CUPS[i])
			var wob := sin(_t * 20.0 + i) * 0.4
			var col := Color(0.32, 0.17, 0.08, 0.9 * _brew)
			_streams.draw_line(a + Vector2(wob, 0), b + Vector2(-wob, -1), col, 1.6)
	if _kettle_tilt > 0.6:
		# вода из носика чайника падает на стойку тонкой дугой
		var tip := _at_rot(_kettle, KETTLE_SPOUT)
		var pts := PackedVector2Array()
		for j in 6:
			var u := j / 5.0
			pts.append(tip + Vector2(-u * 6.0, u * u * 26.0))
		_streams.draw_polyline(pts, Color(0.85, 0.92, 1.0, 0.55 * (_kettle_tilt - 0.6) / 0.4), 1.4)
