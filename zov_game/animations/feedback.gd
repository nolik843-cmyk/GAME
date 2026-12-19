extends Node

var _pulse: Tween

func emphasize(label: Label) -> void:
	if _pulse:
		_pulse.kill()
	label.modulate = Color("ffe6a3")
	_pulse = create_tween()
	_pulse.tween_property(label, "modulate", Color.WHITE, 0.3)
