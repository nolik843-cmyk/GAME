extends RefCounted
const ITEMS=[["nature/berries", "Малина", 54], ["nature/bush", "Куст", 52], ["nature/dead_tree", "Сухое дерево", 108], ["nature/firs", "Ели", 102], ["nature/pine", "Сосна", 85], ["nature/rocks", "Валуны", 51], ["nature/slime", "Яд", 93], ["nature/water", "Водоём", 75], ["nature/weeds", "Трава", 30], ["street/barrier", "Шлагбаум", 42], ["street/bench", "Скамейка", 44], ["street/dumpster", "Контейнер", 42], ["street/fence", "Ограда", 83], ["street/lamp", "Фонарь", 38], ["street/lantern", "Светильник", 38], ["street/mesh", "Сетка", 70], ["street/parking_sign", "Парковка", 23], ["street/power_line", "Провода", 299], ["street/pylon", "Опора", 82], ["tiles/asphalt", "Асфальт", 256], ["tiles/crossing_ew", "Переезд 1", 256], ["tiles/crossing_ns", "Переезд 2", 256], ["tiles/grass", "Газон", 256], ["tiles/parking", "Стоянка 1", 256], ["tiles/parking_alt", "Стоянка 2", 256], ["tiles/rail_es", "Рельсы 1", 256], ["tiles/rail_ew", "Рельсы 2", 256], ["tiles/rail_ne", "Рельсы 3", 256], ["tiles/rail_ns", "Рельсы 4", 256], ["tiles/rail_nw", "Рельсы 5", 256], ["tiles/rail_sw", "Рельсы 6", 256], ["tiles/road_es", "Дорога 1", 256], ["tiles/road_esw", "Дорога 2", 256], ["tiles/road_ew", "Дорога 3", 256], ["tiles/road_ne", "Дорога 4", 256], ["tiles/road_nes", "Дорога 5", 256], ["tiles/road_nesw", "Перекрёсток", 256], ["tiles/road_new", "Дорога 6", 256], ["tiles/road_ns", "Дорога 7", 256], ["tiles/road_nsw", "Дорога 8", 256], ["tiles/road_nw", "Дорога 9", 256], ["tiles/road_sw", "Дорога 10", 256], ["wrecks/barrels", "Бочки", 43], ["wrecks/bones", "Кости", 33], ["wrecks/concrete", "Бетон", 55], ["wrecks/red_car", "Авто", 60], ["wrecks/sedan", "Седан", 60], ["wrecks/tires", "Покрышки", 31], ["wrecks/van", "Фургон", 64], ["wrecks/wall", "Стена", 76], ["wrecks/wreck", "Обломки", 68]]
const DB=preload("res://maps/library.gd")
const Formation=preload("res://maps/formation.gd")
var ui
var saved=[]
var draft={}
var undo=[]
var pick=0
var owner=4
var rank=0
var power=10
var bonus=false
var grid=false
var zoom=1.0
var pivot=Vector2(640,350)
var status=""
var testing=false
var library=false
var index=0
var label=LineEdit.new()
var file=FileDialog.new()
var ground=""
var mirror=false

func init(parent):
	ui=parent
	for item in DB.read():
		if valid(item): saved.append(item)
	label.position=Vector2(8,5)
	label.size=Vector2(223,38)
	label.max_length=22
	ui.add_child(label)
	label.hide()
	file.access=FileDialog.ACCESS_FILESYSTEM
	file.filters=PackedStringArray(["*.json ; Карты"])
	file.title="Карты"
	file.file_selected.connect(exchange)
	ui.add_child(file)

func exchange(path):
	if file.file_mode==FileDialog.FILE_MODE_OPEN_FILE:
		var f=FileAccess.open(path,FileAccess.READ)
		if f and f.get_length()<30000:
			var data=JSON.parse_string(f.get_as_text())
			if valid(data):
				load_draft(data)
				return
		status="Ошибка формата карты"
	else:
		var f=FileAccess.open(path,FileAccess.WRITE)
		if f: f.store_string(JSON.stringify(draft))
		status="Карта экспортирована" if f else "Ошибка записи"
	ui.queue_redraw()

