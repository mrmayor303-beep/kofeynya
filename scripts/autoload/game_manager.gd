extends Node

const INGREDIENT_NAMES := {"c": "Кофе", "m": "Молоко", "s": "Сироп", "p": "Выпечка"}
const ACHIEVEMENTS := [
	{"name": "Первый клиент", "desc": "Обслужите 1 клиента", "key": "served", "val": 1},
	{"name": "Десяточка", "desc": "Обслужите 10 клиентов", "key": "served", "val": 10},
	{"name": "Постоянный поток", "desc": "Обслужите 50 клиентов", "key": "served", "val": 50},
	{"name": "Сотня клиентов", "desc": "Обслужите 100 клиентов", "key": "served", "val": 100},
	{"name": "Первое улучшение", "desc": "Купите любое улучшение", "key": "upgrades", "val": 1},
	{"name": "Копилка", "desc": "Заработайте 500 монет", "key": "earned", "val": 500},
	{"name": "Любимое место", "desc": "Рейтинг 4,5+ (от 10 клиентов)", "key": "rating", "val": 4.5},
	{"name": "Сладкая пара", "desc": "10 заказов с выпечкой", "key": "pastry", "val": 10},
	{"name": "Бариста-универсал", "desc": "Приготовьте все 6 напитков", "key": "drinks", "val": 6},
	{"name": "Ночная смена", "desc": "10 клиентов ночью", "key": "night", "val": 10},
]
const MAX_COMBO := 10
const RUSH_EVERY := 40
const RUSH_TIME := 20.0
const PHASE_NAMES := {"morning": "Утро", "day": "День", "evening": "Вечер", "night": "Ночь"}
const SAVE_DELAY := 1.5

# ---------- сложность ----------
## Варка: базовое время (умножается на brew_mult рецепта), кофемашина −12 % за уровень
const BREW_BASE := 3.5
const BREW_UPGRADE := 0.88
## Склад: порций каждого ингредиента; «Склад» +3 за уровень
const STOCK_BASE := 6
const STOCK_PER_LEVEL := 3
## Пополнение одного ингредиента (с), «Склад» −0,4 с за уровень
const RESTOCK_TIME := 2.0
const RESTOCK_PER_LEVEL := 0.4
## Цена одной порции при пополнении
const UNIT_PRICE := {"c": 4, "m": 3, "s": 4, "p": 6}
## После скольких приготовлений рецепт считается выученным и шаги скрываются
const LEARN_AFTER := 3
## Аренда каждое утро: со 2-го дня, каждый день в 1,45 раза больше
const RENT_BASE := 150
const RENT_GROWTH := 1.45
## Темп по дням: гости приходят чаще и ждут меньше (интервал 5,5–8,5 с в первый день)
const SPAWN_DAY_MULT := 0.85
const SPAWN_MIN := 2.2
const PATIENCE_BASE := 20.0
const PATIENCE_DAY_STEP := 2.0
const PATIENCE_MIN := 9.0
## Кофемолка: напитки дороже на 10 % за уровень; «Уютный зал»: +3 с терпения
const GRINDER_PRICE := 0.1
const HALL_PATIENCE := 3.0
## Рейтинг: быстрая подача (терпение ≥ 50 %) и медленная; ушёл недовольным; не дождался места
const RATING_FAST := 0.03
const RATING_SLOW := 0.015
const RATING_LOSS := 0.35
const RATING_WALKAWAY := 0.2

var recipes: Array[DrinkRecipe] = [
	preload("res://resources/drink_recipes/espresso.tres"),
	preload("res://resources/drink_recipes/cappuccino.tres"),
	preload("res://resources/drink_recipes/americano.tres"),
	preload("res://resources/drink_recipes/latte.tres"),
	preload("res://resources/drink_recipes/mocha.tres"),
	preload("res://resources/drink_recipes/raf.tres"),
]
var pastries: Array[PastryData] = [
	preload("res://resources/pastries/croissant.tres"),
	preload("res://resources/pastries/muffin.tres"),
	preload("res://resources/pastries/donut.tres"),
	preload("res://resources/pastries/cinnamon.tres"),
]
## Гости (нарисованные персонажи с покадровой анимацией). Порядок = порядок появления:
## первые двое с начала игры, турист — после 3 гостей, интеллектуал-критик — после 10.
var customer_types: Array[CustomerType] = [
	preload("res://resources/customer_types/student.tres"),
	preload("res://resources/customer_types/freelancer.tres"),
	preload("res://resources/customer_types/tourist.tres"),
	preload("res://resources/customer_types/intellectual.tres"),
]
var upgrades: Array[UpgradeData] = [
	preload("res://resources/upgrades/coffee_machine.tres"),
	preload("res://resources/upgrades/grinder.tres"),
	preload("res://resources/upgrades/queue.tres"),
	preload("res://resources/upgrades/storage.tres"),
]

