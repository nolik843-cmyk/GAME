extends "res://tests/realtime.gd"

const Save=preload("res://realtime/checkpoint.gd")

func run():
	var slot := "user://rotation_%s.save"%OS.get_process_id()
	var catalog := Maps.available()
	check(catalog.size()==30,"Количество карт")
	for season in ["ordinary","winter"]:
		check(Maps.available(season).size()==15,"Сезон "+season)
	var art := []
	var shapes := {}
	for id in catalog:
		var city := Maps.read(id)
		check(city.background not in art,"Фон "+id)
		art.append(city.background)
		for count in [2,3,4]:
			var s=Session.new()
			s.start(id,0,2,[1,2,0].slice(0,count-1))
			if city.has("layouts"):
				var rows: Array=city.layouts[str(count)]
				var key := str(rows.map(func(row):return row.slice(0,2)))
				check(not shapes.has(key),"Повтор схемы "+id)
				shapes[key]=true
				check(rows.size()>=12 and rows.size()<=32,"Размер "+id)
				for start in count:
					var b=s.sites["start_%d"%start]
					var closest=INF
					for q in s.buildings:
						if not q.base:
							var distance=b.pos.distance_to(q.pos)
							if q.sprite in [3,4]:
								check(distance>137.5,"Ратуша у старта "+id)
							closest=minf(closest,distance)
					check(absf(closest-b.pos.distance_to(s.buildings[count+start].pos))<0.01,"Первый захват "+id)
					check(s.buildings[count+start].sprite==s.buildings[count].sprite,"Равный тип "+id)
			check(s.command(0,{"kind":"dispatch","sources":["start_0"],"target":"site_3"}),"Приказ "+id)
			s.tick(0.1)
			check(Save.save(s,id,slot),"Сохранение "+id)
			var loaded=Save.restore(slot)
			check(not loaded.is_empty() and loaded.id==id and loaded.session.sites==s.sites and loaded.session.squads==s.squads,"Загрузка "+id)
	check(shapes.size()==72,"72 новые схемы")
	var previous := ["rail_yard","parking"]
	for i in 300:
		var next := Maps.random_city(2+i%3,previous)
		check(next in catalog and next not in previous.slice(-10),"Повтор карты")
		previous.append(next)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	print("Ротация и сохранения, проверок ",checks,", ошибок ",failures)
	quit(1 if failures else 0)
