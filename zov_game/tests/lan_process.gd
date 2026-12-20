extends SceneTree
var ui
var host: bool
var started: int
var ready_sent=false
var order_sent=false
var victory=false

func _initialize():
	call_deferred("run")

func run():
	host="--host" in OS.get_cmdline_user_args()
	started=Time.get_ticks_msec()
	ui=load("res://realtime/Main.tscn").instantiate()
	ui.profile=ui.Profile.new("user://tmp_proc_%d.cfg"%OS.get_process_id())
	root.add_child(ui)
	ui.action("friends")
	ui.room.start("127.0.0.1",host)

func _process(_dt):
	if not ui:
		return false
	if Time.get_ticks_msec()-started>18000:
		print("Таймаут ",ui.room.status,ui.room.phase,ui.screen)
		quit(1)
	if ui.room.phase=="lobby":
		if host and ui.room.can_start():
			ui.action("lan_start")
		if not host and not ready_sent:
			ui.action("lan_ready")
			ready_sent=true
	if ui.screen=="battle":
		if not order_sent:
			print(ui.map_id,"/",ui.game.pattern," игрок ",ui.me)
			var m=InputEventMouseButton.new()
			m.button_index=MOUSE_BUTTON_LEFT
			m.position=ui.game.sites["start_%d"%ui.me].pos
			m.pressed=true
			ui._input(m)
			m.position=ui.game.sites["start_%d"%(1-ui.me)].pos
			m.pressed=false
			ui._input(m)
			order_sent=true
		if ui.game.actors[0].sent>0 and ui.game.actors[1].sent>0 and ui.game.elapsed>1.5:
			if not victory:
				print("Приказы обоих участников зарегистрированы")
				victory=true
			if host and ui.game.elapsed>2.5:
				ui.game.squads.clear()
				for b in ui.game.buildings:
					b.owner=0
	if ui.screen=="result":
		if not victory or ui.game.result!=("Победа" if host else "Поражение"):
			quit(1)
		elif not host or Time.get_ticks_msec()-started>11500:
			print(ui.game.result)
			ui.room.stop()
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.profile.path))
			quit(0)
	return false
