class_name SaveData
extends Resource

@export var coins := 0
@export var earned_total := 0
@export var served := 0
@export var lost := 0
@export var rating := 3.0
@export var levels := {"m": 0, "g": 0, "q": 0, "st": 0}
## Порции на складе (кофе, молоко, сироп, выпечка) и номер дня смены
@export var stock := {}
@export var day := 1
## Режим «Забег бариста»: сколько уровней открыто и лучший результат (монеты) по уровням
@export var runner_unlocked := 1
@export var runner_best := {}
## Время внутри суток 0..1 (утро — 0)
@export var day_time := 0.0
@export var achievements := {}
@export var pastry_served := 0
@export var night_served := 0
@export var drinks_made := {}
@export var volume := 0.6
@export var music_volume := 0.7
@export var sfx_volume := 1.0
@export var muted := false
@export var vibration := true
## Рекорд среди всех смен (не сбрасывается, когда кофейня закрывается)
@export var best_served := 0
@export var best_earned := 0
## Настройки из меню
@export var hints := true
@export var notifications := true
@export var profit_popups := true
@export var effects := true
@export var shake := true
@export var day_night := true
@export var brightness := 1.0
@export var contrast := 1.0
@export var saturation := 1.0
