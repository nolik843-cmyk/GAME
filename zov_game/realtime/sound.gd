extends Node

const CUES = ["click","order","impact","capture","magic","victory","defeat","count","zap","stone","throw",
	"select","group","build","upgrade","bonus","wings",
	"acid_rain","locusts","call","vesuvius","bloodlust","rage"]
signal cue_started(key: String)
var music := AudioStreamPlayer.new()
var bank := {}
var voices := []
var last := {}
var index := 0
var volume := 0

func _ready():
	add_child(music)
	var score: AudioStreamOggVorbis = load("res://realtime/audio/midnight.ogg")
	score.loop=true
	music.stream=score
	for cue in CUES:
		bank[cue]=load("res://realtime/audio/"+cue+".ogg")
	for i in 10:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)

func mix(track: int, effects: int):
	volume=effects
	music.volume_db=linear_to_db(maxf(0.001,track*0.003))
	if track>0 and not music.playing and DisplayServer.get_name()!="headless":
		music.play()
	music.stream_paused=track==0
	for voice in voices:
		voice.volume_db=linear_to_db(maxf(0.001,volume*0.005))
		if volume==0:
			voice.stop()

func cue(key: String):
	var now := Time.get_ticks_msec()
	if not bank.has(key) or volume==0 or now-last.get(key,-500)<85:
		return
	last[key]=now
	cue_started.emit(key)
	if DisplayServer.get_name()=="headless":
		return
	var player: AudioStreamPlayer = voices[index]
	index=(index+1)%voices.size()
	player.stream=bank[key]
	player.play()

func shutdown():
	music.stop()
	music.stream=null
	for voice in voices:
		voice.stop()
		voice.stream=null
	bank.clear()

func _exit_tree():
	shutdown()
