extends SceneTree
## Готовит картинки меню из макетов в docs/art_source/ → assets/art/ui/menu/:
##   cafe_bg.jpg       — зал кофейни (docs/art_source/cafe_hall.webp) для главного меню (720×1280)
##   cafe_bg_blur.jpg  — она же размытая и затемнённая — фон настроек
##   header.png        — вывеска «Настройки» с полками и лампой, низ растворяется
##   footer.png        — столик с латте и тортом, края растворяются
##   icon_*.png        — иконки вкладок с прозрачным фоном
## Запуск из папки проекта: godot --headless --script tools/sprites/prep_menu.gd -- <папка проекта>

var src := ""
var dst := ""

func _init() -> void:
	var proj := OS.get_cmdline_user_args()[0]
	src = proj + "/docs/art_source/"
	dst = proj + "/assets/art/ui/menu/"
	DirAccess.make_dir_recursive_absolute(dst)
	# зал кофейни (тот же, что в игре) — целиком, без сдвига
	var cafe := _load("cafe_hall.webp")
	var bg := cafe.duplicate() as Image
	bg.resize(720, 1280, Image.INTERPOLATE_LANCZOS)
	bg.save_jpg(dst + "cafe_bg.jpg", 0.9)
	var blur := cafe.duplicate() as Image
	blur.resize(90, 160, Image.INTERPOLATE_BILINEAR)
	blur.resize(720, 1280, Image.INTERPOLATE_CUBIC)
	_darken(blur, 0.55)
	blur.save_jpg(dst + "cafe_bg_blur.jpg", 0.9)

	var general := _load("menu_general.jpg")
	var header := general.get_region(Rect2i(0, 0, 941, 248))
	header.resize(720, 190, Image.INTERPOLATE_LANCZOS)
	_fade(header, 0, 0, 0, 44)
	header.save_png(dst + "header.png")
	var footer := general.get_region(Rect2i(380, 1360, 561, 312))
	footer.resize(400, 222, Image.INTERPOLATE_LANCZOS)
	_fade(footer, 70, 0, 50, 0)
	footer.save_png(dst + "footer.png")

	# иконки вкладок: кремовый рисунок на тёмном — прозрачность по яркости
	var lang := _load("menu_language.jpg")
	_icon(lang, Rect2i(92, 258, 56, 58), "icon_general.png")
	_icon(lang, Rect2i(440, 258, 58, 58), "icon_graphics.png")
	_icon(lang, Rect2i(794, 266, 56, 40), "icon_other.png")
	_icon(general, Rect2i(618, 258, 60, 58), "icon_sound.png")
	print("menu assets ready: ", dst)
	quit()

func _load(name: String) -> Image:
	var img := Image.load_from_file(src + name)
	img.convert(Image.FORMAT_RGBA8)
	return img

func _darken(img: Image, k: float) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k, 1.0))

## Края растворяются в прозрачность: ширина полосы слева, сверху, справа, снизу.
func _fade(img: Image, left: int, top: int, right: int, bottom: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var a := 1.0
			if left > 0:
				a = minf(a, float(x) / left)
			if top > 0:
				a = minf(a, float(y) / top)
			if right > 0:
				a = minf(a, float(w - 1 - x) / right)
			if bottom > 0:
				a = minf(a, float(h - 1 - y) / bottom)
			a = smoothstep(0.0, 1.0, clampf(a, 0.0, 1.0))
			var c := img.get_pixel(x, y)
			c.a = a
			img.set_pixel(x, y, c)

func _icon(sheet: Image, r: Rect2i, name: String) -> void:
	var img := sheet.get_region(r)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var l := (c.r + c.g + c.b) / 3.0
			var a := smoothstep(0.30, 0.68, l)
			img.set_pixel(x, y, Color(0.98, 0.9, 0.76, a))
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_LANCZOS)
	img.save_png(dst + name)
