extends Node

signal coins_changed(coins: int)
signal rating_changed(rating: float, served: int)
signal levels_changed
## Текущий заказ (null, если ждём клиента), шаг и занят ли бариста варкой
signal order_changed(customer: Customer, progress: int, brewing: bool)
signal order_failed
signal ingredient_pressed(key: String)
signal ingredient_ok(key: String, progress: int)
## Все шаги заказа сделаны — заказ ушёл бариста в очередь варки
signal order_completed
## Нажат не тот ингредиент (для анимации кнопки)
signal ingredient_wrong(key: String)
## Монеты летят от клиента к счётчику (позиция в координатах экрана)
signal coins_fly(from: Vector2, amount: int)
signal toast_requested(text: String)
## Имя звука; через двоеточие можно задать высоту: "click:1.2"
signal sfx_requested(sfx_name: String)
signal settings_requested
## Изменилась настройка (графика, подсказки, уведомления…)
signal options_changed
## Показать главное меню
signal main_menu_requested
signal combo_changed(combo: int)
signal rush_changed(seconds_left: float)
signal barista_mood(mood: String)
## Реплика бариста; anim — действие под смысл фразы: wave, thumbs, nod, cheer, oops,
## sad, point, heart, smell, think, serve, busy (см. scripts/gameplay/barista.gd)
signal barista_say(text: String, seconds: float, anim: String)
## Рейтинг упал до нуля — кофейня закрывается, игра начинается заново
signal game_over
signal flash_requested
signal treat_all(seconds: float)
signal phase_changed(phase: String)
## Запас ингредиента изменился (порций осталось) / идёт пополнение (0..1, -1 — не идёт)
signal stock_changed(key: String, left: int)
signal restock_changed(key: String, ratio: float)
## Начался новый день (номер дня)
signal day_started(day: int)
signal progress_reset
