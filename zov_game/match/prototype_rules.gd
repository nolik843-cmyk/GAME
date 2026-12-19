extends RefCounted

# Compatibility with the initial prototype only. Not a real-time combat formula.
static func apply(b: Dictionary, actor: int, difficulty: int) -> void:
	if actor == 0 and b.owner == 0:
		b.power += 2
	elif actor == 0 and b.owner == 3:
		b.owner = 0
		b.power = maxi(2, b.power - 3)
	else:
		b.power -= 3 if actor == 0 or difficulty == 2 else 2
		if b.power <= 0:
			b.owner = actor
			b.power = 2 if actor == 0 else 2 + difficulty
