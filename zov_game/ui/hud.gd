extends CanvasLayer

signal finish_requested
signal map_requested(id: String)
var picker := OptionButton.new()
var active_id := ""
var pending := ""
var confirm := ConfirmationDialog.new()
const Palette = preload("res://ui/palette.gd")
const NAMES = Palette.NAMES
const CRESTS_TEXTURE := preload("res://assets/faction_crests.webp")
var title_label: Label
var hint_label: Label
var stat_label: Label
var end_button: Button
var difficulty: OptionButton

func _ready() -> void:
	var panel := ColorRect.new()
	panel.color = Color("0a1118e8")
	panel.position = Vector2(0, 0)
	panel.size = Vector2(240, 720)
	add_child(panel)

	title_label = make_label("ЗОМБИ\nОБОРОТНИ\nВАМПИРЫ", Vector2(19, 22), Vector2(205, 70), 18, Color("d2e5c1"))
	add_child(title_label)
	var crests := TextureRect.new()
	crests.texture = CRESTS_TEXTURE
	crests.position = Vector2(17, 84)
	crests.size = Vector2(207, 32)
	crests.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crests.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(crests)
	stat_label = make_label("", Vector2(18, 122), Vector2(205, 170), 15, Color("ecf4f4"))
	add_child(stat_label)
	hint_label = make_label("Выбери объект на карте. Нейтральный можно захватить, чужой — атаковать.", Vector2(18, 478), Vector2(205, 98), 14, Color("b9c9ba"))
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint_label)

	var label := make_label("Сложность соперников", Vector2(18, 298), Vector2(205, 30), 14, Color("a6bba9"))
	add_child(label)
	difficulty = OptionButton.new()
	difficulty.position = Vector2(18, 330)
	difficulty.size = Vector2(205, 35)
	difficulty.add_item("Лёгкая")
	difficulty.add_item("Нормальная")
	difficulty.add_item("Сложная")
	difficulty.selected = 1
	add_child(difficulty)

	add_child(make_label("Карта города", Vector2(18,378), Vector2(205,26),14,Color("a6bba9")))
	picker.position = Vector2(18,405)
	picker.size = Vector2(205,36)
	add_child(picker)
	for season in ["ordinary", "winter"]:
		var maps := preload("res://maps/catalog.gd").available(season)
		if maps.is_empty():
			continue
		picker.add_separator("Зимние карты" if season == "winter" else "Обычные карты")
		for id in maps:
			picker.add_item(maps[id])
			picker.set_item_metadata(picker.item_count - 1, id)
	picker.item_selected.connect(_choose)
	confirm.title = "Смена карты"
	confirm.ok_button_text = "Начать заново"
	confirm.cancel_button_text = "Отмена"
	confirm.confirmed.connect(func(): map_requested.emit(pending))
	add_child(confirm)
	end_button = Button.new()
	end_button.text = "ЗАВЕРШИТЬ ХОД"
	end_button.position = Vector2(18, 620)
	end_button.size = Vector2(205, 48)
	end_button.pressed.connect(finish_requested.emit)
	add_child(end_button)


func make_label(text: String, pos: Vector2, size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func refresh(state, selected: String) -> void:
	var turn = state.turn
	var current_player = state.current_player
	var actions = state.actions
	var energy = state.energy
	stat_label.text = "ХОД %d\n%s\n\nОчки действий: %d\nЭнергия: %d\n\nПошаговый прототип\nCtrl+S — сохранить\nCtrl+L — загрузить" % [turn, NAMES[current_player], actions, energy]
	end_button.disabled = current_player != 0
	difficulty.disabled = current_player != 0
	picker.disabled = current_player != 0
	if not selected.is_empty():
		var b: Dictionary = state.buildings.items[selected]
		hint_label.text = "%s\nВладелец: %s\nГарнизон: %d\n\nКлик: %s" % [b.name, NAMES[b.owner], b.power, "усилить" if b.owner == 0 else "атаковать/захватить"]

func show_map(id: String) -> void:
	active_id = id
	picker.select(-1)
	for index in picker.item_count:
		if picker.get_item_metadata(index) == id:
			picker.select(index)
			break
	hint_label.text = "Выбери здание на карте. Нейтральные отмечены серым."

func _choose(index: int) -> void:
	pending = picker.get_item_metadata(index)
	var title := picker.get_item_text(index)
	show_map(active_id)
	if pending != active_id:
		confirm.dialog_text = "Начать матч на карте «%s»?\nНесохранённый прогресс будет потерян." % title
		confirm.popup_centered()
