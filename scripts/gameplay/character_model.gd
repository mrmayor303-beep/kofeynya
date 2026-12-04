extends Sprite2D
## Объёмный персонаж в прозрачном слое. Точка (0, 0) совпадает с ногами.

## Размер картинки персонажа: примерно 1:1 с экраном (гость ~460 px), чтобы не растягивать
const VIEW_SIZE := Vector2i(384, 576)
const CAMERA_HEIGHT := 2.8
const FLOOR_Y := 266.0 / 288.0
const MODEL_HEIGHT := 2.3
const STEP_LENGTH := 0.49
const STANCE := 0.58
const TURN_SPEED := 10.0
## Длина бедра и голени. Чуть короче расстояния «таз — лодыжка» в шаге,
## поэтому нога почти прямая и персонаж не идёт вприсядку.
const LEG_SEGMENT := 0.392
## Подъём стопы в шаге
const FOOT_LIFT := 0.11
## Перерисовываем 3D-сцену не чаще 30 раз в секунду
const RENDER_STEP := 1.0 / 30.0
const SKIN := Color("#eab28a")
const INK := Color("#302023")
## Рот и брови (координаты в голове)
const MOUTH_Y := -0.158
const BROW_Y := 0.076
## Где кисть, когда персонаж несёт покупку (x — от середины, для правой руки; y — высота; z — вперёд)
const CARRY_HAND := Vector3(0.2, 1.17, 0.3)
## Портрет для окна заказа: высота кадра и точка, на которую смотрит камера
## Низ кадра — по плечам, чтобы воротник не превращался в «подкову»
const PORTRAIT_SIZE := 0.9
const PORTRAIT_LOOK := Vector3(0, 1.95, 0)

const WARDROBE := {
	"student": ["#53698b", "#3e3c47", "#50332c", "#353647", "#8b6656"],
	"freelancer": ["#564f65", "#6f5260", "#9b432b", "#e3d8c9", "#45333d"],
	"intellectual": ["#795149", "#504651", "#52362d", "#e5caa2", "#504040"],
	"tourist": ["#926047", "#556780", "#412c24", "#d5bf9f", "#8c634c"],
	"barista": ["#e0c3a0", "#42404a", "#473029", "#594035", "#4d3433"],
}

static var _sphere: SphereMesh
static var _glasses_ring: TorusMesh
static var _materials: Dictionary = {}

var facing := 0.0
## Грусть 0..1 (брови «домиком», уголки рта вниз) — у бариста на реплики с действием "sad"
var sad := 0.0
var _view := SubViewport.new()
var _rig := Node3D.new()
var _body := Node3D.new()
var _head := Node3D.new()
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _shoes: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _brows: Array[MeshInstance3D] = []
var _mouth: MeshInstance3D
## Пятно цвета кожи, закрывающее половину рта: сверху — улыбка «D», снизу — сердитая дуга
var _mouth_cover: MeshInstance3D
var _camera := Camera3D.new()
var _phase := 0.0
var _walk := 0.0
var _time := 0.0
var _render_time := 0.0
var _blink_at := 2.0

