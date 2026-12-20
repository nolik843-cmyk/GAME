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
		if data.has("layouts"):
			if not data.layouts is Dictionary:
				return {}
			for n in [2,3,4]:
				var layout = data.layouts.get(str(n))
				if not layout is Array or layout.size() <= n:
					return {}
				for entry in layout:
					if not entry is Array or entry.size()!=3:
						return {}
					for v in entry:
						if not v is float or not is_finite(v):
							return {}
					if entry[2]!=int(entry[2]) or entry[2]<0 or entry[2]>=6:
						return {}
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

# В каталоге храним только метаданные. Здания создаются заново в каждом бою.
const HISTORY_LIMIT := 10
static var index := {}

static func available(season := "") -> Dictionary:
	if index.is_empty():
		scan()
	var result := {}
	for id in index:
		if season.is_empty() or index[id].season==season:
			result[id]=index[id].name
	return result

const ACTIVE = ['parking', 'rail_yard', 'ring', 'cemetery', 'airfield', 'downtown', 'quarter', 'winter_circle', 'winter_rail', 'winter_lake', 'winter_square', 'winter_village', 'winter_graves', 'winter_ski', 'winter_forest', 'winter_christmas']
static func scan():
	index.clear()
	for file in DirAccess.get_files_at("res://maps"):
		if file.get_basename() not in ACTIVE or file.get_extension() != "json":
			continue
		var data := read(file.get_basename())
		if data.get("city", false):
			index[data.id]={"name":data.name,"season":data.get("season","ordinary"),"players":data.get("players",[2,3,4])}

static func preferred(path := PREFERENCE) -> String:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		var id = config.get_value("city", "id")
		if id is String and id in ACTIVE and read(id).get("city", false):
			return id
	return DEFAULT

static func remember(id: String, path := PREFERENCE) -> Error:
	var config := ConfigFile.new()
	config.set_value("city", "id", id)
	return config.save(path)

static func random_city(count: int, history: Array) -> String:
	var pool := []
	for id in available():
		if count in index[id].players:
			pool.append(id)
	# Даже при неполной установке остаётся хотя бы один кандидат.
	var recent := history.slice(-HISTORY_LIMIT)
	recent.reverse()
	for id in recent:
		if pool.size()<=1:
			break
		pool.erase(id)
	return pool.pick_random() if pool else ""

