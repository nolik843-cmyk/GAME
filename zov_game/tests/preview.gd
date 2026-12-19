extends SceneTree

# Offline layout proof. Uses source images because the dummy renderer has no framebuffer.
const Maps = preload("res://maps/catalog.gd")
const Atlas = preload("res://buildings/atlas.gd")

func _initialize() -> void:
	var layout := Maps.read("night_city")
	var background := load(layout.background).get_image() as Image
	var sheet := Atlas.SHEET.get_image()
	background.convert(Image.FORMAT_RGBA8)
	background.resize(1015, 618, Image.INTERPOLATE_LANCZOS)
	for site in layout.buildings:
		var tile := Atlas.extract(sheet, site.sprite)
		var origin := Vector2i(site.pos) - Vector2i(247, 82) - Vector2i(66, 108)
		background.blend_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), origin)
	quit(background.save_webp("user://layout.webp", true, 0.93))
