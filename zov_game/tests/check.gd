extends SceneTree

const Session = preload("res://match/session.gd")
const Store = preload("res://saves/store.gd")
const Bot = preload("res://ai/prototype_bot.gd")
const Local = preload("res://network/local.gd")
const Main = preload("res://Main.tscn")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game: Session = Session.start("night_city")
	check(game != null and game.buildings.items.size() == 8, "Карта")
	check(Session.start("../invalid") == null, "Путь к карте")
	check(game.buildings.nearest(Vector2(755,380)) == "hospital", "Выбор здания")
	var before := game.snapshot()
	var order := game.prepare_order(0, ["post", "chapel"], "tower")
	check(order.get("sources", []).size() == 2, "Групповая команда")
	check(game.prepare_order(0, ["post", "tower"], "block").is_empty(), "Чужой источник")
	check(game.prepare_order(0, ["post", "post"], "block").is_empty(), "Повтор источника")
	check(game.prepare_ability("acid_rain").id == "acid_rain", "Способность")
	check(game.prepare_ability("unknown").is_empty(), "Неизвестная способность")
	order.revision = 0
	check(not game.accept(0, order) and game.snapshot() == before, "Нет вымышленных правил")
	var endpoint := Local.new(0, game.accept)
	var cmd := {"kind": "site", "target": "hospital", "revision": 0}
	check(not game.accept(1, cmd), "Чужой ход")
	check(endpoint.send(JSON.parse_string(JSON.stringify(cmd))), "Передача через JSON")
	check(not endpoint.send(cmd), "Дубликат")
	check(game.buildings.items.hospital.owner == 0 and game.buildings.items.hospital.power == 9, "Захват")
	check(game.map.buildings[0].owner == 3, "Начальная раскладка не меняется")
	for i in [1, 2]:
		check(endpoint.send({"kind":"site", "target":"post", "revision":i}), "Усиление")
	check(not endpoint.send({"kind":"site", "target":"post", "revision":3}), "Лимит прототипа")
	var slot := "user://test_zov_%d.json" % OS.get_process_id()
	check(Store.write(game, slot) == OK and Store.write(game, slot) == OK, "Запись")
	var restored = Store.read(slot)
	check(restored != null and restored.snapshot() == game.snapshot(), "Загрузка")
	DirAccess.remove_absolute(slot)
	var broken := game.snapshot()
	broken.buildings.post = [99, -1]
	check(Session.restore(broken) == null, "Повреждённое сохранение")
	check(Session.restore({"version": 2}) == null, "Версия")
	for level in 3:
		var b := Bot.choose(1, level, game.buildings.snapshot())
		check(game.buildings.items[b].owner != 1, "Цель бота")
	var scene = Main.instantiate()
	scene.map_id = "night_city"
	root.add_child(scene)
	await process_frame
	check(scene.field.background.get_width() == 1672, "Фон")
	scene.field.clicked.emit("block")
	check(scene.session.buildings.items.block.power == 5, "Команда из интерфейса")
	scene.hud.end_button.pressed.emit()
	check(scene.hud.end_button.disabled, "Блокировка кнопки")
	await create_timer(1.2).timeout
	check(scene.session.turn == 2 and scene.session.revision == 4, "Два бота")
	check(not scene.hud.end_button.disabled, "Возврат управления")
	var copy = Session.restore(scene.session.snapshot())
	scene.session.changed.disconnect(scene._refresh)
	scene.session = copy
	scene._bind_session()
	scene.field.clicked.emit("post")
	check(scene.session.actions == 2 and scene.endpoints.size() == 3, "Повторная привязка")
	scene.queue_free()
	await process_frame
	print("Проверок: %d. Ошибок: %d" % [checks, failures])
	quit(1 if failures else 0)
