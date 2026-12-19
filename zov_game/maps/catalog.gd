extends RefCounted

# ResourceLoader lists imported resources. JSON maps are plain files.
static func read(id: String) -> Dictionary:
	if not id.is_valid_identifier():
		return {}
	var path := "res://maps/%s.json" % id
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("id") != id or not data.get("name") is String:
		return {}
	if data.get("season", "ordinary") not in ["ordinary", "winter"]:
		return {}
	if not data.get("city", false) is bool:
		return {}
	if not data.get("background") is String or not ResourceLoader.exists(data.background, "Texture2D"):
		return {}
	if not data.get("buildings") is Array or data.buildings.is_empty():
		return {}
	var seen := {}
	for item in data.buildings:
		if not item is Dictionary or not item.get("id") is String or not item.id.is_valid_identifier():
			return {}
		if seen.has(item.id) or not item.get("name") is String:
			return {}
		seen[item.id] = true
		if not item.get("pos") is Array or item.pos.size() != 2:
			return {}
		for coord in item.pos:
			if not coord is float or not is_finite(coord):
				return {}
		item.pos = Vector2(item.pos[0], item.pos[1])
		for key in ["sprite", "owner", "power"]:
			if not item.get(key) is float or item[key] < 0 or int(item[key]) != item[key]:
				return {}
			item[key] = int(item[key])
		if item.sprite >= 8 or item.owner > 3:
			return {}
	if data.get("city", false):
		var starts := [0, 0, 0, 0]
		var points := []
		for site in data.buildings:
			if site.sprite >= 6 or not Rect2(300, 160, 910, 512).has_point(site.pos):
				return {}
			starts[site.owner] += 1
			for other in points:
				if site.pos.distance_to(other) < 90:
					return {}
			points.append(site.pos)
		if 0 in starts:
			return {}
	return data

const DEFAULT := "rail_yard"
const PREFERENCE := "user://city.cfg"

static func available(season := "") -> Dictionary:
	var result := {}
	for file in DirAccess.get_files_at("res://maps"):
		if file.get_extension() != "json":
			continue
		var data := read(file.get_basename())
		if not season.is_empty() and data.get("season", "ordinary") != season:
			continue
		if data.get("city", false):
			result[data.id] = data.name
	return result

static func preferred(path := PREFERENCE) -> String:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		var id = config.get_value("city", "id")
		if id is String and read(id).get("city", false):
			return id
	return DEFAULT

static func remember(id: String, path := PREFERENCE) -> Error:
	var config := ConfigFile.new()
	config.set_value("city", "id", id)
	return config.save(path)

static func random_city(count: int, history: Array) -> String:
	var pool := []
	for id in available():
		if count in read(id).get("players",[2,3,4]) and id not in history.slice(-2):
			pool.append(id)
	return pool.pick_random() if pool else ""