var coins := 0
var earned_total := 0
var served := 0
var lost := 0
var rating := 3.0
var levels := {"m": 0, "g": 0, "q": 0, "st": 0}
var achievements := {}
var pastry_served := 0
var night_served := 0
## Сколько раз приготовлен каждый напиток (id -> число); после LEARN_AFTER — по памяти
var drinks_made := {}
## Порции на складе: кофе, молоко, сироп, выпечка
var stock := {"c": STOCK_BASE, "m": STOCK_BASE, "s": STOCK_BASE, "p": STOCK_BASE}
## Номер дня смены (сутки — полный цикл DayNight)
var day := 1
## Время внутри суток 0..1 (ведёт DayNight); сохраняется, чтобы после перезапуска
## игры день продолжался с того же места, а не начинался заново с утра
var day_time := 0.0
## Режим «Забег бариста» (платформер): открытые уровни и лучшие монеты по уровням
var runner_unlocked := 1
var runner_best := {}
var volume := 0.6
var music_volume := 0.7
var sfx_volume := 1.0
var muted := false
var vibration := true
## Рекорд среди всех смен
var best_served := 0
var best_earned := 0
## Настройки из меню (вкладки «Общие» и «Графика»)
var hints := true            # подсветка нужной кнопки для новичков
var notifications := true    # всплывающие сообщения сверху
var profit_popups := true    # «+N» над гостем и летящие монеты
var effects := true          # пар, брызги
var shake := true            # тряска экрана при ошибке
var day_night := true        # смена освещения утро/день/вечер/ночь
var brightness := 1.0
var contrast := 1.0
var saturation := 1.0

# Не сохраняются
## Кофейня закрылась (рейтинг упал до нуля) — ждём, пока игрок начнёт заново
var is_over := false
## Итоги закрывшейся смены для экрана «Игра окончена»
var last_run := {}
var _rating_warned := false
var combo := 0
var rush_left := 0.0
var phase := "morning"
## Оттенок освещения (задаёт DayNight), клиенты слегка подстраиваются под него
var scene_tint := Color.WHITE
var _save_left := -1.0
## Сколько осталось до конца пополнения ингредиента (с), только идущие
var restock_left := {}
var _restock_total := {}
var _restock_amount := {}

func _ready() -> void:
	var d := SaveManager.load_game()
	if d != null:
		coins = d.coins
		earned_total = d.earned_total
		served = d.served
		lost = d.lost
		rating = d.rating
		for k in levels.keys():
			levels[k] = mini(int(d.levels.get(k, 0)), get_upgrade(k).max_level)
		achievements = d.achievements.duplicate()
		pastry_served = d.pastry_served
		night_served = d.night_served
		drinks_made = {}
		for id in d.drinks_made:
			drinks_made[id] = int(d.drinks_made[id])  # в старых сохранениях там true
		day = maxi(1, d.day)
		day_time = clampf(d.day_time, 0.0, 0.999)
		runner_unlocked = maxi(1, d.runner_unlocked)
		runner_best = d.runner_best.duplicate()
		for k in stock:
			stock[k] = clampi(int(d.stock.get(k, capacity())), 0, capacity())
		volume = d.volume
		music_volume = d.music_volume
		sfx_volume = d.sfx_volume
		muted = d.muted
		vibration = d.vibration
		best_served = d.best_served
		best_earned = d.best_earned
		hints = d.hints
		notifications = d.notifications
		profit_popups = d.profit_popups
		effects = d.effects
		shake = d.shake
		day_night = d.day_night
		brightness = d.brightness
		contrast = d.contrast
		saturation = d.saturation
		# игру закрыли на экране «Игра окончена» — начинаем новую смену
		if rating <= 0.0 and (served > 0 or lost > 0):
			best_served = maxi(best_served, served)
			best_earned = maxi(best_earned, earned_total)
			_reset_run(true)
	_ensure_bus("Music")
	_ensure_bus("SFX")
	apply_audio()

