extends Node2D

const COLORS := [Color("57d68d"), Color("e65655"), Color("b060dc"), Color("8495aa")]
const NAMES := ["Ты — Оборотни", "Бот: Зомби", "Бот: Вампиры", "Нейтральные"]
const MAP_RECT := Rect2(247, 82, 1015, 618)
const MAP_TEXTURE := preload("res://assets/night_city_map.png")
const CRESTS_TEXTURE := preload("res://assets/faction_crests.png")
const BUILDINGS_TEXTURE := preload("res://assets/buildings_sheet.png")

var current_player := 0
var turn := 1
var actions := 3
var energy := 8
var selected := -1
var buildings := [
	{"name":"Главный госпиталь", "pos":Vector2(755,285), "owner":3, "power":12, "value":4, "sprite":0},
	{"name":"Жилой квартал", "pos":Vector2(505,275), "owner":1, "power":8, "value":2, "sprite":1},
	{"name":"Дом у леса", "pos":Vector2(410,455), "owner":2, "power":9, "value":3, "sprite":2},
	{"name":"Укреплённый пост", "pos":Vector2(1030,245), "owner":0, "power":10, "value":3, "sprite":3},
	{"name":"Северная вышка", "pos":Vector2(580,390), "owner":3, "power":6, "value":2, "sprite":4},
	{"name":"Кладбищенская часовня", "pos":Vector2(1050,525), "owner":0, "power":11, "value":4, "sprite":5},
	{"name":"Старый рынок", "pos":Vector2(760,535), "owner":3, "power":5, "value":2, "sprite":6},
	{"name":"Нейтральные руины", "pos":Vector2(945,415), "owner":3, "power":4, "value":1, "sprite":7},
]

var title_label: Label
var hint_label: Label
var stat_label: Label
var end_button: Button
var difficulty: OptionButton

func _ready() -> void:
	create_interface()
	queue_redraw()

func create_interface() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := ColorRect.new()
	panel.color = Color("0a1118e8")
	panel.position = Vector2(0, 0)
	panel.size = Vector2(240, 720)
	canvas.add_child(panel)

	title_label = make_label("ЗОМБИ\nОБОРОТНИ\nВАМПИРЫ", Vector2(19, 22), Vector2(205, 70), 18, Color("d2e5c1"))
	canvas.add_child(title_label)
	var crests := TextureRect.new()
	crests.texture = CRESTS_TEXTURE
	crests.position = Vector2(17, 84)
	crests.size = Vector2(207, 32)
	crests.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crests.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	canvas.add_child(crests)
	stat_label = make_label("", Vector2(18, 122), Vector2(205, 150), 15, Color("ecf4f4"))
	canvas.add_child(stat_label)
	hint_label = make_label("Выбери объект на карте. Нейтральный можно захватить, чужой — атаковать.", Vector2(18, 478), Vector2(205, 98), 14, Color("b9c9ba"))
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	canvas.add_child(hint_label)

	var label := make_label("Сложность соперников", Vector2(18, 298), Vector2(205, 30), 14, Color("a6bba9"))
	canvas.add_child(label)
	difficulty = OptionButton.new()
	difficulty.position = Vector2(18, 330)
	difficulty.size = Vector2(205, 35)
	difficulty.add_item("Лёгкая")
	difficulty.add_item("Нормальная")
	difficulty.add_item("Сложная")
	difficulty.selected = 1
	canvas.add_child(difficulty)

	end_button = Button.new()
	end_button.text = "ЗАВЕРШИТЬ ХОД"
	end_button.position = Vector2(18, 620)
	end_button.size = Vector2(205, 48)
	end_button.pressed.connect(end_turn)
	canvas.add_child(end_button)
	update_ui()

