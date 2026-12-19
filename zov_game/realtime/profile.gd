extends RefCounted

const PATH = "user://realtime.cfg"
var config := ConfigFile.new()

func _init():
	config.load(PATH)

func get_stat(key: String, fallback = 0):
	return config.get_value("profile",key,fallback)

func update(key: String, value):
	config.set_value("profile",key,value)
	if config.save(PATH) != OK:
		push_warning("Не удалось сохранить профиль")

func finish(result: String):
	if result == "Победа":
		update("wins",get_stat("wins")+1)
	update("games",get_stat("games")+1)

func rate() -> String:
	return "%d%%" % roundi(100.0*get_stat("wins")/get_stat("games")) if get_stat("games") else "—"