func _process(delta: float) -> void:
	if rush_left > 0.0:
		var before := ceili(rush_left)
		rush_left -= delta
		if rush_left <= 0.0:
			rush_left = 0.0
			SignalBus.toast_requested.emit("Час пик закончился")
			SignalBus.rush_changed.emit(0.0)
		elif ceili(rush_left) != before:
			# раз в секунду, а не каждый кадр: меньше лишней работы интерфейсу
			SignalBus.rush_changed.emit(rush_left)
	if _save_left >= 0.0:
		_save_left -= delta
		if _save_left < 0.0:
			save_game()
	_tick_restock(delta)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		save_game()

## Сохранение с небольшой задержкой: запись файла не совпадает с анимацией выдачи
## и не вызывает подтормаживаний. Несколько запросов подряд — одна запись.
func queue_save() -> void:
	if _save_left < 0.0:
		_save_left = SAVE_DELAY

# ---------- время суток ----------
func set_phase(p: String) -> void:
	var new_day := p == "morning" and phase == "night"
	phase = p
	SignalBus.phase_changed.emit(p)
	if new_day:
		_start_day(day + 1)
	elif p == "night" and not is_over:
		SignalBus.toast_requested.emit("Утром аренда: %d монет" % rent_for(day + 1))

# ---------- дни и аренда ----------
func rent_for(d: int) -> int:
	return 0 if d <= 1 else roundi(RENT_BASE * pow(RENT_GROWTH, d - 2) / 10.0) * 10

## Новый день: платим аренду. Не хватило — платим сколько есть, рейтинг −1.
func _start_day(d: int) -> void:
	day = d
	var rent := rent_for(d)
	SignalBus.day_started.emit(d)
	if is_over:
		return
	if d == THIRD_SLOT_DAY:
		SignalBus.toast_requested.emit("Слух о кофейне растёт: у стойки третье место!")
	if coins >= rent:
		coins -= rent
		SignalBus.toast_requested.emit("День %d · аренда −%d монет" % [d, rent])
		SignalBus.barista_say.emit("День %d! Аренду заплатили" % d, 2.4, "thumbs")
	else:
		coins = 0
		rating = maxf(0.0, rating - 1.0)
		SignalBus.toast_requested.emit("День %d · не хватило на аренду (%d): рейтинг −1" % [d, rent])
		SignalBus.barista_mood.emit("sad")
		SignalBus.barista_say.emit("Не хватило на аренду…", 2.6, "sad")
		SignalBus.sfx_requested.emit("wrong")
	_emit_all()
	queue_save()
	_check_rating()

# ---------- склад ----------
func capacity() -> int:
	return STOCK_BASE + STOCK_PER_LEVEL * int(levels["st"])

func restock_time() -> float:
	return maxf(0.6, RESTOCK_TIME - RESTOCK_PER_LEVEL * int(levels["st"]))

func is_restocking(k: String) -> bool:
	return restock_left.has(k)

func restock_ratio(k: String) -> float:
	if not restock_left.has(k):
		return -1.0
	return 1.0 - float(restock_left[k]) / maxf(0.01, float(_restock_total[k]))

## Сколько стоит долить ингредиент до полного.
func restock_cost(k: String) -> int:
	return (capacity() - int(stock[k])) * int(UNIT_PRICE[k])

## Взять порцию. false — пусто (или идёт пополнение).
func use_stock(k: String) -> bool:
	if is_restocking(k) or int(stock[k]) <= 0:
		return false
	stock[k] = int(stock[k]) - 1
	SignalBus.stock_changed.emit(k, stock[k])
	return true

## Начать пополнение: доливаем, на сколько хватает денег (минимум одна порция —
## поставщик выручит, чтобы игра не застряла без денег и без зёрен).
func start_restock(k: String) -> bool:
	if is_restocking(k) or int(stock[k]) >= capacity():
		return false
	var unit: int = UNIT_PRICE[k]
	var want := capacity() - int(stock[k])
	var can := clampi(coins / unit, 1, want)
	coins = maxi(0, coins - can * unit)
	_restock_total[k] = restock_time()
	restock_left[k] = _restock_total[k]
	_restock_amount[k] = can
	SignalBus.sfx_requested.emit("pour")
	SignalBus.restock_changed.emit(k, 0.0)
	_emit_all()
	queue_save()  # монеты списаны — сразу в сохранение (порции тоже, см. save_game)
	return true

