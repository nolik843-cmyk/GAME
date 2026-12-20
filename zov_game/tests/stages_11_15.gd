extends "res://tests/realtime.gd"

const Save=preload("res://realtime/checkpoint.gd")
const AI=preload("res://realtime/opponent.gd")
const Profile=preload("res://realtime/profile.gd")
var tmp="user://v15_%d"%OS.get_process_id()

func use(s,id,point,building="",actor=0):
	return s.command(actor,{"kind":"ability","id":id,"pos":point,"target":building})

func match_for(race=1, options={"unlock":8}):
	var s=Session.new()
	s.start("rail_yard",race,4,[0,1,2],{},[3,1,2,4],options)
	s.bots=false
	s.actors[0].energy=1000.0
	return s

func verify_maps():
	for id in Maps.available():
		for count in [2,3,4]:
			var s=Session.new()
			s.start(id,1,2,[0,1,2].slice(0,count-1))
			var borders=[]
			var nearest=[]
			for b in s.buildings:
				var pos=b.pos
				check(pos.y<=602 and pos.y>=95 and pos.x>=60 and pos.x<=1210,"Границы "+id+str(pos))
				var rect=Rect2(pos-Vector2(55,98),Vector2(112,126))
				for other in borders:
					check(not rect.intersects(other),"Пересечение "+id+str([count,pos,other]))
				borders.append(rect)
				if b.base:
					check(b.power==10 and b.owner<count,"Старт")
					var gap=INF
					for site in s.buildings:
						if site.owner==4:
							gap=minf(gap,site.pos.distance_to(b.pos))
							if s.kind(site) in [3,4]:
								check(site.pos.distance_to(b.pos)>110,"Защита старта")
					nearest.append(gap)
			check(nearest.size()==count and nearest.max()-nearest.min()<0.01,"Равная дистанция")
			for k in [3,4,5]:
				check(s.buildings.any(func(b):return s.kind(b)==k),"Оба оружия и руины")

func verify_spells():
	for race in 3:
		for level in [1,3,5,8]:
			var g=match_for(race,{"unlock":level})
			var unlocked=g.rules.rituals.keys().filter(func(k):return g.Magic.allowed(g,0,k))
			check(unlocked.size()==[1,3,5,8].find(level)+1,"Порог профиля")
			if level>=3:
				check(["call","acid_rain","bloodlust"][race] in unlocked,"Уникальный доп")
	var s=match_for()
	var b=s.sites.start_1
	b.power=51
	var enemy={"power":65,"owner":1,"target":b.id,"pos":b.pos}
	var ally={"power":50,"owner":0,"target":b.id,"pos":b.pos}
	s.squads=[enemy,ally]
	check(use(s,"acid_rain",b.pos) and b.power==26,"Полгарнизона один раз")
	check(not use(s,"acid_rain",b.pos) and s.actors[0].spent==300,"Нет повтора")
	s.Magic.advance(s,2.0)
	check(enemy.power==57 and ally.power==50 and b.power==26,"Два тика без дружественного урона")
	check(Save.save(s,"rail_yard",tmp),"Сохранение")
	var restored=Save.restore(tmp)
	check(restored.has("session"),"Загрузка")
	s=restored.session
	s.Magic.advance(s,3.0)
	check(s.squads[0].power==45 and s.sites.start_1.power==26 and s.effects.is_empty(),"Пять тиков")
	check(not use(s,"acid_rain",b.pos) and use(s,"vesuvius",b.pos),"История применений")
	check(s.squads[0].power==5 and s.sites.start_1.power==13 and s.actors[0].killed==98 and s.actors[1].lost==98,"Урон Везувия и потери")
	check(s.actors[0].energy==298,"Энергия за убийства")
	s=match_for(0)
	var home=s.sites.start_0
	check(not use(s,"call",home.pos,"start_1") and s.actors[0].energy==1000,"Недопустимая цель")
	check(use(s,"call",home.pos,home.id) and home.power==35,"Пополнение")
	var rate=s.rate(home)
	check(use(s,"rage",home.pos) and is_equal_approx(s.rate(home),2*rate),"Ярость")
	s.Magic.advance(s,10.0)
	check(is_equal_approx(s.rate(home),rate),"Окончание ярости")
	s=match_for(2)
	check(use(s,"bloodlust",home.pos) and is_equal_approx(s.strength(s.sites.start_0,"attack"),1.3),"Атака вампиров")
	var v=s.speed(enemy)
	check(use(s,"locusts",enemy.pos) and is_equal_approx(s.speed(enemy),v/2),"Замедление")
	s.Magic.advance(s,8.0)
	check(s.speed(enemy)==v and s.strength(s.sites.start_0,"attack")==1.0,"Истечение эффектов")
	s=match_for(1,{"spells":false})
	check(not use(s,"locusts",home.pos),"Отключено")
	for pace in [0.5,1.0,1.5,2.0]:
		s=match_for(0,{"pace":pace})
		s.tick(0.1)
		check(is_equal_approx(s.elapsed,0.1*pace) and is_equal_approx(s.actors[3].energy,100+0.5*pace),"Темп")
		check(s.command(3,{"kind":"dispatch","sources":["start_3"],"target":"start_1"}),"Четвёртый участник")
	for difficulty in [0,2,3,4]:
		s=match_for()
		s.difficulty=difficulty
		s.actors[3].energy=1000.0
		AI.use_magic(s,3,[],false)
		check(s.actors[3].used.is_empty()==(difficulty==0),"Допы бота")
	s=match_for()
	s.sites.start_3.owner=0
	s.tick(0.01)
	check(s.actors[3].place==4 and not s.result,"Четвёртое место")
	s.sites.start_0.owner=1
	s.sites.start_3.owner=1
	s.tick(0.01)
	check(s.actors[0].place==3 and not s.result,"Наблюдение")
	s.sites.start_2.owner=1
	s.tick(0.01)
	check(s.result=="Поражение" and s.actors[1].place==1 and s.actors[2].place==2,"Итоговые места")

