class_name RunnerLevels
extends RefCounted
## Уровни режима «Забег бариста». Каждый уровень — сетка 16 строк; строится функциями
## (земля, ямы, полки, монеты, враги), чтобы ямы и уступы гарантированно были по прыжку:
## прыжок — почти до 5 клеток вверх (полки и ящики на 4 клетки выше пола — с запасом)
##
## Символы сетки:
##   #  земля / стена            =  полка (запрыгнуть снизу, стоять сверху)
##   B  ящик с зёрнами: 3 монеты X  ящик с двойным эспрессо (двойной прыжок 10 с)
##   o  монета                   ^  лужа горячего кофе (обжигает)
##   S  паровой клапан (по очереди пыхает паром вверх на 3 клетки)
##   M  поднос, ездит вправо-влево на 3 клетки   N — то же на 5 клеток
##   V  поднос-лифт: верх подноса на верхней грани клетки, ездит вверх на 6 клеток и обратно
##   w  недовольный гость (ходит)  r — быстрый   j — прыгучий
##   C  флажок-чекпоинт           P  старт       F  дверь кофейни — финиш

const TILE := 48
const ROWS := 16

const INFO := [
	{"name": "Утренняя улица", "desc": "Разминка: монеты, ящики с зёрнами и первые недовольные гости",
		"sky": [Color("#ffd9a0"), Color("#f2a56b")], "top": Color("#c9b49a"), "body": Color("#7d6a5a")},
	{"name": "Рынок зёрен", "desc": "Лужи горячего кофе, паровые клапаны, подносы-лифты",
		"sky": [Color("#ffc98a"), Color("#e07a4f")], "top": Color("#b07a45"), "body": Color("#6b4428")},
	{"name": "Крыши в час пик", "desc": "Пропасти между крышами, быстрые и прыгучие гости",
		"sky": [Color("#f6a46c"), Color("#7a4a6e")], "top": Color("#c0623e"), "body": Color("#5e3a34")},
]

static func count() -> int:
	return INFO.size()

static func map(i: int) -> PackedStringArray:
	match i:
		0: return _level1()
		1: return _level2()
		_: return _level3()

## Сетка уровня с простыми «кистями».
class Grid:
	var cols := 0
	var cells: Array = []

	func _init(c: int) -> void:
		cols = c
		for y in ROWS:
			var row: Array[String] = []
			row.resize(c)
			row.fill(" ")
			cells.append(row)

	func put(x: int, y: int, ch: String) -> void:
		if x >= 0 and x < cols and y >= 0 and y < ROWS:
			cells[y][x] = ch

	## Земля от x0 до x1 включительно, верх — строка top (по умолчанию 14), до самого низа
	func ground(x0: int, x1: int, top: int = 14) -> void:
		for x in range(x0, x1 + 1):
			for y in range(top, ROWS):
				put(x, y, "#")

	func block(x0: int, x1: int, y0: int, y1: int) -> void:
		for x in range(x0, x1 + 1):
			for y in range(y0, y1 + 1):
				put(x, y, "#")

	func shelf(x0: int, x1: int, y: int) -> void:
		for x in range(x0, x1 + 1):
			put(x, y, "=")

	func coins(x0: int, x1: int, y: int) -> void:
		for x in range(x0, x1 + 1):
			put(x, y, "o")

	func build() -> PackedStringArray:
		var out := PackedStringArray()
		for row in cells:
			out.append("".join(row))
		return out

## 1. Утренняя улица — учимся: ямы по 2–3 клетки, ступенька, одна лужа.
static func _level1() -> PackedStringArray:
	var g := Grid.new(112)
	g.ground(0, 18)
	g.put(2, 13, "P")
	g.coins(5, 8, 12)
	g.put(9, 10, "B")
	g.put(15, 13, "w")
	g.coins(19, 20, 11)          # над ямой
	g.ground(21, 40)
	g.shelf(24, 28, 10)
	g.coins(24, 28, 9)
	g.put(27, 13, "w")
	g.put(32, 10, "B")
	g.put(33, 10, "X")
	g.put(34, 10, "B")
	g.put(38, 13, "w")
	g.ground(41, 54, 12)         # плато на 2 клетки выше
	g.coins(43, 46, 10)
	g.put(49, 11, "w")
	g.put(53, 11, "C")
	g.coins(55, 57, 10)          # над ямой
	g.ground(58, 75)
	g.put(62, 13, "^")
	g.put(63, 13, "^")
	g.coins(61, 64, 10)
	g.shelf(66, 70, 10)
	g.coins(66, 70, 9)
	g.put(68, 13, "w")
	g.put(71, 13, "w")          # не у самой ямы: перепрыгнул гостя — есть где приземлиться
	g.coins(76, 78, 11)
	g.ground(79, 111)
	g.block(84, 85, 12, 13)      # ступенька
	g.put(90, 13, "w")
	g.put(94, 10, "B")
	g.coins(96, 99, 12)
	g.put(101, 13, "w")
	g.put(107, 13, "F")
	return g.build()