## view_size — размер картинки персонажа (меньше — дешевле; пропорция 2:3).
func build(id: String, height: float, view_size: Vector2i = VIEW_SIZE) -> void:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.height = 2.0
		_sphere.radius = 1.0
		_sphere.radial_segments = 20
		_sphere.rings = 12
		_glasses_ring = TorusMesh.new()
		_glasses_ring.inner_radius = 0.81
		_glasses_ring.outer_radius = 1.0
		_glasses_ring.rings = 20
		_glasses_ring.ring_segments = 6
	_view.size = view_size
	_view.own_world_3d = true
	_view.transparent_bg = true
	# сглаживание краёв (без него кепки и волосы «лесенкой»)
	_view.msaa_3d = Viewport.MSAA_4X
	# кадр рисуется только когда поза обновилась (см. pose), а не каждый кадр игры
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	_view.add_child(_rig)
	_rig.add_child(_body)
	_body.add_child(_head)
	_head.position = Vector3(0, 1.89, 0)

	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = CAMERA_HEIGHT
	_camera.near = 0.1
	_camera.far = 12.0
	_view.add_child(_camera)
	# look_at_from_position работает и до добавления модели в сцену (look_at — нет)
	_camera.look_at_from_position(Vector3(0, 2.07, 5), Vector3(0, 0.83, 0))
	_camera.v_offset = 0.35
	_camera.current = true

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff1e6")
	env.environment.ambient_light_energy = 0.7
	_view.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -32, 0)
	key.light_color = Color("#fff3e8")
	key.light_energy = 0.86
	_view.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-24, 146, 0)
	fill.light_color = Color("#e5ecff")
	fill.light_energy = 0.48
	_view.add_child(fill)

	var palette: Array = WARDROBE.get(id, WARDROBE["student"])
	_build_clothes(id, Color(palette[0]), Color(palette[1]), Color(palette[3]), Color(palette[4]))
	_build_head(id, Color(palette[2]), Color(palette[3]))
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture = _view.get_texture()
	var pixel_scale := height * CAMERA_HEIGHT / (MODEL_HEIGHT * view_size.y)
	scale = Vector2.ONE * pixel_scale
	offset = Vector2(-view_size.x * 0.5, -view_size.y * FLOOR_Y)
	_blink_at = randf_range(1.5, 4.0)
	pose(0.0, 0.0, 0.0, 0.0)

