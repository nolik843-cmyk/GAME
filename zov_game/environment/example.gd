extends Node2D

const Library = preload("res://environment/library.gd")
const ORIGIN := Vector2i(640, 360)
var library := Library.new()

func _ready() -> void:
	for i in range(-6, 7):
		for j in range(-6, 7):
			var cell := Vector2i(i, j)
			var pos := ORIGIN + Library.project(cell)
			if not Rect2i(-128, -64, 1536, 848).has_point(pos):
				continue
			library.place(self, "tiles/" + terrain(cell), pos)
	for item in [["house_small",473,224,116],["tower_question",280,431,119],["highrise",564,143,154],["house_large",559,697,131],["ruins_question",964,643,118],["tower_small",1230,238,108]]:
		var building := Sprite2D.new()
		building.texture = load("res://assets/neutral/" + item[0] + ".png")
		building.position = Vector2(item[1], item[2])
		building.offset.y = -240
		building.scale = Vector2.ONE * (item[3] / 512.0)
		add_child(building)
	var props := [
		["nature/pine", 1155, 526], ["nature/firs", 1205, 519], ["nature/bush", 1082, 506],
		["nature/berries", 270, 734], ["nature/pine", 315, 713], ["nature/dead_tree", 186, 725],
		["street/power_line", 820, 221], ["street/lamp", 610, 278],
		["street/lamp", 710, 466], ["street/lantern", 341, 385],
		["street/parking_sign", 1056, 410], ["street/bench", 409, 368],
		["street/dumpster", 1121, 359], ["street/barrier", 573, 432],
		["wrecks/sedan_reverse", 838, 381], ["wrecks/red_car_reverse", 902, 348],
		["wrecks/van_reverse", 1151, 638], ["wrecks/wreck_reverse", 477, 297],
		["wrecks/tires", 433, 286], ["wrecks/wall", 405, 151],
		["wrecks/barrels", 779, 227], ["nature/slime", 831, 207],
		["wrecks/concrete", 455, 132], ["wrecks/bones", 468, 388],
		["nature/dead_tree", 185, 322], ["nature/dead_tree", 1087, 303],
		["nature/dead_tree", 762, 649], ["nature/rocks", 273, 325],
		["nature/water", 361, 322], ["nature/bush", 922, 511],
		["nature/berries", 832, 542], ["nature/rocks", 655, 556],
		["nature/berries", 491, 163], ["nature/weeds", 423, 380],
		["nature/slime", 198, 416], ["nature/bush", 711, 202],
		["street/mesh_reverse", 188, 468], ["street/mesh_reverse", 243, 496],
		["street/fence", 461, 623], ["street/fence", 526, 590],
		["street/fence", 591, 557], ["street/lantern", 639, 532]
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 419
	for center in [Vector2i(89,277), Vector2i(92,430), Vector2i(768,48),
			Vector2i(1152,223), Vector2i(1098,48), Vector2i(527,728), Vector2i(866,709)]:
		for n in 10:
			var p: Vector2i = center + Vector2i(rng.randi_range(-100,100), rng.randi_range(-68,68))
			var c := p - ORIGIN
			if Rect2i(455,575,235,240).has_point(p) or Rect2i(1155,115,180,180).has_point(p) or Rect2i(880,560,175,200).has_point(p):
				continue
			if absi(c.x + 2*c.y) < 155 or absi(c.x - 2*c.y) < 116 or absi(c.x+2*c.y+768)<125:
				continue
			props.append([["nature/pine","nature/firs","nature/bush","nature/berries"][rng.randi_range(0,3)],p.x,p.y])
	props.sort_custom(func(a,b): return a[2] < b[2])
	for prop in props:
		library.place(self, prop[0], Vector2i(prop[1], prop[2]))

func terrain(cell: Vector2i) -> String:
	if cell == Vector2i.ZERO:
		return "road_nesw"
	if cell.x == -3:
		return "crossing_ew" if cell.y == 0 else "rail_ns"
	if cell.x == 0:
		return "road_ns"
	if cell.y == 0:
		return "road_ew"
	if cell.x in [1,2] and cell.y in [-2,-1]:
		return "parking" if cell.y == -1 else "asphalt"
	return "grass"
