extends Node2D

signal clicked(id: String)
const BuildingView = preload("res://buildings/view.gd")
const Palette = preload("res://ui/palette.gd")
const COLORS = Palette.COLORS
const NAMES = Palette.NAMES
const MAP_RECT = Palette.MAP_RECT
var state
var selected := ""
var city_view := preload("res://buildings/city_view.gd").new()
var hovered := ""
var background: Texture2D
var textures: Array[Texture2D] = []

func bind(session) -> void:
	state = session
	if not state.map.get("city", false) and textures.is_empty():
		textures = preload("res://buildings/atlas.gd").textures()
	hovered = ""
	background = load(state.map.background)
	queue_redraw()

func _draw() -> void:
	if state == null:
		return
	draw_rect(Rect2(240, 0, 1040, 720), Color("071016"))
	draw_texture_rect(background, MAP_RECT, false)
	draw_rect(MAP_RECT, Color("04111444"), true)
	draw_rect(MAP_RECT, Color("5c8b85"), false, 2)
	draw_top_hud()
	for id in state.buildings.items:
		if state.map.get("city", false):
			city_view.paint(self, state.buildings.items[id], id == hovered)
			continue
		BuildingView.paint(self, state.buildings.items[id], selected == id, textures[state.buildings.items[id].sprite])

func draw_top_hud() -> void:
	draw_rect(Rect2(247, 10, 1015, 58), Color("08141be8"), true)
	draw_rect(Rect2(247, 10, 1015, 58), Color("76998d"), false, 1)
	draw_string(ThemeDB.fallback_font, Vector2(270, 35), state.map.name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("e2d998"))
	draw_string(ThemeDB.fallback_font, Vector2(270, 56), "Локальный бой  •  Ход %d  •  Прототип" % state.turn, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("c1d4ca"))
	for i in 3:
		var x := 770.0 + i * 158.0
		draw_rect(Rect2(x, 18, 142, 40), Color("111d22ef"), true)
		draw_rect(Rect2(x, 18, 142, 40), COLORS[i], false, 2)
		draw_circle(Vector2(x + 18, 38), 8, COLORS[i])
		draw_string(ThemeDB.fallback_font, Vector2(x + 32, 35), NAMES[i].replace("Ты — ", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("e6ede8"))
		draw_string(ThemeDB.fallback_font, Vector2(x + 32, 51), "зданий: %d" % state.buildings.count_owned(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("9fb3ad"))

func _hit(point: Vector2) -> String:
	if state.map.get("city", false):
		return city_view.hit(state.buildings.items, point)
	return state.buildings.nearest(point)

func _input(event: InputEvent) -> void:
	if state != null and event is InputEventMouseMotion:
		var id := _hit(to_local(event.position))
		if hovered != id:
			hovered = id
			queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _hit(to_local(event.position))
		if not id.is_empty():
			clicked.emit(id)
