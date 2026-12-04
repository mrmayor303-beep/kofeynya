class_name CustomerType
extends Resource

@export var id := ""
@export var display_name := ""
@export var patience_mult := 1.0
@export var tip_mult := 1.0
@export var favorite_recipe := "espresso"
@export var favorite_chance := 0.5
## Шанс заказать выпечку к напитку
@export var pastry_chance := 0.25
## Особая способность: sweet, business, treat_all, blogger, courier, critic
@export var ability := ""
@export var ability_name := ""
## Четыре состояния спрайта: ожидание, радость, злость, уход (вид со спины)
@export var sprite: Texture2D
@export var sprite_happy: Texture2D
@export var sprite_angry: Texture2D
@export var sprite_leave: Texture2D
@export var face_neutral: Texture2D
@export var face_happy: Texture2D
@export var face_angry: Texture2D
## Тот же вид спереди с закрытыми глазами — клиент моргает, пока ждёт
@export var sprite_blink: Texture2D
## Рост персонажа относительно самого высокого (1.0). Задан в генераторе рисунков
## (поле scale в CHARACTERS) — нужен, чтобы шаг совпадал с рисунком и облачко было над головой.
@export var size_scale := 1.0
## Покадровый шаг (вид сбоку, лицом вправо): кадры на два шага
@export var walk_frames: Array[Texture2D] = []
## Те же кадры с сердитым лицом — для ухода недовольного клиента (необязательно)
@export var walk_angry_frames: Array[Texture2D] = []
## Длина шага в игре при росте 1.0, px; 0 — взять из генератора векторных персонажей
@export var walk_step := 0.0

@export_group("Анимация ожидания")
## Спокойное ожидание: кадры сменяют друг друга (переминается, поправляет рюкзак)
@export var idle_frames: Array[Texture2D] = []
## Терпение на исходе: думает, барабанит пальцами
@export var wait_frames: Array[Texture2D] = []
## Почти ушёл: руки скрещены
@export var angry_frames: Array[Texture2D] = []
## Радость, когда принесли заказ
@export var happy_frames: Array[Texture2D] = []
## Машет рукой, когда подошёл к стойке
@export var greet_sprite: Texture2D
## Злость, когда уходит, не дождавшись
@export var rage_sprite: Texture2D