## Запас для сохранения: идущее пополнение уже оплачено — засчитываем его порции,
## иначе при выходе из игры во время пополнения монеты пропали бы зря.
func _stock_for_save() -> Dictionary:
	var s := stock.duplicate()
	for k in restock_left:
		s[k] = mini(capacity(), int(s[k]) + int(_restock_amount.get(k, 0)))
	return s

func _tick_restock(delta: float) -> void:
	for k in restock_left.keys():
		restock_left[k] = float(restock_left[k]) - delta
		if restock_left[k] <= 0.0:
			restock_left.erase(k)
			stock[k] = mini(capacity(), int(stock[k]) + int(_restock_amount.get(k, capacity())))
			SignalBus.stock_changed.emit(k, stock[k])
			SignalBus.restock_changed.emit(k, -1.0)
			queue_save()
		else:
			SignalBus.restock_changed.emit(k, restock_ratio(k))

func _fill_stock() -> void:
	restock_left.clear()
	_restock_total.clear()
	for k in stock:
		stock[k] = capacity()
		SignalBus.stock_changed.emit(k, stock[k])
		SignalBus.restock_changed.emit(k, -1.0)

# ---------- рецепты по памяти ----------
func made_count(id: String) -> int:
	return int(drinks_made.get(id, 0))

## Выучен ли рецепт: шаги больше не показываются (можно подсмотреть за комбо).
func is_learned(id: String) -> bool:
	return made_count(id) >= LEARN_AFTER

## Подсмотрели выученный рецепт: комбо сгорает.
func peek_recipe() -> void:
	SignalBus.barista_say.emit("Так, как там было…", 1.4, "think")
	if combo > 0:
		combo = 0
		SignalBus.combo_changed.emit(0)
		SignalBus.toast_requested.emit("Подсмотрели рецепт — комбо сгорело")

func _phase_spawn_mult() -> float:
	match phase:
		"morning": return 0.9
		"evening": return 0.85
		"night": return 1.35
	return 1.0

func _phase_tip_mult() -> float:
	return 1.25 if phase == "night" else 1.0

func _phase_pastry_bonus() -> float:
	match phase:
		"morning": return 0.1
		"evening": return 0.2
	return 0.0

# ---------- параметры игры ----------
## Места у стойки: первые два дня — два (крайние), с 3-го дня открывается третье (среднее).
const THIRD_SLOT_DAY := 3

func active_slots() -> Array[int]:
	if day >= THIRD_SLOT_DAY:
		return [0, 1, 2]
	return [0, 2]

func brew_time(r: DrinkRecipe) -> float:
	return BREW_BASE * r.brew_mult * pow(BREW_UPGRADE, int(levels["m"]))

## С каждым днём гости приходят чаще (интервал ×0,85 за день).
func spawn_interval() -> float:
	var k := 0.65 if rush_left > 0.0 else 1.0
	var d := pow(SPAWN_DAY_MULT, day - 1)
	return maxf(SPAWN_MIN, randf_range(5.5, 8.5) * d * k * _phase_spawn_mult())

## Терпение: 20 с в первый день, с каждым днём на 2 с меньше; «Уютный зал» +3 с за уровень.
func patience_for(r: DrinkRecipe) -> float:
	var base := maxf(PATIENCE_MIN, PATIENCE_BASE - PATIENCE_DAY_STEP * (day - 1))
	return (base + HALL_PATIENCE * int(levels["q"])) * r.patience_mult

## Цена напитка с учётом кофемолки.
func drink_price(r: DrinkRecipe) -> int:
	return roundi(r.price * (1.0 + GRINDER_PRICE * int(levels["g"])))

func pick_recipe() -> DrinkRecipe:
	var pool: Array[DrinkRecipe] = []
	for r in recipes:
		if served >= r.unlock_at:
			var w := 1
			if phase == "morning" and (r.id == "espresso" or r.id == "americano"):
				w = 3
			for i in w:
				pool.append(r)
	return pool.pick_random()

