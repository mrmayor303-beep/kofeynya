extends SceneTree
## Собирает игровые текстуры из вырезанных кадров (см. extract_frames.gd):
## увеличивает кадр до нужного роста (Ланцош + лёгкая резкость), ставит на холст
## ногами на общую линию, по центру, при необходимости отражает по горизонтали.
##
## Запуск: godot --headless --script compose_frames.gd -- <manifest.txt>
## Строка манифеста:
##   выход.png|кадр.png|рост_фигуры|ширина_холста|высота_холста|линия_ног|отразить(0/1)|резкость(0..1)
## Для иконок лиц:
##   выход.png|кадр.png|face|размер|доля_головы
##   (берётся верхняя часть кадра — голова — и вписывается в квадрат)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var f := FileAccess.open(args[0], FileAccess.READ)
	if f == null:
		printerr("no manifest")
		quit(1)
		return
	var n := 0
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var p := line.split("|")
		var src := Image.load_from_file(p[1])
		if src == null:
			printerr("cannot load ", p[1])
			continue
		src.convert(Image.FORMAT_RGBA8)
		var out: Image
		if p[2] == "face":
			out = _face(src, int(p[3]), float(p[4]))
		else:
			out = _figure(src, float(p[2]), int(p[3]), int(p[4]), float(p[5]), p[6] == "1", float(p[7]))
		DirAccess.make_dir_recursive_absolute(p[0].get_base_dir())
		out.save_png(p[0])
		n += 1
	print("composed: ", n)
	quit()

func _figure(src: Image, fig_h: float, cw: int, ch: int, feet: float, flip: bool, sharpen: float) -> Image:
	var k := fig_h / float(src.get_height())
	var nw := maxi(1, roundi(src.get_width() * k))
	var nh := maxi(1, roundi(src.get_height() * k))
	var img := _premultiplied_resize(src, nw, nh)
	if sharpen > 0.0:
		_unsharp(img, sharpen)
	if flip:
		img.flip_x()
	var canvas := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	# по центру холста — линия бёдер (середина силуэта на 50–70% высоты), а не рамка:
	# иначе при взмахе рукой или наклоне тело «съезжало» бы вбок
	var hx := _hips_center(img)
	var x := roundi(cw * 0.5 - hx)
	var y := roundi(feet - nh)
	canvas.blend_rect(img, Rect2i(0, 0, nw, nh), Vector2i(x, y))
	return canvas

func _hips_center(img: Image) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var sum := 0.0
	var n := 0.0
	for y in range(int(h * 0.5), int(h * 0.7)):
		for x in w:
			var a := img.get_pixel(x, y).a
			if a > 0.5:
				sum += x
				n += 1.0
	return sum / n if n > 0.0 else w * 0.5

## Иконка лица: верхняя часть кадра (голова), вписанная в квадрат.
func _face(src: Image, size: int, head_frac: float) -> Image:
	var hh := roundi(src.get_height() * head_frac)
	var used := src.get_region(Rect2i(0, 0, src.get_width(), hh)).get_used_rect()
	var side := maxi(used.size.x, used.size.y)
	var cx := used.position.x + used.size.x / 2
	var sq := Image.create(side, side, false, Image.FORMAT_RGBA8)
	sq.fill(Color(0, 0, 0, 0))
	var region := src.get_region(Rect2i(0, 0, src.get_width(), hh))
	sq.blend_rect(region, Rect2i(cx - side / 2, used.position.y, side, side), Vector2i(0, 0))
	return _premultiplied_resize(sq, size, size)

## Увеличение без тёмной/светлой каймы: масштабируем цвет, умноженный на прозрачность.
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

## Резкость (нерезкая маска): цвет += amount × (цвет − размытый цвет).
func _unsharp(img: Image, amount: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var blur := img.duplicate() as Image
	blur.resize(maxi(1, w / 2), maxi(1, h / 2), Image.INTERPOLATE_BILINEAR)
	blur.resize(w, h, Image.INTERPOLATE_BILINEAR)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var b := blur.get_pixel(x, y)
			img.set_pixel(x, y, Color(
				clampf(c.r + amount * (c.r - b.r), 0.0, 1.0),
				clampf(c.g + amount * (c.g - b.g), 0.0, 1.0),
				clampf(c.b + amount * (c.b - b.b), 0.0, 1.0), c.a))
