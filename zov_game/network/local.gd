extends "res://network/transport.gd"

var _actor: int
var _receiver: Callable

func _init(actor: int, receiver: Callable) -> void:
	_actor = actor
	_receiver = receiver

func send(command: Dictionary) -> bool:
	return _receiver.call(_actor, command.duplicate(true))