## 2. Рынок зёрен — лужи, паровые клапаны, поднос через яму и поднос-лифт на высокий прилавок.
static func _level2() -> PackedStringArray:
	var g := Grid.new(142)
	g.ground(0, 30)
	g.put(2, 13, "P")
	g.coins(5, 8, 12)
	g.put(11, 13, "S")
	g.put(15, 13, "w")
	for x in range(18, 21):
		g.put(x, 13, "^")
	g.coins(18, 20, 10)
	g.shelf(22, 25, 10)
	g.coins(22, 25, 9)
	g.put(27, 13, "j")
	g.put(29, 10, "X")
	g.put(32, 13, "M")           # поднос через яму 31–36
	g.coins(33, 35, 10)
	g.ground(37, 56)
	g.put(41, 13, "S")
	g.coins(42, 43, 12)
	g.put(45, 13, "S")
	g.put(49, 13, "w")
	g.put(53, 13, "j")
	g.put(55, 13, "C")
	g.put(57, 14, "V")           # лифт в яме 57–58: внизу вровень с полом, наверху — с прилавком
	g.ground(59, 76, 8)
	g.coins(61, 66, 6)
	g.put(65, 7, "w")
	g.put(69, 4, "B")
	g.put(70, 4, "B")
	g.put(73, 7, "w")
	g.ground(77, 100)            # спрыгнуть вниз
	g.coins(77, 79, 11)
	g.put(81, 13, "^")
	g.put(82, 13, "^")
	g.put(85, 13, "S")
	g.put(88, 13, "j")
	for x in range(90, 93):
		g.put(x, 13, "^")
	g.shelf(90, 92, 10)
	g.coins(90, 92, 9)
	g.put(96, 13, "w")
	g.put(99, 10, "B")
	g.put(102, 13, "N")          # длинный поднос через яму 101–106
	g.coins(102, 105, 10)
	g.ground(107, 141)
	g.put(108, 13, "C")
	g.put(113, 13, "S")
	g.put(117, 13, "w")
	g.put(120, 13, "j")
	g.put(123, 13, "^")
	g.put(124, 13, "^")
	g.coins(126, 130, 12)
	g.put(131, 13, "w")
	g.put(137, 13, "F")
	return g.build()

## 3. Крыши в час пик — крыши на разной высоте, ямы до 4 клеток, подносы, быстрые гости.
static func _level3() -> PackedStringArray:
	var g := Grid.new(162)
	g.ground(0, 14, 12)
	g.put(2, 11, "P")
	g.coins(5, 9, 10)
	g.put(11, 11, "w")
	g.coins(15, 17, 9)
	g.ground(18, 30, 11)
	g.put(24, 10, "r")
	g.put(28, 7, "B")
	g.shelf(32, 33, 10)          # ступенька посреди ямы 31–34
	g.coins(32, 33, 9)
	g.ground(35, 48, 12)
	g.put(40, 11, "S")
	g.put(45, 11, "j")
	g.put(50, 11, "M")           # поднос через яму 49–55
	g.coins(50, 54, 9)
	g.ground(56, 70, 10)
	g.put(58, 9, "C")
	g.put(64, 9, "r")
	g.put(67, 9, "^")
	g.put(68, 9, "^")
	g.coins(71, 72, 8)
	g.ground(73, 85, 12)
	g.put(77, 8, "B")
	g.put(78, 8, "X")
	g.put(81, 11, "w")
	g.put(84, 11, "j")
	g.coins(86, 88, 10)
	g.ground(89, 100, 13)
	g.put(92, 12, "S")
	g.put(95, 12, "S")
	g.put(98, 12, "r")
	g.put(102, 12, "M")          # два подноса через яму 101–108
	g.put(106, 12, "M")
	g.coins(102, 107, 10)
	g.ground(109, 125, 11)
	g.put(110, 10, "C")
	g.put(114, 10, "j")
	g.put(117, 10, "^")
	g.put(118, 10, "^")
	g.put(121, 10, "r")
	g.coins(126, 128, 9)
	g.ground(129, 161, 12)
	g.coins(131, 136, 10)
	g.put(134, 11, "r")
	g.put(139, 11, "j")
	g.put(143, 8, "B")
	g.put(146, 11, "w")
	g.put(150, 11, "r")
	g.put(156, 11, "F")
	return g.build()
