extends "res://tests/realtime.gd"

const Save = preload("res://realtime/checkpoint.gd")
var slot := "user://stage10_%d.save"%OS.get_process_id()

func launch(s, site, target):
	return s.command(site.owner,{"kind":"dispatch","sources":[site.id],"target":target.id})

func squad(owner, count, goal, offset, air=false, rank=0):
	return {"owner":owner,"power":count,"target":goal.id,"pos":goal.pos+offset,"origin":goal.pos+offset*3,"rank":rank,"air":air}

func test_siege():
	var s=Session.new()
	s.start("rail_yard",2,2,[0,1,2])
	for b in s.buildings:
		b.bonus=0
		for owner in [4,1,2,3]:
			b.owner=owner
			var defense := 1.0 if owner==4 else float(s.stats(owner).defense)
			var fortified: bool=s.kind(b) in [3,4]
			if fortified:
				defense*=1.38
			check(is_equal_approx(s.strength(b,"defense"),defense),"Защита "+b.id)
			if not fortified:
				continue
			for air in [false,true]:
				var need := floori(25*defense/(0.7 if air else 1.0))+1
				if owner==4:
					check(need==(50 if air else 35),"Порог захвата")
				for amount in [need-1,need]:
					b.owner=owner
					b.power=25
					s.arrive(squad(0,amount,b,Vector2.ZERO,air))
					check(b.owner==(0 if amount==need else owner),"Штурм "+b.id+" отрядом "+str(amount))

func test_range():
	var s=Session.new()
	s.start("rail_yard",2,2,[0,1],{},[0,1,4],{"legacy":true})
	for key in ["site_7","site_9"]:
		var tower=s.sites[key]
		for owner in [4,0,1,2]:
			tower.owner=owner
			for rank in 4:
				tower.rank=rank
				for count in [0,25,50,100,200,491]:
					tower.power=count
					var r := 1.25*(50.0+0.6*mini(count,100))
					check(is_equal_approx(s.radius(tower),r),"Радиус "+key)
					for axis in [Vector2.RIGHT,Vector2.DOWN*0.5]:
						var q=squad((owner+1)%3,40,tower,axis*(r+1))
						s.squads=[q]
						tower.reload=0.0
						s.defend(tower,0.01)
						check(tower.reload==0.0,"Вне зоны "+key)
						q.pos=tower.pos+axis*r
						s.defend(tower,0.01)
						check(tower.reload>0.0,"На границе "+key)

