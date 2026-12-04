extends SceneTree
## Вырезает кадры персонажей из листа спрайтов, нарисованного на фоне-«шахматке»
## (нарисованная имитация прозрачности) или на сплошном фоне.
##
## Запуск:
##   godot --headless --script extract_frames.gd -- <лист.jpg> <папка> <префикс> <x> <y> <w> <h>
## Берёт прямоугольник листа (одна строка кадров), убирает фон и сохраняет каждый
## кадр отдельным PNG с прозрачностью: <префикс>_00.png, _01.png … слева направо.
## Мелкие значки (злость, сердечко, «…») отбрасываются — их рисует сама игра.
##
## Как убирается фон: заливка от краёв по светлым серым пикселям без цвета;
## тёмный контур персонажа её останавливает, поэтому белые и серые детали внутри
## (кроссовки, седые волосы) не страдают. Просветы между ногами и руками («дырки»
## в фоне внутри силуэта) убираются отдельно, если похожи на шахматку.

const BG_SAT := 16          # «без цвета»: разница каналов не больше
const BG_LUM := 150         # «светлый»
const MIN_HEIGHT := 50      # ниже — это значок, а не персонаж
const MIN_AREA := 600

var w := 0
var h := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 7:
		printerr("args: sheet out_dir prefix x y w h")
		quit(1)
		return
	var sheet := Image.load_from_file(a[0])
	if sheet == null:
		printerr("cannot load ", a[0])
		quit(1)
		return
	sheet.convert(Image.FORMAT_RGBA8)
	var rect := Rect2i(int(a[3]), int(a[4]), int(a[5]), int(a[6]))
	var img := sheet.get_region(rect)
	w = img.get_width()
	h = img.get_height()
	var bg := _background_mask(img)
	var frames := _components(bg)
	DirAccess.make_dir_recursive_absolute(a[1])
	var n := 0
	var info := PackedStringArray()
	for f in frames:
		var r: Rect2i = f["rect"]
		var out := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
		var px: PackedInt32Array = f["pixels"]
		var own := {}
		for p in px:
			own[p] = true
		for p in px:
			var x := p % w
			var y := p / w
			var c := img.get_pixel(x, y)
			# край силуэта чуть прозрачнее — мягкий контур после увеличения
			var edge := false
			for d in [-1, 1, -w, w]:
				if not own.has(p + d):
					edge = true
					break
			c.a = 0.8 if edge else 1.0
			out.set_pixel(x - r.position.x, y - r.position.y, c)
		_clean_frame(out)
		var path := "%s/%s_%02d.png" % [a[1], a[2], n]
		out.save_png(path)
		info.append("%02d x=%d y=%d w=%d h=%d" % [n, r.position.x, r.position.y, r.size.x, r.size.y])
		n += 1
	print("frames: ", n)
	for line in info:
		print("  ", line)
	quit()

## Вторая чистка уже внутри кадра: после разрезания склеенных кадров по краям
## остаются клочки шахматки. Заливаем от краёв кадра по прозрачным и «фоновым»
## пикселям, фоновые стираем.
func _clean_frame(img: Image) -> void:
	var fw := img.get_width()
	var fh := img.get_height()
	var done := PackedByteArray()
	done.resize(fw * fh)
	var q := PackedInt32Array()
	for x in fw:
		q.append(x)
		q.append((fh - 1) * fw + x)
	for y in fh:
		q.append(y * fw)
		q.append(y * fw + fw - 1)
	var i := 0
	while i < q.size():
		var p := q[i]
		i += 1
		if done[p] == 1:
			continue
		var x := p % fw
		var y := p / fw
		var c := img.get_pixel(x, y)
		# здесь порог мягче: у края кадра JPEG подмешивает к фону цвет волос
		if c.a > 0.01 and not _is_bg_loose(c):
			continue
		done[p] = 1
		if c.a > 0.01:
			img.set_pixel(x, y, Color(0, 0, 0, 0))
		if x > 0: q.append(p - 1)
		if x < fw - 1: q.append(p + 1)
		if y > 0: q.append(p - fw)
		if y < fh - 1: q.append(p + fw)

func _is_bg_loose(c: Color) -> bool:
	var mx := maxi(c.r8, maxi(c.g8, c.b8))
	var mn := mini(c.r8, mini(c.g8, c.b8))
	return mx - mn <= 32 and (c.r8 + c.g8 + c.b8) / 3 >= 140

func _is_bg(c: Color) -> bool:
	var r := int(c.r8)
	var g := int(c.g8)
	var b := int(c.b8)
	var mx := maxi(r, maxi(g, b))
	var mn := mini(r, mini(g, b))
	return mx - mn <= BG_SAT and (r + g + b) / 3 >= BG_LUM

