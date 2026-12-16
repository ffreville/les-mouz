extends "res://tests/test_case.gd"
## Chaque script du projet se compile, avec les autoloads et les classes du jeu connus (au contraire
## de `godot --check-only`, qui ne les connaît pas). Godot affiche l'erreur et sa ligne au-dessus.
## Charger un script n'exécute ni _ready() ni _init().


func run() -> void:
	var count := 0
	for path in _scripts("res://"):
		count += 1
		var script := load(path) as Script
		check(script != null and (script.can_instantiate() or script.is_abstract()), "%s se compile" % path)
	check(count > 100, "les scripts du projet sont trouvés (%d)" % count)


func _scripts(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	if FileAccess.file_exists(dir.path_join(".gdignore")):
		return found
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "gd":
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			found.append_array(_scripts(dir.path_join(sub)))
	return found
