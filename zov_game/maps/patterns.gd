extends RefCounted

# Первая координата строки — высота. Отрицательный X задаёт старт
# и соседний нейтральный дом в направлении середины поля.
const NAMES = ["Кольцо","Песочные часы","Два берега","Крепость","Зигзаг",
	"Четыре острова","Проспект","Ромб","Три колонны","Арена"]
const ROWS = [
	[[111,390,555,725,890],[251,-97,-1183],[445,-97,-1183],[585,390,555,725,890]],
	[[108,-108,455,825,-1172],[262,393,545,735,887],[434,508,772],[588,-108,455,825,-1172]],
	[[112,-102,405,875,-1178],[271,158,330,950,1122],[430,158,330,950,1122],[584,-102,405,875,-1178]],
	[[103,430,640,850],[256,-90,414,564,716,866,-1190],[440,-90,414,564,716,866,-1190],[593,430,640,850]],
	[[105,-95,402,567,-928],[267,543,705,870,1040,1190],[429,90,240,410,575,737],[591,-352,713,878,-1185]],
	[[101,-160,-1120],[235,275,437,843,1005],[461,275,437,843,1005],[595,-160,-1120]],
	[[121,-282,640,-998],[348,85,224,363,502,640,778,917,1056,1195],[575,-282,640,-998]],
	[[100,490,640,790],[250,-215,516,764,-1065],[446,-90,407,640,873,-1190],[596,490,640,790]],
	[[109,-114,640,-1166],[270,180,504,640,776,1100],[426,180,504,640,776,1100],[587,-114,640,-1166]],
	[[98,-91,405,565,715,875,-1189],[224,322,958],[350,87,242,400,560,720,880,1038,1193],[476,322,958],[602,-91,405,565,715,875,-1189]]
]

static func choose(profile, map_id: String) -> int:
	var pool: Array=profile.get_stat("pattern_pool",[]).duplicate()
	var last: Dictionary=profile.get_stat("map_patterns",{})
	if pool.is_empty():
		pool=range(ROWS.size())
		pool.shuffle()
	var previous: int=profile.get_stat("previous_pattern",-1)
	var prior: int=last.get(map_id,-1)
	for value in pool:
		if value!=previous and value!=prior:
			return value
	return pool[0]

static func remember(profile, map_id: String, pattern: int, recent: Array):
	var pool: Array=profile.get_stat("pattern_pool",[]).duplicate()
	if pool.is_empty():
		pool=range(ROWS.size())
		pool.shuffle()
	pool.erase(pattern)
	var last: Dictionary=profile.get_stat("map_patterns",{}).duplicate()
	last[map_id]=pattern
	if not profile.commit({"recent":recent,"pattern_pool":pool,"previous_pattern":pattern,"map_patterns":last}):
		push_warning("Не удалось сохранить историю карт и расстановок")

static func fill(builder, city: Dictionary, count: int, pattern: int):
	var corners := []
	var points := []
	var seed_value: int=city.id.hash()
	var rows: Array=ROWS[pattern]
	for i in rows.size():
		var row: Array=rows[i]
		var dx := float((seed_value>>(3*i))%31)-15.0
		for x in row.slice(1):
			var p: Vector2 = Vector2(absi(x)+dx,row[0])-builder.CENTER
			if x<0:
				corners.append(p)
			else:
				points.append(p)
	# Первые два старта — на противоположных концах диагонали.
	var order := [0,3,1,2] if seed_value%2==0 else [1,2,0,3]
	var near_kind: int=[0,1,5][(seed_value+pattern)%3]
	for i in 4:
		var p: Vector2=corners[order[i]]
		builder.place(p,0 if i<count else 1,i if i<count else 4)
		builder.place(p+Vector2(-signf(p.x)*132,0),near_kind)
	# Состав зависит от карты, а ратуши не простреливают старт.
	var types := [0,1,2,5,0,1]
	if city.has("layouts"):
		types.clear()
		for row in city.layouts[str(count)].slice(count):
			types.append(int(row[2]))
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value+pattern*97+count
	var priorities := [3,4,5,2]
	var towers := 0
	points.sort_custom(func(a,b):return a.length_squared()<b.length_squared())
	for p in points:
		var k: int=types[rng.randi_range(0,types.size()-1)]
		if not priorities.is_empty():
			k=priorities.pop_front()
		if k in [3,4]:
			if towers>=maxi(3,rows.size()) or corners.any(func(q):return p.distance_to(q)<=138):
				k=1
			else:
				towers+=1
		builder.place(p,k)