func run():
	test_range()
	test_siege()
	var s=Session.new()
	for id in Maps.available():
		for n in 10:
			s.start(id,n%3,2)
			var prizes=s.buildings.filter(func(b):return b.bonus!=0)
			check(prizes.size()<=1 and prizes.all(func(b):return b.owner==4 and b.bonus>=10 and b.bonus<=30),"Один бонус")
	s.start("rail_yard",2,2,[0,1],{},[0,1,4],{"legacy":true})
	s.bots=false
	for b in s.buildings:
		b.bonus=0
	var house=s.sites.site_3
	house.bonus=18
	var full=house.initial
	s.arrive(squad(0,full-1,house,Vector2.ZERO))
	check(house.power==1 and house.owner==4 and house.bonus==18,"Бонус ждёт захвата")
	var q=squad(0,50,house,Vector2(100,0))
	s.squads=[q]
	s.advance(house,1.5)
	check(house.power==2,"Дальний приказ не блокирует")
	q.pos=house.pos+Vector2(20,0)
	s.advance(house,3)
	check(house.power==2,"Вблизи восстановление остановлено")
	s.squads=[]
	s.advance(house,100)
	check(house.power==full,"Предел восстановления")
	s.arrive(squad(0,full,house,Vector2.ZERO))
	check(house.owner==4 and house.power==0 and house.bonus==18,"Равенство оставляет защитника")
	check(Save.save(s,"rail_yard",slot),"Сохранение приза")
	s=Save.restore(slot).session
	house=s.sites.site_3
	s.arrive(squad(0,25,house,Vector2.ZERO))
	check(house.owner==0 and house.power==43 and house.bonus==0,"Награда первому")
	house.power=0
	s.arrive(squad(1,10,house,Vector2.ZERO))
	check(house.power==10 and house.bonus==0,"Повторный захват")
	for key in ["site_7","site_9"]:
		var tower=s.sites[key]
		tower.owner=0
		tower.power=16
		s.squads.clear()
		for value in [12,3,0]:
			check(launch(s,tower,house)==(value>0) and (not value or s.squads.back().power==value),"75% с округлением")
		check(tower.power==1,"Последний остаётся")
		for air in [true,false]:
			for rank in 4:
				tower.power=0
				tower.rank=rank
				tower.reload=0.0
				q=squad(1,30,tower,Vector2(35,0),air)
				var other=squad(2,30,tower,Vector2(38,0))
				s.squads=[q,other]
				s.advance(tower,0.01)
				if key=="site_7":
					check(q.power==30 and is_equal_approx(tower.reload,[2.0,1.8,1.6,1.4][rank]),"Время камня")
					s.resolve_stones(0.1)
					check(Save.save(s,"rail_yard",slot),"Сохранение снаряда")
					var restored=Save.restore(slot).session
					restored.resolve_stones(0.11)
					check(restored.squads[0].power==20-5*rank,"Продолжение полёта")
					s.resolve_stones(0.11)
				var damage=([10,15,20,25] if key=="site_7" else [5,10,10,15])[rank]
				check(q.power==30-damage and other.power==30,"Одна цель")
				s.advance(tower,0.1)
				check(q.power==30-damage and tower.power==0,"Ограничение частоты")
	var ruins=s.sites.site_6
	ruins.owner=0
	ruins.rank=3
	ruins.power=22
	house.owner=0
	house.power=0
	s.squads.clear()
	launch(s,ruins,house)
	q=s.squads.pop_back()
	check(q.air and s.speed(q)==168 and is_equal_approx(s.strength(q,"attack"),0.805),"Крылья и бонус атаки")
	s.arrive(q)
	launch(s,house,ruins)
	q=s.squads.pop_back()
	check(not q.air and q.rank==0 and s.speed(q)==105,"Новый тип и сила")
	s.arrive(q)
	launch(s,ruins,house)
	check(s.squads.back().air,"Снова летит")
	for race in 3:
		s.start("rail_yard",race,2,[race])
		s.bots=false
		check(s.stats(0).speed==[120,85,105][race] and s.stats(0).attack==[1.15,0.9,1.0][race] and s.stats(0).defense==[0.95,1.1,1.05][race],"Фракция")
		for air in 2:
			for rank in 4:
				var sprite=load("res://realtime/units/%d_%d_%d.png"%[air,race,rank])
				check(sprite.get_image().get_pixel(0,0).a==0.0,"Прозрачный персонаж")
		var a=squad(0,10,s.sites.start_1,Vector2.ZERO)
		var b=squad(1,10,s.sites.start_0,Vector2.ZERO)
		s.duel(a,b,"attack")
		check(a.power==0 and b.power==0,"Равные армии")
		s.sites.start_0.owner=1
		s.squads=[squad(0,40,s.sites.start_1,Vector2(50,0))]
		s.tick(0.01)
		check(not s.result,"Игра продолжается без дома")
		s.squads.clear()
		s.tick(0.01)
		check(s.result=="Поражение","Нет домов и войск")
	ui=load("res://realtime/Main.tscn").instantiate()
	root.add_child(ui)
	ui.map_id="rail_yard"
	ui.rivals=[1,2]
	ui.faction=0
	ui.teams=[3,0,4]
	for i in 3:
		ui.COLORS[i]=ui.PALETTE[ui.teams[i]]
	ui.prepare(true)
	ui.screen="battle"
	s=ui.game
	s.bots=false
	for b in s.buildings:
		b.bonus=0
	s.sites.site_5.bonus=15
	var stone=s.sites.site_7
	stone.owner=0
	stone.rank=2
	stone.power=95
	s.sites.site_9.power=90
	s.sites.site_6.owner=1
	s.sites.site_10.owner=1
	s.sites.site_13.owner=2
	s.sites.site_13.rank=3
	s.sites.start_0.rank=2
	s.squads=[squad(2,27,stone,Vector2(84,4),true,3),squad(1,18,s.sites.site_9,Vector2(-74,7),false,2),squad(0,23,s.sites.site_10,Vector2(8,106),true,2),squad(1,34,s.sites.site_3,Vector2(-96,85),true,1),squad(0,13,s.sites.site_8,Vector2(86,92),false,3)]
	s.tick(0.01)
	s.tick(0.085)
	capture("stage10")
	ui.queue_redraw()
	await process_frame
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	print("Этапы 6–10, проверок ",checks,", ошибок ",failures)
	quit(1 if failures else 0)
