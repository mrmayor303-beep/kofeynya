extends SceneTree
## Готовит зал кофейни из исходной картинки (docs/art_source/cafe_hall.webp):
##   assets/art/backgrounds/cafe_main.png — фон 720×1280 целиком;
##   assets/art/backgrounds/counter.png   — нижняя часть того же фона от задней кромки стойки:
##     рисуется поверх бариста (закрывает его ниже пояса), но под гостями.
## Запуск: godot --headless --path <проект> --script tools/backgrounds/prep_hall.gd

const SRC := "res://docs/art_source/cafe_hall.webp"
const OUT_BG := "res://assets/art/backgrounds/cafe_main.png"
const OUT_COUNTER := "res://assets/art/backgrounds/counter.png"
const W := 720
const H := 1280
## Задняя кромка столешницы на исходной картинке (по ней стойка «режет» бариста)
const COUNTER_SRC_Y := 853.0
## Где кромка должна оказаться в игре (пояс бариста — Barista.WAIST_Y = 566)
const COUNTER_Y := 558
## Стойка начинается чуть выше кромки — запас на сглаживание края
const COUNTER_PAD := 2

func _initialize() -> void:
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	src.convert(Image.FORMAT_RGBA8)
	var k := float(W) / src.get_width()
	var sh := roundi(src.get_height() * k)
	src.resize(W, sh, Image.INTERPOLATE_LANCZOS)
	var off := roundi(COUNTER_SRC_Y * k) - COUNTER_Y
	var bg := Image.create(W, H, false, Image.FORMAT_RGBA8)
	bg.blit_rect(src, Rect2i(0, off, W, mini(sh - off, H)), Vector2i.ZERO)
	# снизу не хватает пары сотен пикселей (там пол под панелью интерфейса):
	# продолжаем пол зеркальным отражением последних строк
	var filled := sh - off
	for y in range(filled, H):
		var from := clampi(2 * filled - y - 1, 0, filled - 1)
		for x in W:
			bg.set_pixel(x, y, bg.get_pixel(x, from))
	bg.convert(Image.FORMAT_RGB8)
	bg.save_png(ProjectSettings.globalize_path(OUT_BG))
	var top := COUNTER_Y - COUNTER_PAD
	var counter := bg.get_region(Rect2i(0, top, W, H - top))
	counter.save_png(ProjectSettings.globalize_path(OUT_COUNTER))
	print("scale=%.4f offset=%d counter_top=%d counter_h=%d" % [k, off, top, H - top])
	quit()
