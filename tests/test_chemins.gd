extends "res://tests/test_case.gd"
## Aucun lien cassé : chaque chemin `res://…` et chaque `uid://…` écrit dans un script, une scène,
## une ressource ou project.godot désigne un fichier qui existe. Utile après avoir déplacé,
## renommé ou remplacé des fichiers (livraisons de dessins, par exemple).
## Les chemins fabriqués (avec %s, ou qui finissent par / ou _) ne sont pas vérifiés.

const EXTENSIONS := ["gd", "tscn", "tres", "godot", "cfg"]

var _path := RegEx.create_from_string("res://[A-Za-z0-9_./\\-]+")
var _uid := RegEx.create_from_string("uid://[a-z0-9]+")


func run() -> void:
	var broken: Array[String] = []
	var paths := 0
	var uids := 0
	for file in _files("res://"):
		var text := FileAccess.get_file_as_string(file)
		for found in _path.search_all(text):
			var path := found.get_string().trim_suffix(".")
			if _built(text, found, path):
				continue
			paths += 1
			if not _exists(path):
				broken.append("%s → %s" % [file, path])
		for found in _uid.search_all(text):
			var uid := found.get_string()
			if uid == "uid://":
				continue
			uids += 1
			var id := ResourceUID.text_to_id(uid)
			if id == ResourceUID.INVALID_ID or not ResourceUID.has_id(id):
				broken.append("%s → %s" % [file, uid])
	check(paths > 100, "les chemins sont trouvés (%d chemins, %d uid)" % [paths, uids])
	check(broken.is_empty(), "aucun lien cassé%s" % ("" if broken.is_empty() else " : " + ", ".join(broken.slice(0, 8))))


## Chemin fabriqué dans le code (suivi de %, ou partie d'un nom) : rien à vérifier tel quel.
func _built(text: String, found: RegExMatch, path: String) -> bool:
	var after := text.substr(found.get_end(), 1)
	return after == "%" or after == "\"" and path.ends_with("_") or after == "{" or path.ends_with("_")


func _exists(path: String) -> bool:
	if path.ends_with("/"):
		return DirAccess.dir_exists_absolute(path)
	return FileAccess.file_exists(path) or ResourceLoader.exists(path) or DirAccess.dir_exists_absolute(path)


func _files(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	if FileAccess.file_exists(dir.path_join(".gdignore")):
		return found
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in EXTENSIONS:
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with(".") and sub != "design":
			found.append_array(_files(dir.path_join(sub)))
	return found
