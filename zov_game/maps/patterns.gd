extends RefCounted

# Первая координата строки — высота. Отрицательный X задаёт старт
# и соседний нейтральный дом в направлении середины поля.
const NAMES = ["Кольцо","Песочные часы","Два берега","Крепость","Зигзаг",
	"Четыре острова","Проспект","Ромб","Три колонны","Арена","Заставы","Дозор","Крылья","Рубеж","Триада","Кварталы","Ворота","Разлом","Бастион","Каскад"]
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
		pool=range(NAMES.size())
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
		pool=range(NAMES.size())
		pool.shuffle()
	pool.erase(pattern)
	var last: Dictionary=profile.get_stat("map_patterns",{}).duplicate()
	last[map_id]=pattern
	if not profile.commit({"recent":recent,"pattern_pool":pool,"previous_pattern":pattern,"map_patterns":last}):
		push_warning("Не удалось сохранить историю карт и расстановок")

static func original(builder, city: Dictionary, count: int, pattern: int):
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

static var costs=JSON.parse_string(FileAccess.get_file_as_string("res://maps/clearance.json"))

static func cost(id,p):
	if not costs.has(id): return 0
	return costs[id][clampi(roundi((p.y-112)/16),0,31)][clampi(roundi((p.x-64)/16),0,73)]

# Pick clear ground for an entire group, preserving firing lanes.
static func fill(builder,city,count,pattern):
	var rng=RandomNumberGenerator.new()
	rng.seed=city.id.hash()+pattern*8371+count
	if city.id=="winter_square":
		plaza(builder,count,pattern,rng)
		return
	var kind=[0,1,5][pattern%3]
	var starts=[[0,0],[1,1],[0,1],[1,0]]
	if pattern%2: starts=[[1,0],[0,1],[1,1],[0,0]]
	if count==3: starts=[[0,0],[1,0],[2,1]]
	var fixed=[]
	for i in count:
		var corner=starts[i]
		var side=1 if corner[0]==0 else -1
		var origin=Vector2([94,1186,640][corner[0]],139 if corner[1]==0 else 564)
		var offset=Vector2(134*side,0)
		if corner[0]==2: offset=Vector2(-134,0)
		var best=INF
		var chosen=origin
		for k in 25:
			var p=origin+Vector2(rng.randi_range(-24,24),rng.randi_range(-22,26))
			var value=cost(city.id,p)+cost(city.id,p+offset)+rng.randf_range(0,20)
			if value<best:
				best=value
				chosen=p
		builder.place(chosen-builder.CENTER,0,i)
		builder.place(chosen+offset-builder.CENTER,kind)
		fixed.append(chosen)
		fixed.append(chosen+offset)
	var clusters=[]
	var lanes=[[445,835],[638],[450,830]]
	match pattern%5:
		1: lanes=[[640],[225,640,1055],[640]]
		2: lanes=[[455,825],[285,995],[640]]
		3: lanes=[[640],[290,990],[452,828]]
		4: lanes=[[640],[445,835],[640]]
	if count==3: lanes[2]=[235,1030]
	for row in 3:
		for x in lanes[row]:
			clusters.append(Vector2(x,[146,351,554][row]))
	var special=pattern%4
	var occupied=fixed.duplicate()
	for i in clusters.size():
		var tactic=(i+special)%4
		var gap=125 if tactic!=3 else 130
		var offsets=[Vector2.ZERO,Vector2(gap,0),Vector2(-gap,0)]
		var types=[3+(i+pattern)%2,2 if tactic in [1,2] else kind,5 if tactic==2 else rng.randi_range(0,1)]
		if tactic==1: offsets.pop_back()
		var best=INF
		var chosen=Vector2.ZERO
		for k in 56:
			var p=clusters[i]+Vector2(rng.randi_range(-41,41),rng.randi_range(-31,34))
			var value=rng.randf()*18
			for off in offsets:
				var pos=p+off
				if pos.x<68 or pos.x>1212 or occupied.any(func(a):return absf(a.x-pos.x)<122 and absf(a.y-pos.y)<151):
					value=INF
					break
				value+=cost(city.id,pos)
			if value<best:
				best=value
				chosen=p
		if chosen==Vector2.ZERO: continue
		for j in offsets.size():
			var pos=chosen+offsets[j]
			builder.place(pos-builder.CENTER,types[j])
			occupied.append(pos)
	# Outlying production and interception targets in vacant sectors.
	for point in [Vector2(118,352),Vector2(1162,352),Vector2(640,350),Vector2(220,560),Vector2(1060,560),Vector2(215,145),Vector2(1065,145),Vector2(394,351),Vector2(886,351)]:
		var p=point+Vector2(rng.randi_range(-32,32),rng.randi_range(-23,23))
		if occupied.any(func(a):return absf(a.x-p.x)<122 and absf(a.y-p.y)<151): continue
		builder.place(p-builder.CENTER,[0,1,2,5][rng.randi()%4])
		occupied.append(p)

# Keep the Christmas tree, roofs and stalls at the edge of the square exposed.
static func plaza(builder,count,pattern,rng):
	var starts=[Vector2(240,198),Vector2(1040,512),Vector2(1040,198),Vector2(240,512)]
	if pattern%2: starts.reverse()
	if count==3: starts=[Vector2(240,198),Vector2(1040,198),Vector2(1040,512)]
	var near=[0,1,5][pattern%3]
	for i in 4:
		if i>=count and (i>=starts.size() or pattern%3==0): continue
		var p=starts[i]+Vector2(rng.randi_range(-9,9),rng.randi_range(-3,3))
		builder.place(p-builder.CENTER,0 if i<count else 1,i if i<count else 4)
		builder.place(p-builder.CENTER+Vector2(128*signf(640-p.x),0),near)
	for y in [198,512]:
		var p=Vector2(640+rng.randi_range(-7,7),y)-builder.CENTER
		var types=[2,3 if y==198 else 4,5 if pattern%2 else 1]
		if pattern%4==0: types.reverse()
		for j in 3: builder.place(p+Vector2((j-1)*129,0),types[j])
	var dx=rng.randi_range(-18,18)
	var middle=[[1,4,0,2,5,3,1],[2,4,1,5,0],[1,0,2,3,5,1,2],[5,4,2,1,3,0]][pattern%4]
	for j in middle.size():
		var x=640+dx+(j-(middle.size()-1)*0.5)*133
		builder.place(Vector2(x,355)-builder.CENTER,middle[j])
