extends SceneTree

const Main = preload("res://Main.tscn")
const Store = preload("res://saves/store.gd")
const Maps = preload("res://maps/catalog.gd")
const Palette = preload("res://ui/palette.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var cfg := "user://city_test_%s.cfg" % OS.get_process_id()
	var slot := cfg + ".json"
	var main = Main.instantiate()
	main.preference_path = cfg
	root.add_child(main)
	await process_frame
	check(main.map_id == "rail_yard", "Начальная карта")
	var maps := Maps.available()
	print(maps)
	var winter := Maps.available("winter")
	var starts := []
	for id in ["parking", "ring", "rail_yard", "winter_circle", "winter_rail", "winter_lake"]:
		check(winter.has(id) == id.begins_with("winter_"), "Сезон " + id)
		if not maps.has(id):
			check(false, "Нет карты " + id)
			continue
		var hud = main.hud
		for i in hud.picker.item_count:
			if hud.picker.get_item_metadata(i) == id:
				hud.picker.item_selected.emit(i)
		check(hud.confirm.visible and main.map_id != id, "Запрос смены карты")
		hud.confirm.hide()
		hud.confirm.confirmed.emit()
		check(main.map_id == id and Maps.preferred(cfg) == id, "Запоминание " + id)
		var game = main.session
		var field = main.field
		if winter.has(id):
			var positions := []
			for actor in 3:
				positions.append(game.buildings.items["start_%d" % actor].pos)
			check(not starts.has(positions), "Отдельные старты " + id)
			starts.append(positions)
			check(game.buildings.count_owned(3) > 0, "Нейтральные здания " + id)
			check(hud.picker.get_item_metadata(hud.picker.selected) == id, "Выбор в меню " + id)
		check(game.revision == 0 and field.background.resource_path == game.map.background, "Смена фона")
		for actor in 3:
			check(game.buildings.count_owned(actor) == 1, "Старт " + str(actor))
		for b in game.buildings.items.values():
			check(Palette.MAP_RECT.encloses(field.city_view.bounds(b)), b.id)
			check(field._hit(b.pos - Vector2(0, 20)) == b.id, "Выбор " + id + b.id)
		if "--preview" in OS.get_cmdline_user_args():
			preview(field)
		var target = game.buildings.items.site_3
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		event.position = target.pos
		field._unhandled_input(event)
		check(target.owner == 0 and game.actions == 2, "Захват " + id)
		check(Store.write(game, slot) == OK, "Сохранение")
		var restored = Store.read(slot)
		check(restored != null and restored.snapshot() == game.snapshot(), "Загрузка " + id)
		var restart = Main.instantiate()
		restart.preference_path = cfg
		root.add_child(restart)
		check(restart.session.map.id == id and restart.session.actions == 3, "Новый запуск")
		restart.free()
		print(game.map.name, " — зданий ",game.buildings.items.size())
	Maps.remember("missing",cfg)
	check(Maps.preferred(cfg) == Maps.DEFAULT, "Резервная карта")
	DirAccess.remove_absolute(cfg)
	DirAccess.remove_absolute(slot)
	main.free()
	print("Ошибок: ", failures)
	quit(1 if failures else 0)

func preview(field) -> void:
	var img: Image = field.background.get_image().duplicate()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(1523,927,Image.INTERPOLATE_LANCZOS)
	for site in field.state.buildings.items.values():
		var tile: Image = field.city_view.texture(site).get_image().duplicate()
		var rect: Rect2 = field.city_view.bounds(site)
		var pos := Vector2i(((rect.position - Palette.MAP_RECT.position) * 1.5).round())
		var size := Vector2i((rect.size * 1.5).round())
		tile.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		img.blend_rect(tile, Rect2i(Vector2i.ZERO, size), pos)
	check(img.save_webp("user://%s.webp" % field.state.map.id,true,0.93)==OK, "Превью")
