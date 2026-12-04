extends SceneTree
## Иконка игры из картинки docs/art_source/icon.webp:
##   res://icon.png                     — иконка проекта (512×512), её берёт Godot и экспорт;
##   assets/icons/aurora/<N>x<N>.png    — размеры для ОС «Аврора» (86, 108, 128, 172) и 256;
##   assets/icons/android/*.png         — для Android: 192×192 и адаптивная 432×432 (фон + кружка).
## Углы скругляются (сглаженно), картинка уменьшается Ланцошем.
## Запуск: godot --headless --path <проект> --script tools/icon/make_icons.gd

const SRC := "res://docs/art_source/icon.webp"
const SIZES := [86, 108, 128, 172, 256]
const CORNER := 0.2   # радиус скругления — доля стороны

func _initialize() -> void:
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	src.convert(Image.FORMAT_RGBA8)
	# квадрат по центру (на случай не квадратной картинки)
	var side := mini(src.get_width(), src.get_height())
	src = src.get_region(Rect2i((src.get_width() - side) / 2, (src.get_height() - side) / 2, side, side))
	_save(src, 512, "res://icon.png")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/icons/aurora"))
	for s in SIZES:
		_save(src, s, "res://assets/icons/aurora/%dx%d.png" % [s, s])
	_android(src)
	quit()

## Android: обычная иконка 192×192 и адаптивная (фон + передний план 432×432).
## Лаунчер обрезает адаптивную иконку кругом/«капсулой» по центральным 2/3, поэтому кружка
## уменьшена до ADAPTIVE_ART и края картинки плавно уходят в однотонный оранжевый фон.
const ADAPTIVE := 432
const ADAPTIVE_ART := 250
const FADE := 0.14   # доля стороны, на которой края картинки растворяются в фоне

func _android(src: Image) -> void:
	var dir := "res://assets/icons/android"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_save(src, 192, dir + "/icon_192.png")
	# фон — средний цвет рамки картинки
	var sum := Color(0, 0, 0, 0)
	var n := 0
	var w := src.get_width()
	for i in range(0, w, 4):
		for p in [Vector2i(i, 0), Vector2i(i, w - 1), Vector2i(0, i), Vector2i(w - 1, i)]:
			sum += src.get_pixelv(p)
			n += 1
	var bg_color := Color(sum.r / n, sum.g / n, sum.b / n, 1.0)
	var bg := Image.create(ADAPTIVE, ADAPTIVE, false, Image.FORMAT_RGBA8)
	bg.fill(bg_color)
	bg.save_png(ProjectSettings.globalize_path(dir + "/adaptive_background_432.png"))
	# передний план — кружка по центру, края растворяются
	var art := src.duplicate() as Image
	art.resize(ADAPTIVE_ART, ADAPTIVE_ART, Image.INTERPOLATE_LANCZOS)
	var fade_px := ADAPTIVE_ART * FADE
	for y in ADAPTIVE_ART:
		for x in ADAPTIVE_ART:
			var edge := minf(minf(x + 0.5, ADAPTIVE_ART - x - 0.5), minf(y + 0.5, ADAPTIVE_ART - y - 0.5))
			var a := smoothstep(0.0, fade_px, edge)
			if a < 1.0:
				var c := art.get_pixel(x, y)
				c.a *= a
				art.set_pixel(x, y, c)
	var fg := Image.create(ADAPTIVE, ADAPTIVE, false, Image.FORMAT_RGBA8)
	fg.fill(Color(0, 0, 0, 0))
	var off := (ADAPTIVE - ADAPTIVE_ART) / 2
	fg.blend_rect(art, Rect2i(0, 0, ADAPTIVE_ART, ADAPTIVE_ART), Vector2i(off, off))
	fg.save_png(ProjectSettings.globalize_path(dir + "/adaptive_foreground_432.png"))
	print("android icons -> ", dir)

func _save(src: Image, size: int, path: String) -> void:
	var img := src.duplicate() as Image
	img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	var r := size * CORNER
	for y in size:
		for x in size:
			# расстояние до скруглённого квадрата: снаружи угла — прозрачно, по краю — сглажено
			var px := x + 0.5
			var py := y + 0.5
			var cx := clampf(px, r, size - r)
			var cy := clampf(py, r, size - r)
			var d := Vector2(px - cx, py - cy).length() - r
			var a := clampf(0.5 - d, 0.0, 1.0)
			if a < 1.0:
				var c := img.get_pixel(x, y)
				c.a *= a
				img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path(path))
	print("icon %d -> %s" % [size, path])
