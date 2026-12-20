extends "res://tests/realtime.gd"

var cues := []
var at := 0

func cast(actor:int,key:String,site):
	check(ui.game.command(actor,{"kind":"ability","id":key,"target":site.id,"pos":site.pos}),key)

func run():
	var temp := "user://stage17_%s.cfg"%OS.get_process_id()
	ui=load("res://realtime/Main.tscn").instantiate()
	ui.profile=ui.Profile.new(temp)
	root.add_child(ui)
	ui.set_physics_process(false)
	ui.quality=2
	ui.map_id="rail_yard"
	ui.rivals=[0,2,1]
	ui.teams=[3,0,4,2]
	for i in 4:
		ui.COLORS[i]=ui.PALETTE[ui.teams[i]]
	ui.faction=1
	ui.screen="battle"
	ui.sound.mix(40,70)
	var music_volume=ui.sound.music.volume_db
	ui.sound.cue_started.connect(func(key):cues.append([at,key]))
	ui.sound.mix(40,0)
	ui.sound.cue("group")
	check(cues.is_empty() and ui.sound.music.volume_db==music_volume,"Эффекты выключены отдельно")
	ui.sound.mix(0,70)
	check(ui.sound.music.volume_db< -50 and ui.sound.volume==70,"Музыка выключена отдельно")
	for key in ui.sound.CUES:
		check(ui.sound.bank[key].get_length()>0.05,"Звук "+key)
	var s=ui.game
	s.start(ui.map_id,1,3,ui.rivals,{},ui.teams,{"unlock":8})
	s.bots=false
	for a in s.actors:
		a.energy=1000.0
	for b in s.buildings:
		b.bonus=0
		if b.owner!=4:
			b.power=65
	var home=s.sites.start_0
	var tower=s.buildings.filter(func(b):return s.kind(b)==4)[0]
	var electric=s.buildings.filter(func(b):return s.kind(b)==3)[0]
	tower.power=85
	electric.power=80
	var ruins=s.buildings.filter(func(b):return b.sprite==5 and b.pos.x>640 and b.pos.y>350)[0]
	ruins.owner=0
	ruins.power=46
	ruins.rank=2
	var donor=s.sites.site_3
	donor.owner=0
	donor.power=56
	var prize=s.buildings.filter(func(b):return b.sprite==5 and b.pos.x>640 and b.pos.y<350)[0]
	prize.bonus=21
	var video := "--movie" in OS.get_cmdline_user_args()
	var log_file: FileAccess
	if video:
		log_file=FileAccess.open("user://vfx17.jsonl",FileAccess.WRITE)
	for n in 240:
		at=n
		# Simulated 20 fps, independent of headless rendering wall time.
		ui.sound.last.clear()
		match n:
			1: click(ui.promote_rect(home).get_center(),true)
			9: click(donor.pos,true)
			16: move_to(ruins.pos)
			23: click(prize.pos,false)
			46: cast(0,"acid_rain",tower)
			54: s.command(1,{"kind":"dispatch","sources":["start_1"],"target":"start_0"})
			68: cast(1,"locusts",electric)
			90: cast(1,"call",s.sites.start_1)
			108: cast(0,"rage",home)
			130:
				cast(2,"bloodlust",s.sites.start_2)
				s.command(2,{"kind":"dispatch","sources":["start_2"],"target":"start_1"})
			155:
				s.squads.append({"owner":1,"rank":2,"air":false,"pos":tower.pos+Vector2(50,0),"target":tower.id,"power":12})
			161: cast(3,"vesuvius",tower)
			192: s.command(0,{"kind":"dispatch","sources":[prize.id],"target":"start_1"})
		for j in 3:
			ui._physics_process(1.0/60)
		if video or n%6==0:
			ui.recording=true
			ui.frame.clear()
			var snapshot=[s.sites.duplicate(true),s.squads.duplicate(true),s.actors.duplicate(true)]
			ui.render()
			check(snapshot==[s.sites,s.squads,s.actors],"Рисование не меняет бой")
			if video:
				log_file.store_line(JSON.stringify(ui.frame))
			if n in [30,84,168]:
				capture("fx%d"%n)
			if n==30:
				check(ui.frame.any(func(row):return row[0]=="limb"),"Анимация отрядов")
				check(ui.frame.any(func(row):return row[0]=="image" and row[5].ends_with(".glow.png")),"Свечение")
			if n==84:
				check(ui.frame.any(func(row):return row[0]=="image" and row[5].ends_with("locust.svg")),"Рой")
			ui.recording=false
	if video:
		log_file.close()
		var track=FileAccess.open("user://cues17.json",FileAccess.WRITE)
		track.store_string(JSON.stringify(cues))
		track.close()
	for key in ["select","group","order","build","upgrade","bonus","capture","wings","zap","stone","throw"]+ui.Spells.keys():
		check(cues.any(func(row):return row[1]==key),"Озвучка "+key)
	check(cues.filter(func(row):return row[1]=="wings").size()<20,"Общий ритм крыльев")
	for q in [0,1,2]:
		ui.quality=q
		ui.queue_redraw()
		await process_frame
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	print("Этап 17, проверок ",checks,", ошибок ",failures)
	quit(1 if failures else 0)

func move_to(p: Vector2):
	var e := InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	ui._input(e)
