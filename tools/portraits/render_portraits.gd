extends SceneTree
## Снимает портреты гостей и бариста с 3D-модели (scripts/gameplay/character_model.gd).
## Запуск (с окном — нужна отрисовка, без --headless):
##   godot --path <проект> --script res://tools/portraits/render_portraits.gd
## Пишет PNG в assets/art/characters/portraits/.
## Кадр рисуется в 4 раза крупнее и уменьшается (Ланцош, с учётом прозрачности) — края мягкие.

const MODEL := preload("res://scripts/gameplay/character_model.gd")
const SUPERSAMPLE := 4
## Поворот головы к зрителю (чуть в три четверти, как гости у стойки)
const FACING := 0.18
const MOODS := {"neutral": 0.0, "happy": 1.0, "angry": -1.0, "friendly": 0.35, "sad": 0.0}
## id, путь (с %s для настроения или без), размер, настроения
const JOBS := [
	["student", "res://assets/art/characters/portraits/student_%s.png", 96, ["neutral", "happy", "angry"]],
	["freelancer", "res://assets/art/characters/portraits/freelancer_%s.png", 96, ["neutral", "happy", "angry"]],
	["tourist", "res://assets/art/characters/portraits/tourist_%s.png", 96, ["neutral", "happy", "angry"]],
	["intellectual", "res://assets/art/characters/portraits/intellectual_%s.png", 96, ["neutral", "happy", "angry"]],
	# бариста на панели: обычно с лёгкой улыбкой, радостный, грустный (и на экране конца игры)
	["barista", "res://assets/art/characters/portraits/barista_face.png", 128, ["friendly"]],
	["barista", "res://assets/art/characters/portraits/barista_%s.png", 128, ["happy", "sad"]],
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for job in JOBS:
		for mood_name in job[3]:
			var mood: float = MOODS.get(mood_name, 0.35)
			var model: Sprite2D = MODEL.new()
			root.add_child(model)
			model.build(job[0], 400.0)
			var view: SubViewport = model.frame_portrait(int(job[2]) * SUPERSAMPLE)
			model.facing = FACING
			model.sad = 1.0 if mood_name == "sad" else 0.0
			model.pose(0.0, 0.0, 0.0, mood)
			for i in 4:
				await process_frame
			var img := view.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var out := _premultiplied_resize(img, int(job[2]), int(job[2]))
			var path: String = job[1] % mood_name if String(job[1]).contains("%s") else job[1]
			var err := out.save_png(ProjectSettings.globalize_path(path))
			print("%s %s -> %s (%s)" % [job[0], mood_name, path, error_string(err)])
			model.queue_free()
			await process_frame
	quit()

## Уменьшение с премультипликацией: без тёмной каймы по краям прозрачности.
func _premultiplied_resize(src: Image, nw: int, nh: int) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var pm := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			pm.set_pixel(x, y, Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a))
	pm.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
	for y in nh:
		for x in nw:
			var c := pm.get_pixel(x, y)
			if c.a > 0.004:
				pm.set_pixel(x, y, Color(minf(1.0, c.r / c.a), minf(1.0, c.g / c.a), minf(1.0, c.b / c.a), c.a))
			else:
				pm.set_pixel(x, y, Color(0, 0, 0, 0))
	return pm
