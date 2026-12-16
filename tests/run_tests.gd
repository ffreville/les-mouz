extends SceneTree
## Lance les tests du jeu : chaque fichier tests/test_*.gd (sauf test_case.gd), l'un après l'autre.
##   godot --headless --path . --script res://tests/run_tests.gd
##   godot --headless --path . --script res://tests/run_tests.gd -- test_mort   (un seul test)
## Le code de sortie vaut 1 si une vérification échoue, si une erreur de script ou un `push_error`
## survient pendant un test, ou si un test n'arrive pas au bout (erreur, délai dépassé) : Godot,
## lui, sort avec 0 quoi qu'il arrive. La publication web lance ces tests avant d'exporter
## (.github/workflows/web.yml).

## Temps maximum par test, en secondes.
const TIMEOUT := 180.0
## Après une erreur, temps laissé au test pour finir malgré tout avant de le déclarer interrompu.
const GRACE := 3.0
## Messages de fin de programme sans rapport avec les tests.
const IGNORED := ["resources still in use", "leaked at exit", "ObjectDB instances"]


## Recueille les erreurs (de script, du moteur, `push_error`) pendant les tests.
class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text := "%s (%s:%d, %s)" % [rationale if rationale != "" else code, file, line, function]
		for ignored in IGNORED:
			if ignored in text:
				return
		_mutex.lock()
		errors.append(text)
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> Array[String]:
		_mutex.lock()
		var taken := errors.duplicate()
		errors.clear()
		_mutex.unlock()
		return taken


func _initialize() -> void:
	await process_frame
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var only := OS.get_cmdline_user_args()
	var passed := 0
	var failed := 0
	var ran := 0
	for file in _test_files():
		if not only.is_empty() and file.get_basename() not in only:
			continue
		ran += 1
		catcher.take()
		var case: RefCounted = load("res://tests/" + file).new()
		case.tree = self
		var started := Time.get_ticks_msec()
		var errored_at := -1.0
		case.start()
		var problems: Array[String] = []
		while not case.done:
			await process_frame
			var elapsed := (Time.get_ticks_msec() - started) / 1000.0
			if errored_at < 0.0 and not catcher.errors.is_empty():
				errored_at = elapsed
			if elapsed > TIMEOUT:
				problems.append("délai dépassé (%d s)" % TIMEOUT)
				break
			if errored_at >= 0.0 and elapsed - errored_at > GRACE:
				problems.append("interrompu par une erreur")
				break
		for error in catcher.take():
			problems.append("erreur : " + error)
		await case.cleanup()
		for error in catcher.take():
			problems.append("erreur au nettoyage : " + error)
		problems.append_array(case.failures)
		passed += case.passed
		failed += problems.size()
		var seconds := (Time.get_ticks_msec() - started) / 1000.0
		if problems.is_empty():
			print("OK     %s — %d vérifications (%.1f s)" % [file.get_basename(), case.passed, seconds])
		else:
			print("ÉCHEC  %s — %d vérifications, %d problèmes (%.1f s)" % [file.get_basename(), case.passed, problems.size(), seconds])
			for problem in problems:
				print("       · " + problem)
	if ran == 0:
		print("Aucun test trouvé.")
		failed += 1
	print("Résultat : %d vérifications réussies, %d échecs" % [passed, failed])
	OS.remove_logger(catcher)
	quit(1 if failed > 0 else 0)


func _test_files() -> Array[String]:
	var files: Array[String] = []
	for file in DirAccess.get_files_at("res://tests"):
		if file.begins_with("test_") and file.ends_with(".gd") and file != "test_case.gd":
			files.append(file)
	files.sort()
	return files
