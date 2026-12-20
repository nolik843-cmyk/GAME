extends SceneTree

var errors := 0
var checks := 0

func verify(ok: bool, label: String):
	checks+=1
	if not ok:
		errors+=1
		push_error(label)

func _initialize():
	call_deferred("run")

func run():
	var ui=load("res://realtime/Main.tscn").instantiate()
	var path := "user://final_%s.cfg"%OS.get_process_id()
	ui.profile=ui.Profile.new(path)
	ui.checkpoint_path=path+".save"
	root.add_child(ui)
	ui.recording=true
	var s=ui.game
	var rng:=RandomNumberGenerator.new()
	rng.seed=19017
	for map in ui.cities:
		for pace in ui.SPEEDS:
			for spells in [true,false]:
				s.start(map,0,4,[1,2,0],{},[3,1,4,0],{"pace":pace,"spells":spells,"unlock":10})
				s.tick(1.0/60)
				verify(is_equal_approx(s.elapsed,pace/60.0) and s.spells==spells,map)
				verify(load(s.background)!=null,"Фон "+map)
	for count in [1,31,32,33,96,256]:
		for sample in 8:
			s.squads.clear()
			s.flashes.clear()
			for i in count:
				var pos := Vector2(rng.randi_range(-50,1300),rng.randi_range(0,200))
				if i<4:
					pos=Vector2(22*i,0)
				s.squads.append({"power":rng.randi_range(1,70),"pos":pos,"owner":i%4,"rank":i%4,"air":bool(i%2)})
			var expected=s.squads.duplicate(true)
			for i in count:
				var a: Dictionary=expected[i]
				for j in range(i+1,count):
					var b: Dictionary=expected[j]
					if a.power and b.power and a.owner!=b.owner and a.pos.distance_squared_to(b.pos)<=484:
						s.duel(a,b,"attack")
			s.contacts()
			verify(expected==s.squads,"Столкновения %d / %d"%[count,sample])
	for kind in 7:
		verify(load("res://realtime/houses/%d_3_0.png"%kind)!=null,"Нейтральное здание")
		for race in 3:
			for rank in 4:
				verify(load("res://realtime/houses/%d_%d_%d.png"%[kind,race,rank])!=null,"Постройка")
	for air in 2:
		for race in 3:
			for rank in 4:
				verify(load("res://realtime/units/%d_%d_%d.png"%[air,race,rank])!=null,"Боец")
	ui.map_id="rail_yard"
	ui.rivals=[1]
	for color in 8:
		ui.choose_color(color)
		ui.prepare()
		ui.screen="battle"
		ui.frame.clear()
		ui.render()
		verify(ui.COLORS[0]==ui.PALETTE[color] and not ui.frame.is_empty(),"Цвет %d"%color)
		for key in ui.textures:
			if key.begins_with("user://"):
				verify(key.get_file().trim_prefix("mob_").get_slice("_",0) in [ui.COLORS[0].to_html(false),ui.COLORS[1].to_html(false)],"Кэш "+key)
	var event := InputEventKey.new()
	event.ctrl_pressed=true
	event.pressed=true
	event.physical_keycode=KEY_S
	ui._input(event)
	var old_id: String=ui.game.match_id
	ui.prepare()
	ui.screen="battle"
	event.physical_keycode=KEY_L
	ui._input(event)
	verify(ui.game.match_id==old_id,"Сохранение и загрузка независимо от раскладки")
	for name in [path,path+".save"]:
		if FileAccess.file_exists(name):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	print("Этапы 18–19, проверок ",checks,", ошибок ",errors)
	quit(1 if errors else 0)
