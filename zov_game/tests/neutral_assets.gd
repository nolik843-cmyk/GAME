extends SceneTree

const NAMES := ["house_small", "house_large", "highrise", "tower_small",
	"tower", "tower_question", "ruins", "ruins_question"]

func _initialize() -> void:
	for id in NAMES:
		var texture := load("res://assets/neutral/%s.png" % id) as Texture2D
		if texture == null or texture.get_size() != Vector2(512, 512):
			push_error("Ошибка импорта здания " + id)
			quit(1)
			return
		var art := texture.get_image()
		var rect := art.get_used_rect()
		if not art.detect_alpha() or rect.size.x < 200 or rect.size.y < 250 \
				or rect.position.x < 8 or rect.position.y < 8 or rect.end.x > 504 \
				or absi(rect.end.y - 496) > 2:
			push_error("Проверьте прозрачность и отступы здания " + id + " " + str(rect))
			quit(1)
			return
	print("Проверены текстуры нейтральных построек: ", NAMES.size())
	quit()
