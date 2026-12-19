extends RefCounted

var items := {}

func _init(layout: Array) -> void:
	for building in layout:
		items[building.id] = building.duplicate(true)

func nearest(point: Vector2) -> String:
	var distance := 55.0
	var result := ""
	for id in items:
		var d := point.distance_to(items[id].pos)
		if d < distance:
			distance = d
			result = id
	return result

func count_owned(owner: int) -> int:
	var total := 0
	for b in items.values():
		if b.owner == owner:
			total += 1
	return total

func snapshot() -> Dictionary:
	var data := {}
	for id in items:
		data[id] = [items[id].owner, items[id].power]
	return data
