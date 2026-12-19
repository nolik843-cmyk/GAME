extends Node2D

const COLORS := [Color("57d68d"), Color("e65655"), Color("b060dc"), Color("8495aa")]
const NAMES := ["Ты — Оборотни", "Бот: Зомби", "Бот: Вампиры", "Нейтральные"]
const MAP_RECT := Rect2(260, 115, 970, 530)

var current_player := 0
var turn := 1
var actions := 3
var energy := 8
var selected := -1
var buildings := [
	{"name":"Северная вышка", "pos":Vector2(500,205), "owner":3, "power":6, "value":2},
	{"name":"Склад у шоссе", "pos":Vector2(700,190), "owner":1, "power":8, "value":2},
	{"name":"Центральный госпиталь", "pos":Vector2(745,345), "owner":3, "power":12, "value":4},
	{"name":"Рынок", "pos":Vector2(495,375), "owner":2, "power":9, "value":3},
	{"name":"Кладбище", "pos":Vector2(915,405), "owner":0, "power":10, "value":3},
	{"name":"Старый вокзал", "pos":Vector2(650,515), "owner":3, "power":5, "value":2},
	{"name":"Южная база", "pos":Vector2(1030,555), "owner":1, "power":11, "value":4},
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
	panel.color = Color("101a24")
	panel.position = Vector2(0, 0)
	panel.size = Vector2(240, 720)
	canvas.add_child(panel)

	title_label = make_label("ЗОМБИ. ОБОРОТНИ. ВАМПИРЫ.", Vector2(18, 24), Vector2(210, 55), 18, Color("b9e9de"))
	canvas.add_child(title_label)
	stat_label = make_label("", Vector2(18, 100), Vector2(205, 160), 17, Color("ecf4f4"))
	canvas.add_child(stat_label)
	hint_label = make_label("Выбери объект на карте. Нейтральный можно захватить, чужой — атаковать.", Vector2(18, 500), Vector2(205, 90), 14, Color("9fb7c0"))
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	canvas.add_child(hint_label)

	var label := make_label("Сложность ботов", Vector2(18, 280), Vector2(205, 30), 14, Color("9fb7c0"))
	canvas.add_child(label)
	difficulty = OptionButton.new()
	difficulty.position = Vector2(18, 312)
	difficulty.size = Vector2(205, 35)
	difficulty.add_item("Лёгкая")
	difficulty.add_item("Нормальная")
	difficulty.add_item("Сложная")
	difficulty.selected = 1
	canvas.add_child(difficulty)

	end_button = Button.new()
	end_button.text = "ЗАВЕРШИТЬ ХОД"
	end_button.position = Vector2(18, 610)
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
	draw_rect(Rect2(240, 0, 1040, 720), Color("0a171e"))
	draw_rect(MAP_RECT, Color("17392f"), true)
	# Grid and roads make the isometric strategy field readable without external art.
	for x in range(int(MAP_RECT.position.x), int(MAP_RECT.end.x), 50):
		draw_line(Vector2(x, MAP_RECT.position.y), Vector2(x, MAP_RECT.end.y), Color("2c5a50"), 1)
	for y in range(int(MAP_RECT.position.y), int(MAP_RECT.end.y), 50):
		draw_line(Vector2(MAP_RECT.position.x, y), Vector2(MAP_RECT.end.x, y), Color("2c5a50"), 1)
	draw_line(Vector2(290,180), Vector2(1200,570), Color("435d62"), 28)
	draw_line(Vector2(400,590), Vector2(1080,150), Color("435d62"), 28)
	draw_line(Vector2(290,180), Vector2(1200,570), Color("809094"), 2)
	draw_line(Vector2(400,590), Vector2(1080,150), Color("809094"), 2)
	for i in buildings.size():
		draw_building(i)
	# Header over the map
	draw_string(ThemeDB.fallback_font, Vector2(278, 55), "ЛОКАЛЬНЫЙ БОЙ  •  КАРТА: НОЧНОЙ ГОРОД", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("d4efeb"))
	draw_string(ThemeDB.fallback_font, Vector2(278, 84), "Зелёный — ты; красный и фиолетовый — боты. Нажми на объект, чтобы выполнить действие.", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("8db4b3"))

func draw_building(index: int) -> void:
	var b: Dictionary = buildings[index]
	var p: Vector2 = b.pos
	var c: Color = COLORS[b.owner]
	var selected_color := Color("f5df7b") if selected == index else c
	draw_circle(p, 32.0 if selected == index else 27.0, Color(selected_color, 0.18))
	draw_circle(p, 21, Color("1b2630"))
	draw_rect(Rect2(p.x-16,p.y-11,32,22), c.darkened(0.35), true)
	draw_rect(Rect2(p.x-13,p.y-17,26,10), c, true)
	draw_rect(Rect2(p.x-7,p.y-6,6,13), Color("d7e4d8"), true)
	draw_string(ThemeDB.fallback_font, p + Vector2(-9, 39), str(b.power), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	draw_string(ThemeDB.fallback_font, p + Vector2(-46, 59), b.name, HORIZONTAL_ALIGNMENT_CENTER, 92, 12, Color("d6e5e4"))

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