## 1 — фон, 0 — персонаж.
func _background_mask(img: Image) -> PackedByteArray:
	var like := PackedByteArray()
	like.resize(w * h)
	for y in h:
		for x in w:
			like[y * w + x] = 1 if _is_bg(img.get_pixel(x, y)) else 0
	var bg := PackedByteArray()
	bg.resize(w * h)
	# 1) заливка от краёв
	var queue := PackedInt32Array()
	for x in w:
		queue.append(x)
		queue.append((h - 1) * w + x)
	for y in h:
		queue.append(y * w)
		queue.append(y * w + w - 1)
	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		if bg[p] == 1 or like[p] == 0:
			continue
		bg[p] = 1
		var x := p % w
		var y := p / w
		if x > 0: queue.append(p - 1)
		if x < w - 1: queue.append(p + 1)
		if y > 0: queue.append(p - w)
		if y < h - 1: queue.append(p + w)
	# 2) замкнутые просветы, похожие на шахматку: светло-серые с «рябью» яркости,
	#    не в верхней трети кадра (там волосы — их не трогаем)
	var seen := PackedByteArray()
	seen.resize(w * h)
	for start in w * h:
		if like[start] == 0 or bg[start] == 1 or seen[start] == 1:
			continue
		var comp := PackedInt32Array()
		var q := PackedInt32Array([start])
		seen[start] = 1
		var i := 0
		var sum := 0.0
		var sum2 := 0.0
		var min_y := h
		while i < q.size():
			var p := q[i]
			i += 1
			comp.append(p)
			var c := img.get_pixel(p % w, p / w)
			var l := (c.r8 + c.g8 + c.b8) / 3.0
			sum += l
			sum2 += l * l
			min_y = mini(min_y, p / w)
			for d in [-1, 1, -w, w]:
				var nb: int = p + d
				if nb < 0 or nb >= w * h:
					continue
				if absi(nb % w - p % w) > 1:
					continue
				if like[nb] == 1 and bg[nb] == 0 and seen[nb] == 0:
					seen[nb] = 1
					q.append(nb)
		var n := comp.size()
		if n < 20:
			continue
		var mean := sum / n
		var sd := sqrt(maxf(0.0, sum2 / n - mean * mean))
		# большой участок фона, отрезанный рамкой ряда, — точно фон;
		# мелкие просветы — если похожи на шахматку и не в верхней трети (там волосы)
		var big := n > w * h * 0.02
		var checker := sd >= 4.0 and mean >= 160.0 and mean <= 240.0 and min_y > h * 0.33
		if big or checker:
			for p in comp:
				bg[p] = 1
	# 3) светлый ореол JPEG по краю силуэта — снимаем в два прохода
	for _pass in 2:
		var halo := PackedInt32Array()
		for p in w * h:
			if bg[p] == 1:
				continue
			var c := img.get_pixel(p % w, p / w)
			var l := (c.r8 + c.g8 + c.b8) / 3
			var sat := maxi(c.r8, maxi(c.g8, c.b8)) - mini(c.r8, mini(c.g8, c.b8))
			if l < 140 or sat > 28:
				continue
			for d in [-1, 1, -w, w]:
				var nb: int = p + d
				if nb >= 0 and nb < w * h and bg[nb] == 1:
					halo.append(p)
					break
		for p in halo:
			bg[p] = 1
	return bg

## Связные области «не фона» (8 соседей); крупные — кадры персонажей.
func _components(bg: PackedByteArray) -> Array:
	var seen := PackedByteArray()
	seen.resize(w * h)
	var out := []
	for x in w:
		for y in h:
			var start := y * w + x
			if bg[start] == 1 or seen[start] == 1:
				continue
			var q := PackedInt32Array([start])
			seen[start] = 1
			var i := 0
			var x0 := x
			var x1 := x
			var y0 := y
			var y1 := y
			while i < q.size():
				var p := q[i]
				i += 1
				var px := p % w
				var py := p / w
				x0 = mini(x0, px)
				x1 = maxi(x1, px)
				y0 = mini(y0, py)
				y1 = maxi(y1, py)
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var nx: int = px + dx
						var ny: int = py + dy
						if nx < 0 or ny < 0 or nx >= w or ny >= h:
							continue
						var nb := ny * w + nx
						if bg[nb] == 0 and seen[nb] == 0:
							seen[nb] = 1
							q.append(nb)
			# тонкая рамка ряда занимает малую долю своего прямоугольника — пропускаем
			var fill := float(q.size()) / float((x1 - x0 + 1) * (y1 - y0 + 1))
			if y1 - y0 + 1 >= MIN_HEIGHT and q.size() >= MIN_AREA and fill >= 0.12:
				out.append({"rect": Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1), "pixels": q})
	out = _split_merged(out)
	out.sort_custom(func(a, b): return a["rect"].position.x < b["rect"].position.x)
	return out

## Соседние кадры иногда касаются (пышные волосы) и сливаются в один кусок.
## Режем такие куски по самым «тонким» столбцам с шагом примерно в ширину кадра.
func _split_merged(comps: Array) -> Array:
	if comps.size() < 3:
		return comps
	var widths := []
	for c in comps:
		widths.append(c["rect"].size.x)
	widths.sort()
	var med: float = widths[widths.size() / 2]
	var out := []
	for c in comps:
		var r: Rect2i = c["rect"]
		if r.size.x < med * 1.6:
			out.append(c)
			continue
		var px: PackedInt32Array = c["pixels"]
		var cols := PackedInt32Array()
		cols.resize(r.size.x)
		for p in px:
			cols[p % w - r.position.x] += 1
		var cuts := [0]
		var start := 0
		while r.size.x - start > med * 1.4:
			var lo := start + int(med * 0.7)
			var hi := mini(r.size.x - 1, start + int(med * 1.3))
			var best := lo
			for x in range(lo, hi + 1):
				if cols[x] < cols[best]:
					best = x
			cuts.append(best)
			start = best
		cuts.append(r.size.x)
		for i in cuts.size() - 1:
			var a: int = cuts[i] + r.position.x
			var b: int = cuts[i + 1] + r.position.x
			var part := PackedInt32Array()
			var y0 := h
			var y1 := 0
			var x0 := w
			var x1 := 0
			for p in px:
				var x := p % w
				if x >= a and x < b:
					part.append(p)
					x0 = mini(x0, x)
					x1 = maxi(x1, x)
					y0 = mini(y0, p / w)
					y1 = maxi(y1, p / w)
			if part.size() >= MIN_AREA and y1 - y0 + 1 >= MIN_HEIGHT:
				out.append({"rect": Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1), "pixels": part})
	return out
