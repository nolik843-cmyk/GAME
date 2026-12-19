extends Node2D

const Session = preload("res://match/session.gd")
const Local = preload("res://network/local.gd")
const Bot = preload("res://ai/prototype_bot.gd")
const Store = preload("res://saves/store.gd")

const Maps = preload("res://maps/catalog.gd")
@export var map_id := ""
var preference_path := Maps.PREFERENCE
@onready var field = $Field
@onready var hud = $Hud
@onready var feedback = $Feedback
var session: Session
var endpoints: Array[Local] = []

func _ready() -> void:
	var resume := false
	if map_id.is_empty():
		map_id = Maps.preferred(preference_path)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			map_id = arg.trim_prefix("--map=")
		if arg == "--resume":
			resume = true
	session = Store.read() if resume else Session.start(map_id)
	if session == null:
		hud.hint_label.text = "Не удалось загрузить сохранение." if resume else "Не удалось загрузить карту."
		hud.end_button.disabled = true
		hud.picker.disabled = true
		field.set_process_unhandled_input(false)
		return
	field.clicked.connect(_select)
	hud.finish_requested.connect(_finish)
	hud.map_requested.connect(_switch_map)
	_bind_session()

func _bind_session() -> void:
	endpoints.clear()
	map_id = session.map.id
	hud.show_map(map_id)
	field.selected = ""
	for actor in 3:
		endpoints.append(Local.new(actor, session.accept))
	session.changed.connect(_refresh)
	hud.difficulty.selected = session.difficulty
	field.bind(session)
	_refresh()
	if session.current_player != 0:
		_run_bots()

func _refresh() -> void:
	hud.refresh(session, field.selected)
	field.queue_redraw()

func _select(id: String) -> void:
	if hud.confirm.visible:
		return
	if endpoints[0].send({"kind": "site", "target": id, "revision": session.revision}):
		field.selected = id
		_refresh()
		feedback.emphasize(hud.hint_label)

func _finish() -> void:
	if endpoints[0].send({"kind": "end", "difficulty": hud.difficulty.selected, "revision": session.revision}):
		_run_bots()

func _run_bots() -> void:
	while session.current_player != 0:
		await get_tree().create_timer(0.45).timeout
		var actor := session.current_player
		var target := Bot.choose(actor, session.difficulty, session.buildings.snapshot())
		var kind := "pass" if target.is_empty() else "site"
		if not endpoints[actor].send({"kind": kind, "target": target, "revision": session.revision}):
			push_error("Команда бота отклонена")
			return

func _unhandled_key_input(event: InputEvent) -> void:
	if session == null or hud.confirm.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.ctrl_pressed and event.keycode == KEY_S:
		session.difficulty = hud.difficulty.selected
		var error := Store.write(session)
		hud.hint_label.text = "Матч сохранён." if error == OK else "Не удалось сохранить матч."
		get_viewport().set_input_as_handled()
	elif event.ctrl_pressed and event.keycode == KEY_L and session.current_player == 0:
		var restored = Store.read()
		if restored == null:
			hud.hint_label.text = "Нет подходящего сохранения."
			return
		session.changed.disconnect(_refresh)
		session = restored
		_bind_session()
		hud.hint_label.text = "Матч загружен."
		get_viewport().set_input_as_handled()

func _switch_map(id: String) -> void:
	if session.current_player != 0 or id == session.map.id:
		return
	var next: Session = Session.start(id)
	if next == null:
		hud.hint_label.text = "Не удалось открыть карту."
		return
	next.difficulty = hud.difficulty.selected
	session.changed.disconnect(_refresh)
	session = next
	_bind_session()
	if Maps.remember(id, preference_path) != OK:
		hud.hint_label.text = "Не удалось запомнить карту."