func run():
	seed(185)
	verify_maps()
	verify_spells()
	ui=load("res://realtime/Main.tscn").instantiate()
	ui.profile=Profile.new(tmp+".cfg")
	ui.profile.update("xp",700)
	ui.rivals=[1,2,0]
	ui.faction=1
	ui.level=3
	root.add_child(ui)
	ui.action("color_3")
	ui.map_id="rail_yard"
	capture("menu15")
	var history=[]
	for i in 24:
		ui.profile=Profile.new(tmp+".cfg")
		ui.action("prep")
		check(not ui.map_id in history.slice(-10),"История карт")
		history.append(ui.map_id)
		ui.action("start")
		check(ui.game.actors.size()==4 and ui.game.unlock==8,"Четыре игрока")
		for c in ui.teams:
			check(ui.teams.count(c)==1,"Уникальный цвет")
	ui.action("prep")
	ui.map_id="rail_yard"
	ui.rivals=[0,2,1]
	ui.teams=[3,0,4,2]
	for i in 4:
		ui.COLORS[i]=ui.PALETTE[ui.teams[i]]
	ui.action("pace_2")
	capture("prep15")
	ui.action("start")
	ui.screen="battle"
	var s=ui.game
	s.bots=false
	s.actors[0].energy=840.0
	for site in s.buildings:
		site.bonus=0
		if site.owner!=4:
			site.power=46
			site.rank=2
	s.sites.site_3.bonus=15
	ui.recording=true
	ui.render()
	ui.recording=false
	click(ui.buttons.acid_rain.get_center(),true)
	check(ui.ritual=="acid_rain","Выбор на панели")
	var right=InputEventMouseButton.new()
	right.button_index=MOUSE_BUTTON_RIGHT
	right.pressed=true
	ui._input(right)
	check(not ui.ritual and s.actors[0].energy==840,"Отмена ПКМ")
	ui.action("acid_rain")
	ui.pointer=s.sites.start_2.pos
	capture("battle15")
	click(ui.pointer,true)
	check(s.actors[0].spent==300 and s.actors[0].used==["acid_rain"],"Подтверждение ЛКМ")
	s.bots=true
	for step in 16000:
		s.tick(0.05)
		if s.result:
			break
	check(not s.result.is_empty(),"Полная партия с тремя ботами")
	ui.receipt=ui.profile.finish(s)
	ui.screen="result"
	capture("results15")
	for path in [tmp,tmp+".cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Этапы 11–15, проверок ",checks,", ошибок ",failures)
	quit(1 if failures else 0)
