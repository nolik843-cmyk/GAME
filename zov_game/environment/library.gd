extends RefCounted

const ROOT := "res://assets/environment/"
const TILE := Vector2i(256, 128)
var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "catalog.json"))

static func project(cell: Vector2i) -> Vector2i:
	return Vector2i((cell.x - cell.y) * 128, (cell.x + cell.y) * 64)

func texture(id: String) -> Texture2D:
	if not entries.has(id):
		return null
	return load(ROOT + id + ".png") as Texture2D

# Terrain uses its centre, upright props use their bottom centre.
func place(parent: Node2D, id: String, point: Vector2i, width := 0) -> Sprite2D:
	var art := texture(id)
	if art == null:
		push_error("Неизвестный объект окружения " + id)
		return null
	var sprite := Sprite2D.new()
	sprite.name = id.get_file()
	sprite.texture = art
	sprite.position = point
	if id.begins_with("tiles/"):
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		sprite.offset.y = -art.get_height() / 2.0
		var scale_x := float(width if width > 0 else entries[id].width) / art.get_width()
		sprite.scale = Vector2.ONE * scale_x
	parent.add_child(sprite, true)
	return sprite
