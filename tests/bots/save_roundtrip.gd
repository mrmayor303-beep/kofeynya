extends Node
## Проверка сохранения. Режимы (аргумент mode=...):
##   write  — 3-й день, вечер, 1000 монет, молоко 1 + пополнение, выход посреди пополнения;
##   legacy — пишет сохранение старого формата save.tres (5-й день, 777 монет) без save.json;
##   evil   — пишет save.tres со встроенным скриптом (его нельзя загружать);
##   read   — печатает, что загрузилось при запуске.
var mode := "read"
var el := 0.0
var done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			mode = a.substr(5)
	if mode == "read":
		print("SAVE read: day=%d day_time=%.2f phase=%s coins=%d levels=%s stock=%s json=%s" % [GameManager.day, GameManager.day_time, GameManager.phase, GameManager.coins, str(GameManager.levels), str(GameManager.stock), FileAccess.file_exists(SaveManager.SAVE_PATH)])

func _clear_json() -> void:
	for p: String in [SaveManager.SAVE_PATH, SaveManager.TMP_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

func _process(delta: float) -> void:
	el += delta
	if done:
		return
	if mode == "legacy":
		done = true
		var d := SaveData.new()
		d.day = 5
		d.coins = 777
		d.levels = {"m": 2, "g": 1, "q": 0, "st": 0}
		d.stock = {"c": 4, "m": 5, "s": 6, "p": 2}
		ResourceSaver.save(d, SaveManager.LEGACY_PATH)
		_clear_json()
		print("SAVE legacy written")
		get_tree().quit()
		return
	if mode == "evil":
		done = true
		var f := FileAccess.open(SaveManager.LEGACY_PATH, FileAccess.WRITE)
		f.store_string('[gd_resource type="Resource" load_steps=2 format=3]\n\n[sub_resource type="GDScript" id="1"]\nscript/source = "extends Resource\\nfunc _init():\\n\\tprint(\\"EVIL CODE RAN\\")\\n"\n\n[resource]\nscript = SubResource("1")\n')
		f.close()
		_clear_json()
		print("SAVE evil written")
		get_tree().quit()
		return
	var mm = get_tree().root.find_child("MainMenu", true, false)
	if mm != null and mm.visible:
		mm._start_game()
	if mode == "read":
		if el > 0.5:
			done = true
			print("SAVE after start: day=%d day_time=%.2f phase=%s" % [GameManager.day, GameManager.day_time, GameManager.phase])
			get_tree().quit()
		return
	if el < 0.5:
		return
	done = true
	GameManager.reset_progress()
	GameManager.coins = 1000
	GameManager.day = 3
	var dn = get_tree().root.find_child("DayNight", true, false)
	dn._t = 0.6
	GameManager.day_time = 0.6
	GameManager.stock["m"] = 1
	GameManager.start_restock("m")
	print("SAVE write: coins_after_restock=%d stock=%s restocking=%s" % [GameManager.coins, str(GameManager.stock), str(GameManager.restock_left)])
	GameManager.save_game()
	get_tree().quit()
