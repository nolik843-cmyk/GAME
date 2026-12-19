extends SceneTree

const Library = preload("res://environment/library.gd")
const Preview = preload("res://environment/Example.tscn")
var failed := false

func check(result: bool, message: String) -> void:
	if not result:
		failed = true
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var library := Library.new()
	var count := 0
	var mask: Image
	for id in library.entries:
		var texture := library.texture(id)
		check(texture != null, id)
		if texture == null:
			continue
		var image := texture.get_image()
		check(image.detect_alpha() != Image.ALPHA_NONE, "Нет прозрачности " + id)
		if not id.begins_with("tiles/"):
			var rect := image.get_used_rect()
			check(rect.has_area() and rect.size.x > 40 and rect.size.y > 40, id)
			continue
		count += 1
		check(image.get_size() == Library.TILE, id)
		if mask == null:
			mask = image
		for y in 128:
			for x in 256:
				var expected := mask.get_pixel(x,y).a
				if image.get_pixel(x,y).a != expected or expected + mask.get_pixel((x+128)%256,(y+64)%128).a != 1.0:
					check(false,"Неверный стык " + id)
					break
	check(count == 23 and library.entries.size() == 59, "Состав набора")
	var scene := Preview.instantiate()
	root.add_child(scene)
	var output := Image.create(1280,720,false,Image.FORMAT_RGBA8)
	for sprite in scene.get_children():
		var image: Image = sprite.texture.get_image().duplicate()
		image.convert(Image.FORMAT_RGBA8)
		var size := Vector2i((Vector2(image.get_size()) * sprite.scale).round())
		if size != image.get_size():
			image.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		var origin := Vector2i(sprite.position + sprite.offset * sprite.scale - Vector2(size) / 2)
		output.blend_rect(image,Rect2i(Vector2i.ZERO,size),origin)
	check(output.detect_alpha() == Image.ALPHA_NONE,"Просвет на карте")
	if "--preview" in OS.get_cmdline_user_args():
		check(output.save_webp("user://environment.webp",true,0.91)==OK,"Сохранение примера")
	print("Проверено текстур: ",library.entries.size(),", тайлов: ",count)
	scene.free()
	quit(1 if failed else 0)
