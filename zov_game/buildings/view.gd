extends RefCounted

const COLORS = preload("res://ui/palette.gd").COLORS

static func paint(canvas: Node2D, b: Dictionary, selected: bool, texture: Texture2D) -> void:
	var p: Vector2 = b.pos
	var c: Color = COLORS[b.owner]
	var selected_color := Color("f5df7b") if selected else c
	var sprite_rect := Rect2(p.x - 66, p.y - 108, 132, 132)
	canvas.draw_circle(p + Vector2(0, 25), 43.0 if selected else 36.0, Color(selected_color, 0.23))
	canvas.draw_arc(p + Vector2(0, 25), 38.0, 0, TAU, 32, selected_color, 2.5)
	canvas.draw_texture_rect(texture, sprite_rect, false)
	# Ownership flag is intentionally separate from the art, so a building can change owner in battle.
	canvas.draw_line(p + Vector2(34,-36), p + Vector2(34,-72), Color("e4e7d9"), 2)
	canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(35,-72),p+Vector2(58,-63),p+Vector2(35,-54)]), c)
	canvas.draw_string(ThemeDB.fallback_font, p + Vector2(-10, 50), str(b.power), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("f5efd1"))
	canvas.draw_string(ThemeDB.fallback_font, p + Vector2(-76, 70), b.name, HORIZONTAL_ALIGNMENT_CENTER, 152, 12, Color("f0f0dc"))

