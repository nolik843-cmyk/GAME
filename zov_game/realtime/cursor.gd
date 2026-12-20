extends RefCounted
var images=[]
var current=-1
func init():
	if DisplayServer.get_name()=="headless": return
	for gem in ["da2136","46ea93","ff7135","b372ff","ffe573"]:
		var svg="""<svg width="40" height="56" xmlns="http://www.w3.org/2000/svg"><defs><linearGradient id="g" x2="1" y2=".3"><stop stop-color="#fff8b0"/><stop offset=".4" stop-color="#ffd969"/><stop offset=".6" stop-color="#ab510e"/><stop offset="1" stop-color="#ffdc60"/></linearGradient></defs>
		<path d="M2 2L36 31L26 30L31 36L24 36L32 51L25 54L17 39L12 45L12 35L6 42Z" stroke="#180f15" stroke-width="3" stroke-linejoin="round" fill="url(#g)"/>
		<path d="M5 8L17 29L9 35Z" fill="#844017"/><path d="M5 8L29 28L18 26Z" fill="#fff3a1"/>
		<path d="M11 28L17 21L26 27L21 37L15 36Z" fill="#50271c" stroke="#ffe896"/><path d="M14 28L18 24L23 28L20 34L17 33Z" fill="#%s"/><path d="M16 28L18 25L19 28Z" fill="#fff"/><path d="M21 37L29 51" stroke="#ffe680" stroke-width="2"/></svg>"""%gem
		var img=Image.new()
		img.load_svg_from_string(svg)
		images.append(ImageTexture.create_from_image(img))
	set_mode(0)
func set_mode(i):
	if current==i or not images: return
	current=i
	Input.set_custom_mouse_cursor(images[i],Input.CURSOR_ARROW,Vector2(2,2))
	Input.set_custom_mouse_cursor(images[4],Input.CURSOR_POINTING_HAND,Vector2(2,2))
