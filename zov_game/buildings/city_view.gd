extends RefCounted

const COLORS = preload("res://ui/palette.gd").COLORS
const NEUTRAL := ["house_small", "house_large", "highrise", "tower_small", "tower_question", "ruins_question"]
const WIDTH := [87, 90, 90, 76, 84, 89]
var sprites := {}
var masks := {}

func texture(site: Dictionary) -> Texture2D:
	var path := "res://assets/city/team_%d.png" % site.owner
	if site.owner == 3:
		path = "res://assets/neutral/%s.png" % NEUTRAL[site.sprite]
	if not sprites.has(path):
		sprites[path] = load(path)
		var mask := BitMap.new()
		mask.create_from_image_alpha(sprites[path].get_image(), 0.25)
		masks[path] = mask
	return sprites[path]

func bounds(site: Dictionary) -> Rect2:
	var size: int = WIDTH[site.sprite] if site.owner == 3 else 82
	return Rect2(site.pos - Vector2(size / 2.0, size - 4), Vector2(size, size))

func hit(items: Dictionary, point: Vector2) -> String:
	for id in items:
		var site: Dictionary = items[id]
		var rect := bounds(site)
		if rect.has_point(point):
			var image := texture(site).get_size()
			var pixel := (point - rect.position) / rect.size * image
			if masks[texture(site).resource_path].get_bit(int(pixel.x), int(pixel.y)):
				return id
		if point.distance_to(site.pos) <= 16:
			return id
	return ""

func paint(canvas: Node2D, site: Dictionary, hovered: bool) -> void:
	var p: Vector2 = site.pos
	var color: Color = COLORS[site.owner]
	if hovered:
		var ring := PackedVector2Array()
		for i in 97:
			var angle := TAU * i / 96.0
			var radius := 0.84 if i % 4 == 1 else 1.0
			ring.append(p + Vector2(0,-14) + Vector2(48*cos(angle),21*sin(angle))*radius)
		canvas.draw_polyline(ring, Color("a9aaac") if site.owner == 3 else color, 3.0, true)
	canvas.draw_texture_rect(texture(site), bounds(site), false)
	var tag := Rect2(p + Vector2(-13,-6), Vector2(26,21))
	canvas.draw_rect(tag, Color("252833") if site.owner == 3 else color.darkened(0.65))
	canvas.draw_rect(tag, color, false, 1.0)
	canvas.draw_string(ThemeDB.fallback_font, p + Vector2(-13,10), str(site.power),
		HORIZONTAL_ALIGNMENT_CENTER, 26, 15, Color.WHITE if site.owner == 3 else color.lightened(0.35))
