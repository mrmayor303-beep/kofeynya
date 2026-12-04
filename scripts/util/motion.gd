class_name Motion
extends RefCounted
## Плавные переходы, не зависящие от частоты кадров (на слабых устройствах
## «Авроры» FPS может проседать — движение от этого не дёргается и не ускоряется).

## Критически задемпфированная «пружина» (аналог SmoothDamp): плавный разгон
## и торможение без перелёта. Возвращает Vector2(новая позиция, новая скорость).
static func smooth_damp(current: float, target: float, velocity: float, smooth_time: float, delta: float) -> Vector2:
	var omega := 2.0 / maxf(0.0001, smooth_time)
	var x := omega * delta
	var k := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := current - target
	var temp := (velocity + omega * change) * delta
	var new_vel := (velocity - omega * temp) * k
	var out := target + (change + temp) * k
	# не перелетаем цель
	if (target - current > 0.0) == (out > target):
		out = target
		new_vel = 0.0
	return Vector2(out, new_vel)

## Экспоненциальное сглаживание: доля пути, которую нужно пройти за кадр.
## lerp(a, b, Motion.follow(10.0, delta)) — одинаково при 30 и 60 FPS.
static func follow(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)

## Ease-out с лёгким перелётом («пружинка»), x в диапазоне 0..1.
static func back_out(x: float, overshoot: float = 1.70158) -> float:
	var t := clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + (overshoot + 1.0) * t * t * t + overshoot * t * t

## Точка на квадратичной кривой Безье — для полёта предметов по дуге.
static func arc(from: Vector2, to: Vector2, peak_y: float, k: float) -> Vector2:
	var ctrl := Vector2((from.x + to.x) * 0.5, peak_y)
	return from.lerp(ctrl, k).lerp(ctrl.lerp(to, k), k)
