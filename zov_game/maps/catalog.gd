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
	return data
