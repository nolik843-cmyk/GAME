extends "res://tests/realtime.gd"

const Profile = preload("res://realtime/profile.gd")
const Save = preload("res://realtime/checkpoint.gd")
var tmp := "user://stage16_%d"%OS.get_process_id()
var cfg := tmp+".cfg"
var slot := tmp+".save"

func compare(a,b):
	check(a.match_id==b.match_id and a.elapsed==b.elapsed and a.result==b.result,"Идентификатор и время")
	check(a.actors==b.actors and a.modifiers==b.modifiers,"Участники, статистика, усиления")
	check(a.sites==b.sites,"Оружие, гарнизоны, бонус, прирост, модернизация")
	check(a.squads==b.squads,"Передвижение и снаряды")
	check(a.effects==b.effects and a.opened==b.opened,"Допы и их таймеры")
	check(a.bots==b.bots and a.ai_random.state==b.ai_random.state,"Состояние ИИ")
	check(a.pace==b.pace and a.spells==b.spells and a.unlock==b.unlock,"Правила партии")

func run():
	var legacy := ConfigFile.new()
	var original := {"name":"Саша","xp":740,"rating":1654,"wins":8,"games":13,"coins":52,"gems":6,
		"skill_attack":2,"skill_defense":1,"skill_growth":3,"skill_speed":4,
		"faction":2,"color":5,"level5":1,"quality":1,"music":25,"sounds":50,"paths":false,
		"recent":["ring","winter_lake"],"rivals":[0,1,2]}
	for key in original:
		legacy.set_value("profile",key,original[key])
	legacy.set_value("completed","battle_existing",true)
	legacy.save(cfg)
	var p:=Profile.new(cfg)
	check(p.level()==8 and p.losses()==5 and p.opened().size()==6,"Перенос старого профиля")
	ui=load("res://realtime/Main.tscn").instantiate()
	ui.profile=p
	ui.checkpoint_path=slot
	root.add_child(ui)
	ui.restore_preferences()
	ui.action("pace_3")
	ui.action("spells")
	var reloaded:=Profile.new(cfg)
	for key in original:
		check(reloaded.get_stat(key)==original[key],"Сохранено поле "+key)
	check(reloaded.get_stat("opened")==p.opened() and reloaded.config.has_section_key("completed","battle_existing"),"Доступные допы и журнал наград")
	ui.profile=reloaded
	ui.restore_preferences()
	check(ui.pace_index==3 and not ui.spells_on and ui.teams[0]==5,"Параметры после открытия")
	ui.map_id="rail_yard"
	ui.prepare()
	check(ui.game.pace==2 and not ui.game.spells and ui.game.unlock==8,"Следующий бой")
	var s=ui.game
	s.start("rail_yard",1,1,[2,0,1],p.bonuses(),[3,4,0,2],{"pace":1.5,"unlock":8})
	s.ai_random.seed=1234
	s.actors[0].energy=950.0
	for b in s.buildings:
		b.bonus=0
	var tower=s.buildings.filter(func(b):return s.kind(b)==4)[0]
	var ruins=s.buildings.filter(func(b):return s.kind(b)==5)[0]
	var grey=s.sites.site_3
	grey.bonus=24
	grey.power=3
	grey.progress=0.37
	ruins.owner=2
	ruins.rank=2
	ruins.power=62
	tower.owner=1
	tower.rank=1
	tower.power=60
	s.sites.start_0.power=80
	s.sites.start_1.power=140
	check(s.command(0,{"kind":"upgrade","target":"start_0"}),"Строительство")
	check(s.command(2,{"kind":"dispatch","sources":[ruins.id],"target":tower.id}),"Вылет")
	s.squads[0].pos=tower.pos+Vector2(45,0)
	check(s.command(0,{"kind":"ability","id":"acid_rain","pos":tower.pos}),"Дождь")
	check(s.command(0,{"kind":"ability","id":"rage","pos":Vector2(460,360)}),"Ярость")
	s.tick(0.05)
	check(s.squads[0].shots.size()==1 and s.squads[0].air and s.effects.size()==2,"Полёт камня и два активных допа")
	ui.screen="pause"
	ui.action("save_battle")
	capture("pause16")
	var state:=Save.restore(slot)
	check(not state.is_empty(),"Чтение сохранения")
	if state.is_empty():
		quit(1)
		return
	var resumed=state.session
	compare(s,resumed)
	check(not resumed.command(0,{"kind":"ability","id":"acid_rain","pos":tower.pos}),"Без повторного применения")
	for n in 1200:
		s.tick(1.0/60)
		resumed.tick(1.0/60)
		if n in [5,60,240,600,1199]:
			compare(s,resumed)
	# Rebuild the previous release's exact v4 structure without v5-only fields.
	var old_file=FileAccess.open(slot,FileAccess.READ)
	var old_data=old_file.get_var(false)
	old_file.close()
	old_data[6]=4
	for k in ["ai_state","bots","opened"]:
		old_data[9].erase(k)
	old_file=FileAccess.open(tmp,FileAccess.WRITE)
	old_file.store_var(old_data)
	old_file.close()
	var v4=Save.restore(tmp).session
	check(v4.opened.size()==6 and v4.actors==old_data[3] and v4.effects==old_data[9].effects,"Бой до этапа 16")
	var before=FileAccess.get_file_as_bytes(slot)
	check(not Save.save(s,"missing_city",slot) and before==FileAccess.get_file_as_bytes(slot),"Неудачная запись не уничтожает старый слот")
	var f=FileAccess.open(tmp,FileAccess.WRITE)
	f.store_buffer(before.slice(0,64))
	f.close()
	check(Save.restore(tmp).is_empty(),"Обрезанный файл")
	ui.action("load_battle")
	check(ui.game.pace==1.5 and ui.game.spells and ui.teams[0]==3 and ui.screen=="battle","Кнопка загрузки")
	ui.action("menu")
	ui.recording=true
	ui.render()
	ui.recording=false
	check(ui.pace_index==3 and not ui.spells_on and ui.teams[0]==5 and ui.faction==2,"Слот не заменяет профиль")
	ui.game.result="Победа"
	check(not ui.profile.finish(ui.game).has("error"),"Награда")
	var again=Save.restore(slot).session
	again.result="Победа"
	check(Profile.new(cfg).finish(again).has("error") and p.finish(again).has("error"),"Защита после повторного запуска и в старом экземпляре")
	check(Profile.new(cfg).get_stat("games")==14,"Учёт ровно одного результата")
	var prior := Profile.new(tmp+".unlock")
	prior.update("xp",260)
	check(prior.opened().size()==4,"Доступность по уровню")
	check(prior.finish(again).level==4 and Profile.new(tmp+".unlock").opened().size()==4,"Перезапуск между уровнями")
	prior.update("xp",395)
	again.match_id="battle_next"
	check(prior.finish(again).level==5 and "rage" in Profile.new(tmp+".unlock").get_stat("opened"),"Открытие при получении награды")
	for path in [tmp,cfg,slot,tmp+".unlock"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Этап 16, проверок ",checks,", ошибок ",failures)
	quit(1 if failures else 0)
