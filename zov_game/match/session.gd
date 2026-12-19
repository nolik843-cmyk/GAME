extends RefCounted

signal changed
const Maps = preload("res://maps/catalog.gd")
const Registry = preload("res://buildings/registry.gd")
const Orders = preload("res://troops/orders.gd")
const Abilities = preload("res://abilities/catalog.gd")
const Rules = preload("res://match/prototype_rules.gd")

var map: Dictionary
var buildings: Registry
var current_player := 0
var turn := 1
var actions := 3
var energy := 8
var difficulty := 1
var revision := 0

static func start(map_id: String):
	var layout := Maps.read(map_id)
	if layout.is_empty():
		return null
	var session = new()
	session.map = layout
	session.buildings = Registry.new(layout.buildings)
	return session

func prepare_order(actor: int, sources: Array, target: String) -> Dictionary:
	return Orders.prepare(actor, sources, target, buildings.items)

func prepare_ability(id: String) -> Dictionary:
	return Abilities.prepare(id)

# Local authoritative endpoint. A future host must authenticate actor separately.
func accept(actor: int, command: Dictionary) -> bool:
	if actor != current_player or command.get("revision") != revision:
		return false
	var target = command.get("target", "")
	match command.get("kind"):
		"site":
			if not buildings.items.has(target):
				return false
			if actor == 0:
				if actions <= 0:
					return false
				actions -= 1
				energy += 1
			elif buildings.items[target].owner == actor:
				return false
			Rules.apply(buildings.items[target], actor, difficulty)
			if actor != 0:
				_advance()
		"end":
			if actor != 0 or not command.get("difficulty") in [0, 1, 2]:
				return false
			difficulty = int(command.difficulty)
			current_player = 1
		"pass":
			if actor == 0 or buildings.count_owned(actor) != buildings.items.size():
				return false
			_advance()
		_:
			return false
	revision += 1
	changed.emit()
	return true

func _advance() -> void:
	current_player = (current_player + 1) % 3
	if current_player == 0:
		turn += 1
		actions = 3
		energy += 2

func snapshot() -> Dictionary:
	return {"version": 1, "map": map.id, "turn": turn, "actions": actions,
		"energy": energy, "difficulty": difficulty, "player": current_player,
		"revision": revision, "buildings": buildings.snapshot()}

static func valid_number(value, minimum: int, maximum: int = 2147483647) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and int(value) == value

static func restore(data: Dictionary):
	if data.get("version") != 1 or not data.get("map") is String:
		return null
	if not valid_number(data.get("turn"), 1) or not valid_number(data.get("actions"), 0, 3):
		return null
	if not valid_number(data.get("difficulty"), 0, 2) or not valid_number(data.get("player"), 0, 2):
		return null
	if not valid_number(data.get("energy"), 0) or not valid_number(data.get("revision"), 0):
		return null
	var session = start(data.map)
	if session == null or not data.get("buildings") is Dictionary:
		return null
	if data.buildings.size() != session.buildings.items.size():
		return null
	for id in session.buildings.items:
		var pair = data.buildings.get(id)
		if not pair is Array or pair.size() != 2:
			return null
		if not valid_number(pair[0], 0, 3) or not valid_number(pair[1], 0):
			return null
		session.buildings.items[id].owner = int(pair[0])
		session.buildings.items[id].power = int(pair[1])
	session.turn = int(data.turn)
	session.actions = int(data.actions)
	session.energy = int(data.energy)
	session.difficulty = int(data.difficulty)
	session.current_player = int(data.player)
	session.revision = int(data.revision)
	return session
