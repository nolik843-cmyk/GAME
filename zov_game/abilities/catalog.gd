extends RefCounted

const LABELS := {
	"acid_rain": "Кислотный дождь",
	"locusts": "Рой саранчи",
	"call": "Зов проклятых",
	"vesuvius": "Гнев Везувия",
	"bloodlust": "Жажда крови",
	"rage": "Ярость"
}

static func prepare(id: String) -> Dictionary:
	if not LABELS.has(id):
		return {}
	return {"kind": "ability", "id": id}
