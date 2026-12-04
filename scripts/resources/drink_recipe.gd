class_name DrinkRecipe
extends Resource

@export var id := ""
@export var display_name := ""
## Ключи ингредиентов по порядку: c = кофе, m = молоко, s = сироп
@export var ingredients := PackedStringArray()
@export var price := 10
@export var patience_mult := 1.0
@export var icon: Texture2D
## Множитель времени варки
@export var brew_mult := 1.0
## С какого числа обслуженных клиентов напиток появляется в заказах
@export var unlock_at := 0
