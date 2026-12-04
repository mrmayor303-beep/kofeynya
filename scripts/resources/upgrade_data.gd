class_name UpgradeData
extends Resource

@export var id := ""
@export var display_name := ""
@export var base_cost := 30
@export var max_level := 10
## Во сколько раз дорожает каждый следующий уровень
@export var cost_growth := 1.15
@export var description := ""

func cost(level: int) -> int:
	return roundi(base_cost * pow(cost_growth, level))