func recipe_by_id(id: String) -> DrinkRecipe:
	for r in recipes:
		if r.id == id:
			return r
	return null

## Новые персонажи открываются по мере роста числа обслуженных клиентов.
func pick_customer_type() -> CustomerType:
	var n := 2
	if served >= 3:
		n = 3
	if served >= 10:
		n = 4
	return customer_types[randi() % mini(n, customer_types.size())]

func pick_recipe_for(t: CustomerType) -> DrinkRecipe:
	if randf() < t.favorite_chance:
		var fav := recipe_by_id(t.favorite_recipe)
		if fav != null and served >= fav.unlock_at:
			return fav
	return pick_recipe()

## Выпечка открывается с 4-го гостя (до этого кнопка «Выпечка» под замком)
const PASTRY_FROM := 4

func pastry_unlocked() -> bool:
	return served >= PASTRY_FROM

## Выпечка к напитку: появляется после нескольких обслуженных клиентов.
func pick_pastry_for(t: CustomerType) -> PastryData:
	if not pastry_unlocked():
		return null
	if randf() < t.pastry_chance + _phase_pastry_bonus():
		return pastries.pick_random()
	return null

func is_vip() -> bool:
	return served >= 8 and randf() < 0.08

func get_upgrade(id: String) -> UpgradeData:
	for u in upgrades:
		if u.id == id:
			return u
	return null

# ---------- события ----------
func combo_mult() -> float:
	return 1.0 + 0.05 * minf(combo, MAX_COMBO)

func register_sale(r: DrinkRecipe, patience_ratio: float, vip: bool = false, tip_mult: float = 1.0, pastry: PastryData = null) -> int:
	var base := drink_price(r) + (pastry.price if pastry != null else 0)
	var tip := roundi(base * 0.3 * patience_ratio * tip_mult * _phase_tip_mult())
	var mult := combo_mult()
	if rush_left > 0.0:
		mult *= 1.5
	if vip:
		mult *= 2.0
	var total := roundi((base + tip) * mult)
	combo += 1
	SignalBus.combo_changed.emit(combo)
	SignalBus.barista_mood.emit("smile")
	if combo == 5 or combo == 10:
		SignalBus.barista_say.emit("Комбо ×%d! Огонь!" % combo, 2.2, "cheer")
	coins += total
	earned_total += total
	served += 1
	drinks_made[r.id] = made_count(r.id) + 1
	if made_count(r.id) == LEARN_AFTER:
		SignalBus.toast_requested.emit("%s выучен — дальше по памяти" % r.display_name)
	if pastry != null:
		pastry_served += 1
	if phase == "night":
		night_served += 1
	# быстрая подача поднимает рейтинг сильнее, чем подача «на последнем издыхании»
	rating = minf(5.0, rating + (RATING_FAST if patience_ratio >= 0.5 else RATING_SLOW))
	SignalBus.toast_requested.emit("%s+%d монет (чаевые %d)" % ["VIP! " if vip else "", total, tip])
	SignalBus.sfx_requested.emit("coin")
	_emit_all()
	check_achievements()
	if served % RUSH_EVERY == 0 and rush_left <= 0.0:
		rush_left = RUSH_TIME
		SignalBus.toast_requested.emit("Час пик! Клиенты чаще, доход ×1,5")
		SignalBus.barista_say.emit("Час пик! Держимся!", 2.4, "cheer")
		SignalBus.rush_changed.emit(rush_left)
	queue_save()
	return total

## Особая способность клиента срабатывает при успешной подаче.
func apply_ability(t: CustomerType, patience_ratio: float) -> void:
	match t.ability:
		"business":
			if patience_ratio >= 0.5:
				combo += 1
				SignalBus.combo_changed.emit(combo)
				SignalBus.toast_requested.emit("Деловая хватка: комбо +1")
		"blogger":
			if patience_ratio >= 0.5:
				rating = minf(5.0, rating + 0.05)
				SignalBus.toast_requested.emit("%s выложил(а) фото в блог: рейтинг +0,05" % t.display_name)
				SignalBus.flash_requested.emit()
				SignalBus.sfx_requested.emit("camera")
		"courier":
			coins += 10
			earned_total += 10
			SignalBus.toast_requested.emit("%s оставил 10 монет сверху" % t.display_name)
		"critic":
			if patience_ratio >= 0.6:
				rating = minf(5.0, rating + 0.1)
				coins += 20
				earned_total += 20
				SignalBus.toast_requested.emit("Критик в восторге: рейтинг +0,1 и 20 монет")
			else:
				rating = maxf(0.0, rating - 0.3)
				SignalBus.toast_requested.emit("Критик недоволен: рейтинг −0,3")
				_emit_all()
				_check_rating()
		"treat_all":
			SignalBus.treat_all.emit(5.0)
			SignalBus.toast_requested.emit("Бабушка Нина угощает всех: терпение +5 с")
	_emit_all()

