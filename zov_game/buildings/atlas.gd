extends RefCounted

const SHEET := preload("res://assets/buildings_sheet.webp")
const SIZE := 132

# The source atlas has pale backing and seams. Key it once, outside the draw loop.
static func extract(sheet: Image, index: int) -> Image:
	var w := sheet.get_width() / 4.0
	var h := sheet.get_height() / 2.0
	var rect := Rect2i(roundi(index % 4 * w) + 3, roundi(floori(index / 4.0) * h) + 3,
			floori(w) - 6, floori(h) - 6)
	var tile := sheet.get_region(rect)
	tile.convert(Image.FORMAT_RGBA8)
	tile.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	for y in SIZE:
		for x in SIZE:
			var color := tile.get_pixel(x, y)
			color.a *= 1.0 - smoothstep(0.48, 0.82, minf(color.r, minf(color.g, color.b)))
			tile.set_pixel(x, y, color)
	tile.fix_alpha_edges()
	return tile

static func textures() -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	var image := SHEET.get_image()
	for index in 8:
		result.append(ImageTexture.create_from_image(extract(image, index)))
	return result