func _part(parent: Node3D, p: Vector3, half_size: Vector3, color: Color,
		euler := Vector3.ZERO, mesh: Mesh = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh if mesh != null else _sphere
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.95
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_materials[color] = material
	part.material_override = _materials[color]
	parent.add_child(part)
	part.position = p
	part.scale = half_size
	part.rotation = euler
	return part

func _joint(parent: Node3D) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	return joint

func _build_clothes(id: String, coat: Color, pants: Color, trim: Color, shoe: Color) -> void:
	var hoodie := id == "student" or id == "freelancer"
	var sleeves := trim.darkened(0.08) if id == "intellectual" else coat
	_part(_body, Vector3(0, 0.91, 0), Vector3(0.231, 0.17, 0.14), pants)
	_part(_body, Vector3(0, 1.22, 0), Vector3(0.285, 0.349, 0.173), coat)
	_part(_body, Vector3(0, 0.99, 0), Vector3(0.246, 0.125, 0.16), coat.darkened(0.1))
	_part(_body, Vector3(0, 1.58, 0.009), Vector3(0.106, 0.15, 0.096), SKIN)
	if hoodie:
		_part(_body, Vector3(0, 1.48, -0.112), Vector3(0.221, 0.14, 0.142), coat.darkened(0.26))
		_part(_body, Vector3(0, 1.45, 0.132), Vector3(0.124, 0.063, 0.052), coat.darkened(0.18))
		_part(_body, Vector3(0, 1.12, 0.157), Vector3(0.146, 0.074, 0.036), coat.lightened(0.075))
	elif id == "intellectual" or id == "tourist":
		_part(_body, Vector3(0, 1.44, 0.124), Vector3(0.11, 0.119, 0.035), trim)
		_part(_body, Vector3(0, 1.38, 0.158), Vector3(0.027, 0.105, 0.014), coat.darkened(0.4))
	elif id == "barista":
		_part(_body, Vector3(0, 1.19, 0.124), Vector3(0.21, 0.32, 0.063), trim)
		_part(_body, Vector3(0, 1.06, 0.186), Vector3(0.102, 0.071, 0.018), trim.lightened(0.21))
		_part(_body, Vector3(0, 1.45, 0.18), Vector3(0.035, 0.023, 0.012), Color("#ead9b7"))
	if id == "student" or id == "tourist":
		var bag := Color("#453942")
		_part(_body, Vector3(0, 1.19, -0.167), Vector3(0.226, 0.304, 0.141), bag)
		_part(_body, Vector3(0, 1.09, -0.278), Vector3(0.166, 0.127, 0.047), bag.lightened(0.12))
	if id == "freelancer":
		# юбка-трапеция до середины бедра: верх уже, подол шире
		_part(_body, Vector3(0, 0.84, 0), Vector3(0.25, 0.19, 0.172), pants)
		_part(_body, Vector3(0, 0.72, 0), Vector3(0.29, 0.085, 0.2), pants.darkened(0.1))
	if id == "tourist":
		for j in 4:
			var y := 1.03 + j * 0.117
			var width := 0.267 - 0.025 * absf(j - 1.4)
			_part(_body, Vector3(0, y, 0.003), Vector3(width, 0.015, 0.169), coat.lightened(0.17))
		_part(_body, Vector3(0, 1.19, 0.163), Vector3(0.022, 0.231, 0.02), coat.darkened(0.3))
		for i in 3:
			_part(_body, Vector3(0, 1.08 + i * 0.117, 0.181), Vector3(0.014, 0.014, 0.009), trim)
	for i in [-1, 1]:
		var side := float(i)
		if hoodie or id == "barista" or id == "tourist":
			var strap := coat.lightened(0.36) if hoodie else trim
			if id == "tourist" or id == "student":
				strap = Color("#423741")
			_part(_body, Vector3(side * 0.116, 1.32, 0.151), Vector3(0.023, 0.154, 0.02),
				strap, Vector3(-0.21, 0, side * (0.13 if id != "freelancer" else -0.2)))

		var arm := _joint(_body)
		var forearm := _joint(_body)
		_arms.append(arm)
		_forearms.append(forearm)
		_part(arm, Vector3(0, -0.04, 0), Vector3(0.083, 0.68, 0.083), sleeves)
		_part(forearm, Vector3(0, 0.06, 0), Vector3(0.074, 0.66, 0.073), sleeves)
		_part(forearm, Vector3(0, -0.39, 0), Vector3(0.064, 0.18, 0.066), sleeves.darkened(0.10))
		var hand := _joint(_body)
		_hands.append(hand)
		_part(hand, Vector3.ZERO, Vector3(0.059, 0.075, 0.054), SKIN)
		_part(hand, Vector3(-side * 0.036, 0.015, 0.02), Vector3(0.026, 0.044, 0.03), SKIN)

		var leg := _joint(_rig)
		var shin := _joint(_rig)
		_legs.append(leg)
		_shins.append(shin)
		# у фрилансера под юбкой тёмные колготки — иначе юбка читается как шорты
		var leg_color := Color("#3a3441") if id == "freelancer" else pants
		_part(leg, Vector3(0, -0.07, 0), Vector3(0.098, 0.66, 0.098), leg_color)
		_part(shin, Vector3(0, 0.09, 0), Vector3(0.08, 0.68, 0.082), leg_color)
		var foot := _joint(_rig)
		_shoes.append(foot)
		_part(foot, Vector3(0, 0.036, 0.069), Vector3(0.106, 0.035, 0.173), shoe.darkened(0.42))
		_part(foot, Vector3(0, 0.075, 0.067), Vector3(0.101, 0.067, 0.164), shoe)
		_part(foot, Vector3(0, 0.064, 0.177), Vector3(0.092, 0.047, 0.065), shoe.lightened(0.23))
		_part(foot, Vector3(0, 0.124, 0.081), Vector3(0.046, 0.009, 0.011), trim)

func _build_head(id: String, hair: Color, trim: Color) -> void:
	_part(_head, Vector3(0, 0.044, -0.055), Vector3(0.269, 0.319, 0.241), hair)
	_part(_head, Vector3(0, -0.023, 0.037), Vector3(0.237, 0.267, 0.218), SKIN)
	_part(_head, Vector3(0, -0.068, 0.247), Vector3(0.039, 0.048, 0.052), SKIN.lightened(0.09))
	_mouth = _part(_head, Vector3(0, MOUTH_Y, 0.222), Vector3(0.046, 0.014, 0.013), Color("#753f37"))
	_mouth_cover = _part(_head, Vector3(0, MOUTH_Y, 0.229), Vector3(0.05, 0.014, 0.016), SKIN)
	_mouth_cover.visible = false
	for i in [-1, 1]:
		var side := float(i)
		_part(_head, Vector3(side * 0.232, -0.039, 0.011), Vector3(0.052, 0.074, 0.042), SKIN)
		_part(_head, Vector3(side * 0.254, -0.035, 0.035), Vector3(0.023, 0.037, 0.014), SKIN.darkened(0.19))
		_part(_head, Vector3(side * 0.148, -0.081, 0.206), Vector3(0.043, 0.022, 0.013), Color("#d88c75"), Vector3(0, side * 0.4, 0))
		var eye := _joint(_head)
		eye.position = Vector3(side * 0.093, 0.006, 0.237)
		eye.rotation.y = side * 0.25
		_eyes.append(eye)
		_part(eye, Vector3.ZERO, Vector3(0.054, 0.048, 0.015), INK)
		_part(eye, Vector3(0.0, -0.005, 0.010), Vector3(0.048, 0.039, 0.012), Color("#fff1d7"))
		_part(eye, Vector3(-side * 0.007, -0.002, 0.017), Vector3(0.030, 0.037, 0.013), hair.darkened(0.3))
		_part(eye, Vector3(-0.007, 0.011, 0.028), Vector3(0.011, 0.012, 0.004), Color("#ffffff"))
		_brows.append(_part(_head, Vector3(side * 0.096, BROW_Y, 0.237), Vector3(0.061, 0.015, 0.013), hair, Vector3(0, side * 0.25, 0)))
		if id == "freelancer":
			_part(_head, Vector3(side * 0.206, -0.193, -0.092), Vector3(0.106, 0.292, 0.154), hair,
				Vector3(0.12, 0, side * 0.16))
			_part(_head, Vector3(side * 0.263, -0.032, 0.017), Vector3(0.057, 0.105, 0.093), trim)
			_part(_head, Vector3(side * 0.306, -0.032, 0.015), Vector3(0.024, 0.069, 0.062), trim.darkened(0.22))
		if id == "intellectual":
			# Оправа без линз: лицо читается и в профиль.
			_part(_head, Vector3(side * 0.105, 0.0, 0.263), Vector3(0.085, 0.113, 0.074), INK,
				Vector3(PI * 0.5, side * 0.25, 0), _glasses_ring)
			_part(_head, Vector3(side * 0.203, 0.012, 0.169), Vector3(0.012, 0.011, 0.084), INK,
				Vector3(0, side * 0.32, 0))
	if id == "intellectual":
		_part(_head, Vector3(0, 0.015, 0.28), Vector3(0.035, 0.011, 0.011), INK)
	if id == "barista" or id == "tourist":
		_part(_head, Vector3(0, -0.188, 0.116), Vector3(0.213, 0.115, 0.127), hair)
		_part(_head, Vector3(0, -0.114, 0.23), Vector3(0.077, 0.024, 0.031), hair)
	if id == "tourist":
		_part(_head, Vector3(0, 0.201, -0.027), Vector3(0.283, 0.196, 0.253), trim)
		_part(_head, Vector3(0, 0.135, 0.173), Vector3(0.258, 0.034, 0.212), trim.darkened(0.44),
			Vector3(-0.1, 0, -0.07))
		_part(_head, Vector3(0, 0.239, 0.217), Vector3(0.052, 0.041, 0.013), trim.lightened(0.33))
	else:
		# Несколько прядей разной длины закрывают линию роста волос.
		var count := 5 if id == "freelancer" else 7
		for i in count:
			var x := lerpf(-0.198, 0.198, float(i) / (count - 1))
			var y := 0.185 + 0.028 * cos(i * 1.8)
			_part(_head, Vector3(x, y, 0.153 - absf(x) * 0.24),
				Vector3(0.088, 0.123, 0.094), hair.lightened(0.025 * (i % 3)),
				Vector3(0.22, 0, 0.36 - x * 2.4))
		if id == "freelancer":
			for i in range(12):
				var a := i * PI / 11.0
				_part(_head, Vector3(cos(a) * 0.267, 0.01 + sin(a) * 0.349, 0.004),
					Vector3(0.047, 0.036, 0.045), trim, Vector3(0, 0, a))

## Квадратный кадр «голова и плечи» (для лиц в окне заказа и портрета бариста).
## Используется инструментом tools/portraits/render_portraits.gd.
func frame_portrait(px: int) -> SubViewport:
	_view.size = Vector2i(px, px)
	_camera.size = PORTRAIT_SIZE
	_camera.v_offset = 0.0
	_camera.look_at_from_position(PORTRAIT_LOOK + Vector3(0, 0.12, 5), PORTRAIT_LOOK)
	return _view

## Где сейчас кисть руки (0 — левая, 1 — правая) в координатах родителя модели.
## z = 1, если рука за телом (повернулся боком) — предмет в ней надо рисовать позади.
func hand_point(i: int) -> Vector3:
	var hand := _hands[i].global_position
	var p := (_camera.unproject_position(hand) + offset) * scale + position
	var behind := hand.z < _body.global_position.z - 0.03
	return Vector3(p.x, p.y, 1.0 if behind else 0.0)

func aim(angle: float, delta: float) -> void:
	facing = rotate_toward(facing, angle, TURN_SPEED * delta)

## Фаза шага зависит от пройденного пути. В опорной фазе стопа движется
## назад равномерно, в фазе переноса поднимается и возвращается вперёд.
func pose(delta: float, distance: float, walking: float, mood: float,
		gesture := "", amount := 0.0) -> void:
	_time += delta
	_walk = move_toward(_walk, walking, 6.0 * delta)
	_phase = fposmod(_phase + distance / (STEP_LENGTH * 2.0), 1.0)
	_render_time += delta
	if delta > 0.0 and _render_time < RENDER_STEP - 0.0001:
		return
	_render_time = fmod(_render_time, RENDER_STEP)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_rig.rotation.y = facing
	var stride := STEP_LENGTH * STANCE
	var breath := sin(_time * 2.5) * 0.008 * (1.0 - _walk)
	var bob := (0.003 - 0.028 * cos(_phase * TAU * 2.0)) * _walk
	var sway := sin(_phase * TAU) * 0.038 * _walk
	_body.position = Vector3(sway, breath + bob, 0)
	_body.rotation = Vector3(0.09 * _walk - mood * 0.035, -sway * 2.1, -sway * 0.65)
	_head.rotation = Vector3(0.06 * mood, sway, sin(_time * 2.0) * 0.024 * (1.0 - _walk))
	if gesture == "think" or gesture == "sad" or gesture == "nod":
		_head.rotation.x += amount * (0.23 if gesture != "nod" else sin(_time * 15.0) * 0.24)
	var blink := 1.0
	if _time >= _blink_at:
		blink = 0.12 + 0.88 * absf(1.0 - clampf((_time - _blink_at) / 0.075, 0.0, 2.0))
		if _time > _blink_at + 0.15:
			_blink_at = _time + randf_range(2.0, 5.0)
	# Радость: широкий открытый рот, верхнюю половину закрывает кожа — получается улыбка «D».
	# Злость: рот чуть шире, закрыта нижняя половина — уголки вниз.
	# Грусть (sad): уголки рта вниз, как у злости, но брови «домиком», а не к переносице.
	var smile := maxf(mood, 0.0)
	var anger := maxf(-mood, 0.0)
	var frown := maxf(anger, sad * 0.7)
	var mouth_w := 0.042 + 0.042 * smile + 0.012 * frown
	var mouth_h := 0.012 + 0.036 * smile + 0.012 * frown
	_mouth.scale = Vector3(mouth_w, mouth_h, 0.019)
	_mouth_cover.visible = smile + frown > 0.05
	if _mouth_cover.visible:
		var up := 1.0 if smile >= frown else -1.0
		_mouth_cover.scale = Vector3(mouth_w * 1.25, mouth_h * 0.8, 0.016)
		_mouth_cover.position.y = MOUTH_Y + up * mouth_h * 0.62
	for i in 2:
		var side := float(i * 2 - 1)
		var phase := fposmod(_phase + i * 0.5, 1.0)
		var swing := clampf((phase - STANCE) / (1.0 - STANCE), 0.0, 1.0)
		var z := lerpf(stride, -stride, phase / STANCE) if phase < STANCE else lerpf(-stride, stride, smoothstep(0.0, 1.0, swing))
		var lift := sin(PI * swing) * FOOT_LIFT * _walk
		var foot := Vector3(side * 0.117, lift, z * _walk)
		_shoes[i].position = foot
		_shoes[i].rotation.y = side * 0.10
		var hip := Vector3(side * 0.124 + sway, 0.861 + bob, 0)
		var ankle := foot + Vector3(0, 0.102, 0)
		var knee := _knee(hip, ankle)
		_link(_legs[i], hip, knee)
		_link(_shins[i], knee, ankle)

		var shoulder := Vector3(side * 0.244, 1.412, 0)
		var elbow := Vector3(side * 0.306, 1.146, -z * _walk * 0.58)
		var hand := Vector3(side * 0.312, 0.902, -z * _walk * 1.01 + 0.045)
		if i == 1 and gesture in ["wave", "thumbs", "point", "think"]:
			var wave := sin(_time * 16.0) * 0.115 if gesture == "wave" else 0.0
			elbow = elbow.lerp(Vector3(0.40, 1.395, 0.106), amount)
			var gesture_hand := Vector3(0.42 + wave, 1.71, 0.13)
			if gesture == "point":
				gesture_hand = Vector3(0.54, 1.40, 0.32)
			elif gesture == "think":
				gesture_hand = Vector3(0.185, 1.66, 0.23)
			hand = hand.lerp(gesture_hand, amount)
		elif gesture == "carry" or (gesture == "carry1" and i == 1):
			# несёт покупку: локоть согнут, кисть перед грудью; в шаге чуть покачивается
			# ("carry" — обе руки: напиток и выпечка, "carry1" — только правая с напитком)
			var sway_y := 0.018 * sin(_phase * TAU * 2.0) * _walk
			elbow = elbow.lerp(Vector3(side * 0.31, 1.13, 0.05), amount)
			hand = hand.lerp(Vector3(side * CARRY_HAND.x, CARRY_HAND.y + sway_y, CARRY_HAND.z), amount)
		elif gesture in ["work", "busy", "serve", "cheer", "heart", "smell", "oops"]:
			var happy := gesture == "cheer" or gesture == "oops"
			var stir := 0.06 * sin(_time * 16.0 + i * PI)
			elbow = elbow.lerp(Vector3(side * 0.35, 1.21, 0.13), amount)
			hand = hand.lerp(Vector3(side * (0.41 if happy else 0.15), 1.55 if happy else 1.26 + stir, 0.32), amount)
		_link(_arms[i], shoulder, elbow)
		_link(_forearms[i], elbow, hand)
		_hands[i].position = hand
		_eyes[i].scale.y = blink * (1.0 - 0.42 * smile)
		# брови наклоняются только при злости; при радости просто приподняты
		# (раньше наклонялись в обратную сторону — «домиком», выходила тревога)
		_brows[i].rotation.z = side * (anger * 0.43 - sad * 0.38)
		_brows[i].position.y = BROW_Y + 0.022 * smile + 0.012 * sad

func _knee(hip: Vector3, ankle: Vector3) -> Vector3:
	var axis := ankle - hip
	var direction := axis.normalized()
	var bend := (Vector3.BACK - direction * direction.dot(Vector3.BACK)).normalized()
	var half := minf(axis.length() * 0.5, LEG_SEGMENT)
	return hip.lerp(ankle, 0.5) + bend * sqrt(maxf(0.0, LEG_SEGMENT * LEG_SEGMENT - half * half))

func _link(joint: Node3D, a: Vector3, b: Vector3) -> void:
	var axis := b - a
	joint.position = a.lerp(b, 0.5)
	# то же, что Basis.scaled_local (её нет в Godot 4.4): растяжение вдоль оси кости
	joint.basis = Basis(Quaternion(Vector3.UP, -axis.normalized())) * Basis.from_scale(Vector3(1, axis.length(), 1))
