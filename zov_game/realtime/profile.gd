extends RefCounted

const Magic = preload("res://realtime/rituals.gd")
var rituals: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://realtime/balance.json")).rituals
var path: String
var config := ConfigFile.new()
var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://realtime/progression.json"))
var writable := true

func _init(file := "user://realtime.cfg"):
	path = file
	if FileAccess.file_exists(path) and config.load(path)!=OK:
		config.clear()
		writable = false
		push_warning("Профиль повреждён. Исходный файл сохранён.")

func opened() -> Array:
	return Magic.unlocked(rituals,level(),get_stat("opened",[]))

func get_stat(key: String, fallback = 0):
	return config.get_value("profile",key,fallback)

# Stage a complete transaction before publishing the new in-memory balance.
func commit(values: Dictionary, match_id := "") -> bool:
	if not writable:
		return false
	var next := ConfigFile.new()
	if next.parse(config.encode_to_text())!=OK:
		return false
	for k in values:
		next.set_value("profile",k,values[k])
	# Retain previously earned abilities and migrate existing XP on the next write.
	var new_level := 1+floori(next.get_value("profile","xp",0)/rules.xp_per_level)
	next.set_value("profile","opened",Magic.unlocked(rituals,new_level,opened()))
	next.set_value("profile","version",2)
	if match_id:
		next.set_value("completed",match_id,true)
	var tmp := ProjectSettings.globalize_path(path+".tmp")
	if next.save(tmp)!=OK:
		return false
	if DirAccess.rename_absolute(tmp,ProjectSettings.globalize_path(path))!=OK:
		DirAccess.remove_absolute(tmp)
		return false
	config=next
	return true

func update(key: String,value):
	if not commit({key:value}):
		push_warning("Не удалось сохранить профиль")

func rename_player(raw: String) -> bool:
	var clean := raw.strip_edges()
	if clean.is_empty() or clean.length()>14 or "\n" in clean or "\r" in clean:
		return false
	return commit({"name":clean})

func rating() -> int:
	return get_stat("rating",int(rules.initial_rating))

func level() -> int:
	return 1+floori(get_stat("xp")/rules.xp_per_level)

func losses() -> int:
	return maxi(0,get_stat("games")-get_stat("wins"))

func rate() -> String:
	return "%d%%" % roundi(100.0*get_stat("wins")/get_stat("games")) if get_stat("games") else "—"

func finish(game) -> Dictionary:
	if game.result not in ["Победа","Поражение"] or game.match_id.is_empty():
		return {"error":"Нет завершённого боя"}
	# Loading a checkpoint must not undo claims already committed to the profile.
	var disk := ConfigFile.new()
	if FileAccess.file_exists(path) and disk.load(path)!=OK:
		return {"error":"Не удалось прочитать профиль","retry":true}
	if config.has_section_key("completed",game.match_id) or disk.has_section_key("completed",game.match_id):
		return {"error":"Этот бой уже учтён"}
	var won: bool = game.result=="Победа"
	var reward: Dictionary = rules.win if won else rules.loss
	var xp: int = get_stat("xp")+int(reward.xp)
	var gained := 1+floori(xp/rules.xp_per_level)-level()
	var gems := gained*int(rules.gems_per_level)
	var score := maxi(0,rating()+int(reward.rating))
	var change := score-rating()
	var values := {"xp":xp,"rating":score,"coins":get_stat("coins")+int(reward.coins),
		"gems":get_stat("gems")+gems,"games":get_stat("games")+1,"wins":get_stat("wins")+int(won)}
	if not commit(values,game.match_id):
		return {"error":"Не удалось записать профиль","retry":true}
	return {"xp":int(reward.xp),"coins":int(reward.coins),"rating":change,"gems":gems,"level":level()}

func rank_of(id: String) -> int:
	return get_stat("skill_"+id)

func price(id: String) -> int:
	if not rules.skills.has(id):
		return -1
	var prices: Array = rules.skills[id].prices
	return int(prices[rank_of(id)]) if rank_of(id) in range(prices.size()) else -1

func purchase(id: String) -> String:
	var cost := price(id)
	if cost<0:
		return "Улучшение недоступно"
	var currency: String = rules.skills[id].currency
	if get_stat(currency)<cost:
		return "Не хватает монет" if currency=="coins" else "Не хватает кристаллов"
	var values := {}
	values[currency]=get_stat(currency)-cost
	values["skill_"+id]=rank_of(id)+1
	if not commit(values):
		return "Покупка не сохранена"
	return ""

func bonuses() -> Dictionary:
	var result := {}
	for id in rules.skills:
		result[id]=1.0+rank_of(id)*rules.skills[id].percent/100.0
	return result
