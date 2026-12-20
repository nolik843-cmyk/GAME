extends "res://tests/realtime.gd"
const Save=preload("res://realtime/checkpoint.gd")

func run():
	var temp="user://patterns_%d"%OS.get_process_id()
	ui=load("res://realtime/Main.tscn").instantiate()
	ui.profile=ui.Profile.new(temp)
	root.add_child(ui)
	var s=ui.game
	var total=0
	for id in Maps.available():
		for count in [2,3,4]:
			var schemes=[]
			for pattern in 10:
				var label="%s %d/%d"%[id,count,pattern]
				s.start(id,2,2,[0,1,2].slice(0,count-1),{},[3,1,4,0],{"pattern":pattern})
				var coords=s.buildings.map(func(b):return b.pos)
				check(coords not in schemes,label+" уникальность")
				schemes.append(coords)
				var rects=[]
				var first=[]
				for b in s.buildings:
					var p=b.pos
					check(p.x>=60 and p.x<=1210 and p.y>=95 and p.y<=602 and ui.hit(p)==b.id,label+" доступность")
					var rect=Rect2(p-Vector2(55,98),Vector2(112,126))
					for other in rects:
						check(not rect.intersects(other),label+" пересечение")
					rects.append(rect)
					if b.base:
						check(b.power==10,label+" старт")
						for q in s.buildings:
							if q.owner!=4:
								continue
							var d=p.distance_to(q.pos)
							check(d>=132 and (q.sprite not in [3,4] or d>137.5),label+" радиус")
							if d==132:
								first.append(q.sprite)
				check(first.size()==count and first.count(first[0])==count,label+" первая цель")
				for k in [3,4,5]:
					check(s.buildings.any(func(b):return s.kind(b)==k),label+" состав")
				check(s.command(0,{"kind":"dispatch","sources":["start_0"],"target":"site_3"}),label+" приказ")
				for i in 12:
					s.tick(0.1)
				check(Save.save(s,id,temp+".save"),label+" запись")
				var slot=Save.restore(temp+".save")
				check(slot and slot.session.pattern==pattern and slot.session.sites==s.sites,label+" продолжение")
				total+=1
	# Сохранение до появления схем должно загрузить прежнюю геометрию.
	s.start("rail_yard",2,2,[0,1])
	check(Save.save(s,"rail_yard",temp+".save"),"Подготовка старого слота")
	var file=FileAccess.open(temp+".save",FileAccess.READ)
	var payload=file.get_var(false)
	file.close()
	payload[6]=5
	payload[9].erase("pattern")
	file=FileAccess.open(temp+".save",FileAccess.WRITE)
	file.store_var(payload)
	file.close()
	var old=Save.restore(temp+".save")
	check(old and old.session.pattern==-1 and old.session.sites==s.sites,"Сохранение версии 5")
	ui.map_id="rail_yard"
	var seen=[]
	for i in 30:
		if i%10==0:
			seen.clear()
		ui.profile=ui.Profile.new(temp)
		ui.prepare()
		check(ui.game.pattern not in seen,"Повтор в цикле")
		seen.append(ui.game.pattern)
	for path in [temp,temp+".save"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print(total," вариантов, проверок ",checks,", ошибок ",failures)
	quit(1 if failures else 0)
