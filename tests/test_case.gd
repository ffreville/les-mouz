extends RefCounted
## Base des tests du jeu (voir tests/run_tests.gd).
## Un test hérite de ce fichier (`extends "res://tests/test_case.gd"`) et écrit `run()`, qui peut
## attendre des images (`await frames(10)`). Il vérifie avec `check()` et `eq()` : chaque échec est
## compté et affiché, et le test continue. Les parties créées sont supprimées à la fin (`cleanup()`).

## Le lanceur, pour attendre des images et trouver la scène courante.
var tree: SceneTree
var passed := 0
var failures: Array[String] = []
## Vrai quand `run()` est allé jusqu'au bout (une erreur de script l'interrompt).
var done := false
var _slots: Array[String] = []


## Le test lui-même.
func run() -> void:
	pass


## Appelé par le lanceur : marque le test comme terminé s'il va jusqu'au bout.
func start() -> void:
	await run()
	done = true


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failures.append(label)


func eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failures.append("%s : attendu %s, obtenu %s" % [label, expected, actual])


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame


func node(autoload: String) -> Node:
	return tree.root.get_node(autoload)


## Nouvelle partie (supprimée à la fin du test).
func new_game() -> void:
	var saves := node("SaveManager")
	saves.start_new_game()
	await frames(15)
	_slots.append(saves.current_slot)


## Ouvre une maison du quartier de la partie en cours, en y installant une famille au hasard si
## elle est libre. Le temps est arrêté et les Mouz n'agissent pas d'eux-mêmes.
func open_plot(plot_id: String) -> World:
	var saves := node("SaveManager")
	var plot: Dictionary = Neighborhood.plot(saves.neighborhood, plot_id)
	if plot["household"].is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		plot["household"] = {"family": Neighborhood.random_family(rng).to_dict(), "funds": 5000, "moved_in_day": 1}
	saves.play(plot_id)
	var world := await wait_world()
	if world != null:
		node("GameClock").set_speed(0)
		for character in world.characters:
			character.brain.enabled = false
	return world


## Attend que la maison soit chargée (le changement de scène prend plus ou moins d'images).
func wait_world() -> World:
	for i in 300:
		await tree.process_frame
		var scene := tree.current_scene
		if scene != null and scene.has_node("World"):
			await frames(10)
			return scene.get_node("World")
	return null


## Retour à l'écran titre et suppression des parties créées par le test.
func cleanup() -> void:
	if _slots.is_empty():
		return
	var saves := node("SaveManager")
	node("GameClock").set_speed(1)
	saves.go_to_title()
	await frames(5)
	for slot in _slots:
		saves.delete_slot(slot)
	_slots.clear()
