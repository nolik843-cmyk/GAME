extends RefCounted

# Labels observed in the results table. No costs, targeting or effects inferred.
const LABELS := {
	"acid_rain": "Кислотный дождь",
	"locusts": "Рой саранчи",
	"call": "Зов проклятых",
	"vesuvius": "Гнев Везувия",
	"bloodlust": "Жажда крови"
}

static func prepare(id: String) -> Dictionary:
	if not LABELS.has(id):
		return {}
	return {"kind": "ability", "id": id}
