class_name LockIcon
extends RefCounted
## Значок замка для недоступного: рисуется в коде (сглаженный), кэшируется по размеру.
## Кремовый замок с тёмной обводкой — читается и на тёмных кнопках, и на светлом полу.

const FILL := Color("#f4e3c0")
const SHADE := Color("#c9a978")
const OUTLINE := Color("#2a1a0f")

static var _cache := {}

static func texture(size: int = 32) -> Texture2D:
	if _cache.has(size):
		return _cache[size]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var px := 1.0 / size
	for y in size:
		for x in size:
			img.set_pixelv(Vector2i(x, y), _shade((x + 0.5) * px, (y + 0.5) * px, px))
	var tex := ImageTexture.create_from_image(img)
	_cache[size] = tex
	return tex

## Расстояния до фигур в долях размера: отрицательное — внутри.
static func _shade(u: float, v: float, px: float) -> Color:
	var body := _round_rect(u, v, Vector2(0.5, 0.7), Vector2(0.33, 0.25), 0.09)
	var ring := absf(Vector2(u - 0.5, v - 0.43).length() - 0.2) - 0.065
	if v > 0.5:
		ring = maxf(ring, v - 0.5)  # дужка — только над корпусом
	var shape := minf(body, ring)
	var hole := minf(Vector2(u - 0.5, v - 0.66).length() - 0.065,
		_round_rect(u, v, Vector2(0.5, 0.75), Vector2(0.03, 0.08), 0.0))
	var edge := 1.6 * px  # толщина обводки
	var a := clampf(0.5 - (shape - edge) / px, 0.0, 1.0)
	if a <= 0.0:
		return Color(0, 0, 0, 0)
	var inner := clampf(0.5 - shape / px, 0.0, 1.0)
	var fill := FILL if body > ring else FILL.lerp(SHADE, clampf((v - 0.5) * 2.0, 0.0, 1.0))
	var c := OUTLINE.lerp(fill, inner)
	# замочная скважина
	c = c.lerp(OUTLINE, clampf(0.5 - hole / px, 0.0, 1.0) * inner)
	c.a = a
	return c

static func _round_rect(u: float, v: float, center: Vector2, half: Vector2, r: float) -> float:
	var q := Vector2(absf(u - center.x), absf(v - center.y)) - half + Vector2(r, r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r