func valid(a,n=0):
	if not a is Dictionary or not a.get("name") is String or a.name.length()>22 or not a.get("map") is String or a.map not in ui.Maps.ACTIVE: return false
	if not a.get("sites") is Array or not a.get("props") is Array or a.sites.size()>48 or a.props.size()>250: return false
	var seen=[]
	var bonuses=0
	var points=[]
	for rows in [a.sites,a.props]:
		var site=is_same(rows,a.sites)
		for r in rows:
			if not r is Array or r.size()!=(7 if site else 3): return false
			for i in r.size():
				if typeof(r[i]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(r[i]) or absf(r[i])>3000 or int(r[i])!=r[i]: return false
				r[i]=int(r[i])
			if r[0]<0 or r[0]>1280 or r[1]<0 or r[1]>720: return false
			if not site:
				if r[2] not in range(ITEMS.size()) or blocked(Vector2(r[0],r[1]),points,r[2]): return false
				continue
			var p=Vector2(r[0],r[1])
			if not Rect2(60,106,1161,500).has_point(p) or blocked(p,points): return false
			points.append(p)
			if r[2] not in range(6) or r[3] not in range(5) or r[4]<0 or r[4]>500 or r[5] not in range(4) or r[6] not in [0,1]: return false
			if r[3]<4:
				if r[6] or r[3] in seen or r[2]!=0: return false
				seen.append(r[3])
			elif r[5]!=0: return false
			bonuses+=r[6]
	seen.sort()
	return seen.size()>=2 and seen==range(seen.size()) and bonuses<=1 and (n==0 or seen.size()==n)

func blocked(p,points,item=-1):
	for q in points:
		if item<0:
			if abs(p.x-q.x)<120 and abs(p.y-q.y)<145: return true
		elif abs(p.x-q.x)<60+ITEMS[item][2]*0.5 and p.y>=q.y-100 and p.y<q.y+120: return true
	return false

func next_map(prev):
	var i=saved.find(prev)
	return saved[(i+1)%saved.size()].duplicate(true)

func open():
	if not draft: load_draft({"name":"Моя карта","map":ui.map_id if ui.map_id in ui.Maps.ACTIVE else "ring","sites":[],"props":[]})
	ui.screen="workshop"
	label.show()
	ui.buttons.clear()
	ui.queue_redraw()

func load_draft(data):
	draft=data.duplicate(true)
	label.text=draft.name
	undo.clear()
	zoom=1
	status=""
	library=false
	ui.queue_redraw()

func prop(r):
	var it=ITEMS[r[2]]
	var path="res://assets/environment/"+it[0]+".png"
	if not ui.textures.has(path):
		if ResourceLoader.exists(path): ui.textures[path]=load(path)
		else:
			var img=Image.new()
			img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://v3/"+it[0].get_file()+".bin"))
			ui.textures[path]=ImageTexture.create_from_image(img)
	var size=ui.textures[path].get_size()
	var h=it[2]*size.y/size.x
	ui.art(path,Vector2(r[0],r[1]-(0 if it[0].begins_with("tiles") else h/2)),h)

# A feathered patch of textured ground clears a footprint at maximum rank.
func terrain():
	var winter=ui.map_id.begins_with("winter")
	ground="user://ground_"+("snow" if winter else "earth")
	if ui.textures.has(ground): return
	var noise=FastNoiseLite.new()
	noise.frequency=0.075
	var img=Image.create(216,210,false,Image.FORMAT_RGBA8)
	for y in 210:
		for x in 216:
			var n=noise.get_noise_2d(x,y)
			var dx=x-108
			var dy=y-105
			var d=Vector2(dx,dy*0.94).length()
			var c=Color("94a9c7") if winter else Color("1d3036")
			var grit=noise.get_noise_2d(x*13,y*11)
			var v=1+n*0.11+grit*(0.1 if winter else 0.26)
			# Isometric courses of weathered paving beneath each building.
			var u=dx*0.5+dy-33
			var w=dx*0.5-dy+33
			var edge=absf(u)+absf(w)
			var mix=1-smoothstep(49,81,edge+n*19)
			var mortar=fposmod(u,11)<1 or fposmod(w+floorf(u/11)*6,13)<1
			var stone=Color("697e98") if winter else Color("3c4d55")
			stone*=0.56 if mortar else 0.95+0.18*sin(floorf(u/11)*9+floorf(w/13))
			c=c.lerp(stone,mix)
			c=Color(c.r*v,c.g*v,c.b*v,1-smoothstep(42,95,d+n*21+grit*6))
			img.set_pixel(x,y,c)
	ui.textures[ground]=ImageTexture.create_from_image(img)

func tiles():
	for r in ui.game.scenery: prop(r)
	if ground:
		for b in ui.game.buildings:
			var spare=ui.map_id in ["parking","rail_yard","ring","winter_circle","winter_rail","winter_lake"]
			var h=207 if ui.map_id=="winter_square" else (160 if spare else 185)
			ui.art(ground,b.pos-Vector2(0,30),h)

func action(k):
	draft.name=label.text.strip_edges().left(22)
	if not draft.name: draft.name="Моя карта"
	status=""
	match k:
		"exit":
			label.hide()
			ui.screen="menu"
		"bg":
			var ids=ui.Maps.ACTIVE
			draft.map=ids[(ids.find(draft.map)+1)%ids.size()]
		"owner":
			owner=(owner+1)%5
			if owner!=4:
				pick=0
				bonus=false
			else: rank=0
		"rank":
			if owner!=4: rank=(rank+1)%4
			else: bonus=not bonus
		"left","right":
			pick=posmod(pick+(-1 if k=="left" else 1),6+ITEMS.size())
			if pick!=0:
				owner=4
				rank=0
		"power": power=(power+5)%105
		"grid": grid=not grid
		"mirror": mirror=not mirror
		"undo":
			if undo: draft=undo.pop_back()
		"library":
			if saved:
				index=(index+1)%saved.size() if library else saved.size()-1
				load_draft(saved[index])
				library=true
				status="Версия %d из %d"%[index+1,saved.size()]
			else: status="Библиотека пуста"
		"save","test","export":
			if not valid(draft):
				status="Нужны старты 1, 2 по порядку, без перекрытий и максимум один бонус"
				return
			if k=="save":
				var next=saved+[draft.duplicate(true)]
				if DB.write(next):
					saved=next
					status="Сохранено • версия %d"%saved.size()
				else: status="Ошибка записи"
			elif k=="export":
				file.file_mode=FileDialog.FILE_MODE_SAVE_FILE
				file.current_file="map.json"
				file.popup_centered_ratio(0.7)
			else:
				label.hide()
				testing=true
				ui.map_id=draft.map
				var n=draft.sites.filter(func(b):return b[3]<4).size()
				ui.game.start(draft.map,ui.faction,ui.level,[1,2,0].slice(0,n-1),{},ui.teams,{"custom":draft.duplicate(true),"unlock":ui.profile.level()})
				terrain()
				ui.cancel()
				ui.countdown=3
				ui.screen="count"
		"import":
			file.file_mode=FileDialog.FILE_MODE_OPEN_FILE
			file.popup_centered_ratio(0.7)
	ui.queue_redraw()

func mouse(e):
	if e is InputEventMouseMotion: ui.pointer=e.position
	if file.visible or not e is InputEventMouseButton or not e.pressed: return
	for k in ui.buttons:
		if ui.buttons[k].has_point(e.position):
			action(k)
			return
	var p=(e.position-ui.CENTER)/zoom+pivot
	if e.button_index in [4,5]:
		zoom=clampf(zoom+(0.25 if e.button_index==4 else -0.25),1,2)
		pivot=ui.CENTER if zoom==1 else p
		return
	if e.position.y<50 or e.position.y>620: return
	label.release_focus()
	if grid: p=p.snapped(Vector2(16,16))
	p=p.round()
	status=""
	undo.append(draft.duplicate(true))
	undo=undo.slice(-60)
	library=false
	if e.button_index==2 or e.ctrl_pressed:
		for rows in [draft.sites,draft.props]:
			for r in rows:
				if p.distance_to(Vector2(r[0],r[1]-22))<51:
					if e.ctrl_pressed:
						pick=r[2]+(0 if r.size()==7 else 6)
						if r.size()==7:
							owner=r[3]; power=r[4]; rank=r[5]; bonus=bool(r[6])
					else: rows.erase(r)
					return
		return
	for a in ([p,Vector2(1280-p.x,p.y)] if mirror else [p]):
		var points=draft.sites.map(func(r):return Vector2(r[0],r[1]))
		if pick<6:
			if not Rect2(60,106,1161,500).has_point(a) or blocked(a,points) or draft.props.any(func(r):return blocked(Vector2(r[0],r[1]),[a],r[2])):
				status="Недостаточно места"
				continue
			var seat=owner
			if seat<4 and a!=p: seat=seat^1
			if seat!=4 and draft.sites.any(func(r):return r[3]==seat):
				status="У игрока уже есть старт"
				continue
			draft.sites.append([int(a.x),int(a.y),pick,seat,power,rank,int(bonus)])
		elif not blocked(a,points,pick-6):
			draft.props.append([int(a.x),int(a.y),pick-6])
		else: status="Пересечение со зданием"
func draw():
	if not ui.recording: ui.draw_set_transform(ui.CENTER-pivot*zoom,0,Vector2.ONE*zoom)
	ui.art(ui.backgrounds[draft.map],ui.CENTER,720,false,1,1280)
	if grid:
		for x in range(0,1280,32): ui.stroke(Vector2(x,0),Vector2(x,720),Color("ffffff40"),1)
		for y in range(0,720,32): ui.stroke(Vector2(0,y),Vector2(1280,y),Color("ffffff40"),1)
	for r in draft.props: prop(r)
	for b in draft.sites:
		var p=Vector2(b[0],b[1])
		if b[2] in [3,4]: ui.electric_field(p,ui.game.radius({"power":b[4],"base":false,"sprite":b[2]}),ui.GOLD,0)
		var tex="res://realtime/houses/%d_%d_%d.png"%[6 if b[3]<4 else b[2],0 if b[3]<4 else 3,b[5]]
		ui.art(tex,p-Vector2(0,30),78+b[5]*6)
		ui.say(("И%d  "%(b[3]+1) if b[3]<4 else "")+str(b[4])+(" ?" if b[6] else ""),p.x,p.y+18,18,ui.COLORS[b[3]])
	if not ui.recording: ui.draw_set_transform(Vector2.ZERO)
	if ui.pointer.y>50 and ui.pointer.y<620 and not file.visible:
		if pick<6:
			var sample="res://realtime/houses/%d_%d_%d.png"%[6 if owner<4 else pick,0 if owner<4 else 3,rank]
			ui.art(sample,ui.pointer-Vector2(0,30),77*zoom,false,0.65)
		else: prop([ui.pointer.x,ui.pointer.y,pick-6])
	ui.panel(Rect2(0,0,1280,49))
	ui.panel(Rect2(0,620,1280,100))
	ui.button("bg",ui.cities[draft.map],242,4,311,40)
	for i in 5: ui.button(["library","import","export","save","exit"][i],["Мои карты","Импорт","Экспорт","Сохранить","Выход"][i],563+143*i,4,137,40)
	ui.button("left","‹",6,627,46,38)
	ui.say(Formation.NAMES[pick] if pick<6 else ITEMS[pick-6][1],188,646,17,ui.GOLD)
	ui.button("right","›",324,627,46,38)
	var names=["Старт "+str(owner+1) if owner<4 else "Нейтрал","Бойцы "+str(power),"Ур. "+str(rank) if owner<4 else "Бонус "+ui.toggle(bonus),"Сетка","Зеркало","Отмена","Тест"]
	for i in 7: ui.button(["owner","power","rank","grid","mirror","undo","test"][i],names[i],380+i*128,627,123,38,(grid and i==3) or (mirror and i==4) or i==6)
	ui.say(status if status else "ЛКМ — поставить     ПКМ — удалить     Ctrl + клик — копировать     Колесо — масштаб     Старт выбирается кнопкой «Нейтрал»",640,691,16,ui.MINT)
