extends SceneTree
const Session = preload("res://realtime/session.gd")
const Maps = preload("res://maps/catalog.gd")
var failures := 0
var checks := 0
var ui

func check(ok: bool,msg: String):
	checks += 1
	if not ok:
		push_error(msg)
		failures += 1

func _initialize():
	call_deferred("run")

func capture(label):
	if "--preview" not in OS.get_cmdline_user_args():
		return
	ui.recording = true
	ui.frame.clear()
	ui.render()
	for key in ui.portraits:
		ui.textures[key].get_image().save_png("user://"+key.get_file())
	var f := FileAccess.open("user://"+label+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(ui.frame))
	ui.recording = false

func click(pos,down,shift=false):
	var e := InputEventMouseButton.new()
	e.position = pos
	e.pressed = down
	e.button_index = MOUSE_BUTTON_LEFT
	e.shift_pressed = shift
	ui._input(e)

func run():
	for id in Maps.available():
		for faction in 3:
			var s := Session.new()
			s.start(id,faction,1,[],{},[0,1,4],{"legacy":true})
			s.bots = false
			var home = s.sites.start_0
			check(s.actors[0].type==faction,"Фракция")
			check(not s.command(0,{"kind":"dispatch","sources":["start_0","start_1"],"target":"site_3"}) and home.power==10,"Чужая база")
			s.sites.site_3.power = 4
			s.sites.site_3.initial = 4
			# Маршрут может пересекать зоны огня нескольких ратуш.
			home.power = 50
			check(s.command(0,{"kind":"dispatch","sources":["start_0"],"target":"site_3"}) and home.power==0,"Выход")
			for n in 1000:
				s.tick(1.0/60)
				if s.squads.is_empty():
					break
			check(s.sites.site_3.owner==0 and home.power>0,"Захват и прирост")
			var old = home.power
			s.arrive({"target":"start_0","owner":0,"power":6})
			check(home.power==old+6,"Подкрепление")
			s.arrive({"target":"start_0","owner":1,"power":100})
			check(home.owner==1 and home.power>0,"Смена владельца")
			s.squads = [{"pos":home.pos,"target":"site_3","owner":0,"power":25},{"pos":home.pos,"target":"site_3","owner":1,"power":5}]
			s.tick(1.0/60)
			check(s.squads.size()==1 and s.squads[0].power<25,"Бой в пути")
			for b in s.sites.values():
				if b.owner!=4:
					b.owner=0
			s.tick(1.0/60)
			check(s.result=="Победа","Нейтральные не мешают победе")
	ui = load("res://realtime/Main.tscn").instantiate()
	ui.profile = ui.Profile.new("user://profile_test_%s.cfg"%OS.get_process_id())
	root.add_child(ui)
	await process_frame
	for page in ["menu","prep","skills","store","friends","settings","top"]:
		ui.screen=page
		ui.recording=true
		ui.render()
		check(not ui.buttons.is_empty(),"Кнопки "+page)
		ui.recording=false
	ui.screen="menu"
	ui.map_id="rail_yard"
	ui.faction=0
	ui.level=1
	ui.rivals=[1,2]
	capture("menu")
	ui.action("prep")
	capture("prep")
	ui.action("count")
	check(ui.rivals.size()==3,"Три бота")
	ui.action("count")
	ui.action("level_4")
	ui.prepare(true)
	check(ui.game.difficulty==4 and ui.game.actors.size()==2,"Настройки дуэли")
	ui.action("count")
	check(ui.rivals.size()==2,"Два бота")
	ui.rivals=[1,2]
	ui.map_id="rail_yard"
	ui.action("level_1")
	ui.prepare(true)
	check(ui.screen=="count","Подготовка")
	for n in 245:
		ui._physics_process(1.0/60)
	check(ui.screen=="battle","Отсчёт")
	var state = ui.game
	for n in 306:
		state.tick(1.0/60)
	click(state.sites.start_0.pos,true)
	click(state.sites.site_9.pos,false)
	check(state.squads.any(func(q):return q.owner==0),"Перетаскивание")
	for n in 58:
		state.tick(1.0/60)
	ui.pointer = state.sites.site_9.pos
	capture("battle")
	for n in 180:
		state.tick(1.0/60)
	check(state.sites.site_9.owner==0,"Первый дом")
	for id in ["start_0","site_9"]:
		click(state.sites[id].pos,true,true)
		click(state.sites[id].pos,false,true)
	check(ui.selected.size()==2,"Группа")
	ui.pointer = state.sites.site_8.pos
	capture("group")
	click(ui.pointer,true)
	check(state.squads.filter(func(q):return q.owner==0).size()==2,"Два отряда")
	var path := "user://test_rt_%s.save"%OS.get_process_id()
	check(ui.Checkpoint.save(state,ui.map_id,path),"Сохранение")
	var loaded = ui.Checkpoint.restore(path)
	check(loaded.has("session"),"Загрузка")
	if loaded.has("session"):
		check(loaded.session.squads==state.squads and loaded.session.sites==state.sites,"Сохранение в пути")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	state.actors[0].energy=300.0
	ui.action("locusts")
	click(Vector2(650,310),true)
	check(state.actors[0].energy==100 and "locusts" in state.actors[0].used,"Списание за рой")
	for n in 18000:
		state.tick(1.0/60)
		if state.result:
			break
	print("Бой с ботами: ",state.result," ",state.elapsed)
	check(state.result!="","Завершение партии с ботами")
	if state.result:
		ui.screen="result"
		capture("results")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.profile.path))
	print("Проверок: ",checks,". Ошибок: ",failures)
	quit(1 if failures else 0)