func register_mistake() -> void:
	SignalBus.barista_mood.emit("surprise")
	SignalBus.barista_say.emit(["Ой!", "Не то!", "Секунду…"].pick_random(), 1.4, "oops")
	if combo > 0:
		combo = 0
		SignalBus.combo_changed.emit(0)

func register_loss() -> void:
	register_mistake()
	SignalBus.barista_mood.emit("sad")
	SignalBus.barista_say.emit("Эх, не успели…", 2.0, "sad")
	coins = maxi(0, coins - 5)
	lost += 1
	rating = maxf(0.0, rating - RATING_LOSS)
	SignalBus.toast_requested.emit("Клиент ушёл: −5 монет, рейтинг −0,35")
	SignalBus.sfx_requested.emit("customer_left")
	_emit_all()
	queue_save()
	_check_rating()

## Гость не дождался свободного места у входа и ушёл: денег не теряем, рейтинг падает.
func register_walkaway() -> void:
	lost += 1
	rating = maxf(0.0, rating - RATING_WALKAWAY)
	if combo > 0:
		combo = 0
		SignalBus.combo_changed.emit(0)
	SignalBus.toast_requested.emit("Гость не дождался места и ушёл: рейтинг −0,2")
	SignalBus.sfx_requested.emit("customer_left")
	_emit_all()
	queue_save()
	_check_rating()

## После падения рейтинга: предупреждение, когда он низкий, и закрытие кофейни на нуле.
func _check_rating() -> void:
	if is_over:
		return
	if rating <= 0.0:
		_game_over()
		return
	if rating < 1.0 and not _rating_warned:
		_rating_warned = true
		SignalBus.toast_requested.emit("Рейтинг почти на нуле! Ещё немного — и кофейня закроется")
		SignalBus.barista_say.emit("Гости недовольны… Соберёмся!", 2.4, "oops")
	elif rating >= 1.5:
		_rating_warned = false

## Рейтинг упал до нуля: кофейня закрывается. Итоги смены — в last_run,
## рекорд обновляется, экран «Игра окончена» показывает GameOver (scripts/ui/game_over.gd).
func _game_over() -> void:
	is_over = true
	var record := served > best_served
	last_run = {"served": served, "earned": earned_total, "lost": lost, "day": day,
		"best": maxi(served, best_served), "record": record and served > 0}
	best_served = maxi(best_served, served)
	best_earned = maxi(best_earned, earned_total)
	SignalBus.barista_mood.emit("sad")
	SignalBus.barista_say.emit("Мы закрываемся…", 3.0, "sad")
	save_game()
	SignalBus.game_over.emit()

## Новая смена после закрытия: деньги, гости, улучшения и рейтинг — с нуля,
## достижения и рекорд остаются.
func restart_run() -> void:
	_reset_run(true)
	is_over = false
	_rating_warned = false

func buy(id: String) -> bool:
	var u := get_upgrade(id)
	if u == null or levels[id] >= u.max_level:
		return false
	var c := u.cost(levels[id])
	if coins < c:
		return false
	coins -= c
	levels[id] += 1
	SignalBus.toast_requested.emit("%s ур. %d: %s" % [u.display_name, levels[id], upgrade_effect(id)])
	if id == "st":
		for k in stock:
			SignalBus.stock_changed.emit(k, stock[k])
	SignalBus.sfx_requested.emit("coin")
	_emit_all()
	check_achievements()
	save_game()
	return true

