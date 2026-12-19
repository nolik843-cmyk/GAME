extends RefCounted

const Session = preload("res://match/session.gd")
const SLOT := "user://match_v1.json"

static func write(session: Session, path := SLOT) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(session.snapshot()))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(temp, path)

static func read(path := SLOT):
	if not FileAccess.file_exists(path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Session.restore(data) if data is Dictionary else null
