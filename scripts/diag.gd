extends RefCounted
# Журнал для поиска вылетов: что происходило перед тем, как игра закрылась.

const TRAIL = "user://trail.txt"
const REPORT = "user://crash.txt"
const DIRTY = "user://running"

static var file

static func start():
	# Если метка осталась с прошлого запуска, игра закрылась сама.
	if FileAccess.file_exists(DIRTY):
		var lines = FileAccess.get_file_as_string(TRAIL).split("\n")
		var text = "ОТЧЁТ О ВЫЛЕТЕ\nУстройство: %s, Android %s\nГрафика: %s\n" % [OS.get_model_name(), OS.get_version(), RenderingServer.get_video_adapter_name()]
		text += "\n".join(lines.slice(max(0, lines.size() - 40)))
		text += "\n--- журнал движка ---\n" + engine_log()
		var out = FileAccess.open(REPORT, FileAccess.WRITE)
		if out:
			out.store_string(text)
		DirAccess.remove_absolute(DIRTY)
	file = FileAccess.open(TRAIL, FileAccess.WRITE)

static func engine_log():
	var dir = DirAccess.open("user://logs")
	if dir == null:
		return "нет"
	var names = Array(dir.get_files())
	names.erase("godot.log")
	if names.is_empty():
		return "нет"
	names.sort()
	return FileAccess.get_file_as_string("user://logs/" + names[-1]).right(3000)

static func add(text):
	if file:
		file.store_line("%.1f %s" % [Time.get_ticks_msec() / 1000.0, text])
		file.flush()
	print("TRAIL ", text)

static func running(on):
	if on:
		var mark = FileAccess.open(DIRTY, FileAccess.WRITE)
		if mark:
			mark.store_line("1")
	elif FileAccess.file_exists(DIRTY):
		DirAccess.remove_absolute(DIRTY)

static func report():
	return FileAccess.get_file_as_string(REPORT) if FileAccess.file_exists(REPORT) else ""
