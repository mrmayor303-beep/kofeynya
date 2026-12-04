extends SceneTree
## Растеризует SVG персонажей в PNG силами самого Godot (модуль ThorVG).
## Запуск: godot --headless --script <путь>/rasterize.gd -- <manifest.txt>
## Каждая строка манифеста: путь_к_svg|путь_к_png|масштаб

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Укажите манифест: -- <manifest.txt>")
		quit(1)
		return
	var f := FileAccess.open(args[0], FileAccess.READ)
	if f == null:
		printerr("Не открыть манифест: ", args[0])
		quit(1)
		return
	var done := 0
	var failed := 0
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "":
			continue
		var parts := line.split("|")
		var img := Image.new()
		var err := img.load_svg_from_string(FileAccess.get_file_as_string(parts[0]), parts[2].to_float())
		if err != OK:
			printerr("SVG не прочитан: ", parts[0])
			failed += 1
			continue
		DirAccess.make_dir_recursive_absolute(parts[1].get_base_dir())
		if img.save_png(parts[1]) != OK:
			printerr("PNG не записан: ", parts[1])
			failed += 1
			continue
		done += 1
	print("PNG готово: %d, ошибок: %d" % [done, failed])
	quit(1 if failed > 0 else 0)