func make_label(text: String, pos: Vector2, size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func update_ui() -> void:
	stat_label.text = "ХОД %d\n%s\n\nОчки действий: %d\nЭнергия: %d\n\nЦель: удерживай ключевые точки и уничтожай базы соперников." % [turn, NAMES[current_player], actions, energy]
	end_button.disabled = current_player != 0
	if selected >= 0:
		var b: Dictionary = buildings[selected]
		hint_label.text = "%s\nВладелец: %s\nГарнизон: %d\n\nКлик: %s" % [b.name, NAMES[b.owner], b.power, "усилить" if b.owner == 0 else "атаковать/захватить"]

func _draw() -> void:
	draw_rect(Rect2(240, 0, 1040, 720), Color("071016"))
	draw_texture_rect(MAP_TEXTURE, MAP_RECT, false)
	draw_rect(MAP_RECT, Color("04111444"), true)
	draw_rect(MAP_RECT, Color("5c8b85"), false, 2)
	draw_top_hud()
	for i in buildings.size():
		draw_building(i)

func draw_top_hud() -> void:
	draw_rect(Rect2(247, 10, 1015, 58), Color("08141be8"), true)
	draw_rect(Rect2(247, 10, 1015, 58), Color("76998d"), false, 1)
	draw_string(ThemeDB.fallback_font, Vector2(270, 35), "НОЧНОЙ ГОРОД", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("e2d998"))
	draw_string(ThemeDB.fallback_font, Vector2(270, 56), "Локальный бой  •  Ход %d  •  Захвати район или уничтожь штаб" % turn, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("c1d4ca"))
	for i in 3:
		var x := 770.0 + i * 158.0
		draw_rect(Rect2(x, 18, 142, 40), Color("111d22ef"), true)
		draw_rect(Rect2(x, 18, 142, 40), COLORS[i], false, 2)
		draw_circle(Vector2(x + 18, 38), 8, COLORS[i])
		draw_string(ThemeDB.fallback_font, Vector2(x + 32, 35), NAMES[i].replace("Ты — ", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("e6ede8"))
		draw_string(ThemeDB.fallback_font, Vector2(x + 32, 51), "база %d" % (11 + i * 2), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("9fb3ad"))

func draw_building(index: int) -> void:
	var b: Dictionary = buildings[index]
	var p: Vector2 = b.pos
	var c: Color = COLORS[b.owner]
	var selected_color := Color("f5df7b") if selected == index else c
	var sheet_size := BUILDINGS_TEXTURE.get_size()
	var cell_size := Vector2(sheet_size.x / 4.0, sheet_size.y / 2.0)
	var sprite_index: int = b.sprite
	var source := Rect2(Vector2((sprite_index % 4) * cell_size.x, int(sprite_index / 4) * cell_size.y), cell_size)
	var sprite_rect := Rect2(p.x - 66, p.y - 108, 132, 132)
	draw_circle(p + Vector2(0, 25), 43.0 if selected == index else 36.0, Color(selected_color, 0.23))
	draw_arc(p + Vector2(0, 25), 38.0, 0, TAU, 32, selected_color, 2.5)
	draw_texture_rect_region(BUILDINGS_TEXTURE, sprite_rect, source)
	# Ownership flag is intentionally separate from the art, so a building can change owner in battle.
	draw_line(p + Vector2(34,-36), p + Vector2(34,-72), Color("e4e7d9"), 2)
	draw_colored_polygon(PackedVector2Array([p+Vector2(35,-72),p+Vector2(58,-63),p+Vector2(35,-54)]), c)
	draw_string(ThemeDB.fallback_font, p + Vector2(-10, 50), str(b.power), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("f5efd1"))
	draw_string(ThemeDB.fallback_font, p + Vector2(-58, 70), b.name, HORIZONTAL_ALIGNMENT_CENTER, 116, 12, Color("f0f0dc"))

func _unhandled_input(event: InputEvent) -> void:
	if current_player != 0 or actions <= 0:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var closest := find_building(event.position)
		if closest >= 0:
			selected = closest
			perform_action(closest)

func find_building(point: Vector2) -> int:
	var best := -1
	var dist := 55.0
	for i in buildings.size():
		var d := point.distance_to(buildings[i].pos)
		if d < dist:
			dist = d
			best = i
	return best

func perform_action(index: int) -> void:
	var b: Dictionary = buildings[index]
	if b.owner == 0:
		b.power += 2
		hint_label.text = "%s усилен. Гарнизон +2." % b.name
	elif b.owner == 3:
		b.owner = 0
		b.power = max(2, b.power - 3)
		hint_label.text = "Точка «%s» захвачена!" % b.name
	else:
		b.power -= 3
		if b.power <= 0:
			b.owner = 0
			b.power = 2
			hint_label.text = "«%s» отбита у соперника!" % b.name
		else:
			hint_label.text = "Атака по «%s»: гарнизон ослаблен." % b.name
	buildings[index] = b
	actions -= 1
	energy += 1
	update_ui()
	queue_redraw()

func end_turn() -> void:
	if current_player != 0:
		return
	current_player = 1
	update_ui()
	await get_tree().create_timer(0.45).timeout
	bot_turn(1)
	await get_tree().create_timer(0.45).timeout
	bot_turn(2)
	current_player = 0
	turn += 1
	actions = 3
	energy += 2
	hint_label.text = "Твой ход. Используй 3 действия разумно."
	update_ui()
	queue_redraw()

func bot_turn(bot: int) -> void:
	current_player = bot
	var candidates: Array[int] = []
	for i in buildings.size():
		if buildings[i].owner != bot:
			candidates.append(i)
	if candidates.is_empty():
		return
	var target: int
	if difficulty.selected == 0:
		target = candidates.pick_random()
	else:
		candidates.sort_custom(func(a, b): return buildings[a].power < buildings[b].power)
		target = candidates[0] if difficulty.selected == 1 else candidates.back()
	var b: Dictionary = buildings[target]
	b.power -= 2 if difficulty.selected < 2 else 3
	if b.power <= 0:
		b.owner = bot
		b.power = 2 + difficulty.selected
	buildings[target] = b
	hint_label.text = "%s делает ход: цель «%s»." % [NAMES[bot], b.name]
	queue_redraw()
