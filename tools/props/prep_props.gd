extends SceneTree
## Вырезает предметы с белого фона и кладёт в игру.
## Исходники — docs/art_source/props/*.webp. Белый фон убирается заливкой от краёв
## (внутренние светлые места предмета не трогаются), край сглаживается, картинка
## обрезается по предмету и уменьшается (Ланцош с учётом прозрачности).
## Запуск: godot --headless --path <проект> --script tools/props/prep_props.gd

const SRC := "res://docs/art_source/props/"
## исходник -> [куда, наибольшая сторона в пикселях]
const JOBS := {
	"donut.webp": ["res://assets/art/pastry/donut/donut_icon.png", 256],
	"muffin.webp": ["res://assets/art/pastry/muffin/muffin_icon.png", 256],
	"croissant.webp": ["res://assets/art/pastry/croissant/croissant_icon.png", 256],
	"cinnamon_roll.webp": ["res://assets/art/pastry/cinnamon/cinnamon_icon.png", 256],
	"latte_mug.webp": ["res://assets/art/drinks/latte/latte_icon.png", 256],
	"empty_cup.webp": ["res://assets/art/props/empty_cup.png", 256],
	"espresso_machine.webp": ["res://assets/art/props/espresso_machine.png", 400],
	"grinder.webp": ["res://assets/art/props/grinder.png", 260],
	"milk_pitcher.webp": ["res://assets/art/props/milk_pitcher.png", 120],
	"kettle.webp": ["res://assets/art/props/kettle.png", 170],
}
## Фон: почти белый и почти серый (без цвета)
const BG_MIN := 0.9
const BG_SAT := 0.07

func _initialize() -> void:
	for f in JOBS:
		var job: Array = JOBS[f]
		var img := Image.load_from_file(ProjectSettings.globalize_path(SRC + f))
		img.convert(Image.FORMAT_RGBA8)
		_cut_background(img)
		var r := _alpha_rect(img, 0.15)  # по заметной непрозрачности: без полей из еле видных точек
		img = img.get_region(r)
		var k := float(job[1]) / maxf(r.size.x, r.size.y)
		var out := _premultiplied_resize(img, maxi(1, roundi(r.size.x * k)), maxi(1, roundi(r.size.y * k)))
		var path := ProjectSettings.globalize_path(job[0])
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		out.save_png(path)
		print("%s -> %s %dx%d" % [f, job[0], out.get_width(), out.get_height()])
	quit()

## Рамка предмета: строки и столбцы, где хотя бы 3 пикселя заметно непрозрачны.
func _alpha_rect(img: Image, min_a: float) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := w
	var y0 := h
	var x1 := -1
	var y1 := -1
	for y in h:
		var n := 0
		for x in w:
			if img.get_pixel(x, y).a >= min_a:
				n += 1
				if n >= 3:
					break
		if n >= 3:
			y0 = mini(y0, y)
			y1 = y
	for x in w:
		var n := 0
		for y in range(y0, y1 + 1):
			if img.get_pixel(x, y).a >= min_a:
				n += 1
				if n >= 3:
					break
		if n >= 3:
			x0 = mini(x0, x)
			x1 = x
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)

func _is_bg(c: Color) -> bool:
	return minf(c.r, minf(c.g, c.b)) >= BG_MIN and maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b)) <= BG_SAT

## Заливка фона от краёв картинки, затем мягкий край: пиксели у границы фона
## полупрозрачны по тому, насколько они светлые.
func _cut_background(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var bg := PackedByteArray()
	bg.resize(w * h)
	var stack: Array[int] = []
	for x in w:
		stack.append(x)
		stack.append((h - 1) * w + x)
	for y in h:
		stack.append(y * w)
		stack.append(y * w + w - 1)
	while not stack.is_empty():
		var i: int = stack.pop_back()
		if bg[i] == 1:
			continue
		var x := i % w
		var y := i / w
		if not _is_bg(img.get_pixel(x, y)):
			continue
		bg[i] = 1
		if x > 0: stack.append(i - 1)
		if x < w - 1: stack.append(i + 1)
		if y > 0: stack.append(i - w)
		if y < h - 1: stack.append(i + w)
	for y in h:
		for x in w:
			var i := y * w + x
			if bg[i] == 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			# край предмета: рядом фон — прозрачность по «белизне»
			var near := false
			for d in [-1, 1, -w, w]:
				var j: int = i + d
				if j >= 0 and j < w * h and bg[j] == 1:
					near = true
					break
			if near:
				var c := img.get_pixel(x, y)
				var white := minf(c.r, minf(c.g, c.b))
				c.a = clampf((1.0 - white) / 0.22, 0.25, 1.0)
				img.set_pixel(x, y, c)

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
