extends Node2D
# Capture the same drawing commands for offline previews on headless systems.
var recording := false
var frame := []
var textures := {}
var font := ThemeDB.fallback_font
const GOLD = Color("ffda86")
const MINT = Color("95f7cf")
const INK = Color("0a141eef")
const WHITE = Color("edf7ff")
const MUTED = Color("a3bdc6")

func box(rect: Rect2, color: Color):
	if recording:
		frame.append(["rect",rect.position.x,rect.position.y,rect.size.x,rect.size.y,color.to_html()])
	else:
		draw_rect(rect,color)

func panel(r: Rect2, color := INK, rim := Color("62838c")):
	box(r.grow(2),Color("04090e"))
	box(r,rim)
	box(r.grow(-1),color)
	box(Rect2(r.position+Vector2.ONE,Vector2(r.size.x-2,2)),Color("ffffff1c"))

func say(value, x: float, y: float, size := 18, color := WHITE):
	var s := str(value)
	var p := Vector2(x,y+size*0.35)
	if recording:
		frame.append(["text",p.x,p.y,size,color.to_html(),s])
	else:
		p.x -= font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5
		draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color("06111c"))
		draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func art(key: String, p: Vector2, height: float, flip := false, alpha := 1.0, width := 0.0):
	var path := key if key.begins_with("res://") else "res://realtime/art/"+key+".png"
	if not textures.has(path):
		textures[path] = load(path)
	var t: Texture2D = textures[path]
	var w := width if width else height*t.get_width()/t.get_height()
	var rect := Rect2(p-Vector2(w,height)/2,Vector2(w,height))
	if recording:
		frame.append(["image",rect.position.x,rect.position.y,w,height,path.trim_prefix("res://"),flip,alpha])
	else:
		if flip:
			rect.size.x *= -1
		draw_texture_rect(t,rect,false,Color(1,1,1,alpha))

func stroke(a: Vector2,b: Vector2,c: Color,w: float):
	if recording:
		frame.append(["line",a.x,a.y,b.x,b.y,c.to_html(),w])
	else:
		draw_line(a,b,c,w,true)

func mark(p: Vector2,c: Color):
	for j in 64:
		var a := Vector2.RIGHT.rotated(TAU*j/64)*Vector2(53,23)
		var b := Vector2.RIGHT.rotated(TAU*(j+1)/64)*Vector2(53,23)
		stroke(p+a,p+b,c,3)
		if j%4 == 0:
			stroke(p+a,p+a*1.16,c,2)

func arrow(a: Vector2,b: Vector2):
	var d := a.direction_to(b)
	if a.distance_to(b)<73:
		return
	var end := b-d*36
	for w in [7,4]:
		var color := Color("0d2715") if w==7 else Color("8dfa35")
		stroke(a+d*35,end,color,w)
		for side in [-1,1]:
			stroke(end,end-d.rotated(0.44*side)*16,color,w)