## Что даёт улучшение сейчас — коротко, для сообщения о покупке.
func upgrade_effect(id: String) -> String:
	match id:
		"m": return "варка ×%s" % ("%.2f" % pow(BREW_UPGRADE, int(levels["m"]))).replace(".", ",")
		"g": return "напитки дороже на %d %%" % roundi(GRINDER_PRICE * 100.0 * int(levels["g"]))
		"q": return "гости ждут на %d с дольше" % roundi(HALL_PATIENCE * int(levels["q"]))
		"st": return "запас %d порций, пополнение %s с" % [capacity(), ("%.1f" % restock_time()).replace(".", ",")]
	return ""

func _stat(key: String) -> float:
	match key:
		"served": return served
		"earned": return earned_total
		"upgrades": return int(levels["m"]) + int(levels["g"]) + int(levels["q"]) + int(levels["st"])
		"rating": return rating if served >= 10 else 0.0
		"pastry": return pastry_served
		"drinks": return drinks_made.size()
		"night": return night_served
	return 0.0

func check_achievements() -> void:
	for a in ACHIEVEMENTS:
		if not achievements.has(a["name"]) and _stat(a["key"]) >= a["val"]:
			achievements[a["name"]] = true
			SignalBus.toast_requested.emit("Достижение: " + a["name"])
			SignalBus.barista_say.emit("Ура! Новое достижение!", 1.8, "cheer")

func _emit_all() -> void:
	SignalBus.coins_changed.emit(coins)
	SignalBus.rating_changed.emit(rating, served)
	SignalBus.levels_changed.emit()

# ---------- отклик на тап ----------
func haptic(ms: int) -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

# ---------- звук ----------
func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus()
		var i := AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, "Master")

func _set_bus(bus_name: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i != -1:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))

func set_volume(v: float) -> void:
	volume = v
	apply_audio()

func set_music_volume(v: float) -> void:
	music_volume = v
	apply_audio()

func set_sfx_volume(v: float) -> void:
	sfx_volume = v
	apply_audio()

func set_muted(m: bool) -> void:
	muted = m
	apply_audio()

func set_vibration(v: bool) -> void:
	vibration = v

func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, muted)
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx_volume)

# ---------- сохранение ----------
func save_game() -> void:
	_save_left = -1.0
	var d := SaveData.new()
	d.coins = coins
	d.earned_total = earned_total
	d.served = served
	d.lost = lost
	d.rating = rating
	d.levels = levels.duplicate()
	d.achievements = achievements.duplicate()
	d.pastry_served = pastry_served
	d.night_served = night_served
	d.drinks_made = drinks_made.duplicate()
	d.stock = _stock_for_save()
	d.day = day
	d.day_time = day_time
	d.runner_unlocked = runner_unlocked
	d.runner_best = runner_best.duplicate()
	d.volume = volume
	d.music_volume = music_volume
	d.sfx_volume = sfx_volume
	d.muted = muted
	d.vibration = vibration
	d.best_served = best_served
	d.best_earned = best_earned
	d.hints = hints
	d.notifications = notifications
	d.profit_popups = profit_popups
	d.effects = effects
	d.shake = shake
	d.day_night = day_night
	d.brightness = brightness
	d.contrast = contrast
	d.saturation = saturation
	SaveManager.save_game(d)

## Изменение настройки из меню: сохраняем и сообщаем всем, кто от неё зависит.
func set_option(key: String, value: Variant) -> void:
	set(key, value)
	SignalBus.options_changed.emit()
	queue_save()

## Полный сброс из меню: всё с нуля, включая достижения и рекорд.
func reset_progress() -> void:
	is_over = false
	_rating_warned = false
	_reset_run(false)

## keep_meta — оставить достижения и рекорд (новая смена после закрытия кофейни).
func _reset_run(keep_meta: bool) -> void:
	coins = 0
	earned_total = 0
	served = 0
	lost = 0
	rating = 3.0
	levels = {"m": 0, "g": 0, "q": 0, "st": 0}
	pastry_served = 0
	night_served = 0
	drinks_made = {}
	day = 1
	day_time = 0.0
	_fill_stock()
	if not keep_meta:
		runner_unlocked = 1
		runner_best = {}
		achievements = {}
		best_served = 0
		best_earned = 0
	combo = 0
	rush_left = 0.0
	SignalBus.combo_changed.emit(0)
	SignalBus.rush_changed.emit(0.0)
	save_game()
	_emit_all()
	SignalBus.progress_reset.emit()
