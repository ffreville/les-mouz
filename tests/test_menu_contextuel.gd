extends "res://tests/test_case.gd"
## Le menu contextuel s'ouvre sur demande et se ferme quand on change de mode.


func run() -> void:
	await new_game()
	var world := await open_plot("lilas_3")
	check(world != null, "la maison s'ouvre")
	if world == null:
		return
	var menu: ContextMenu = null
	for found in tree.current_scene.find_children("*", "PopupMenu", true, false):
		if found is ContextMenu:
			menu = found
	check(menu != null, "le menu contextuel existe")
	if menu == null:
		return
	var options := [{"label": "Essai", "callback": func() -> void: pass}]
	node("EventBus").context_menu_requested.emit("Objet", options, Vector2(300, 200))
	await frames(3)
	check(menu.visible, "le menu s'ouvre")
	var game_mode := node("GameMode")
	game_mode.set_mode(game_mode.Mode.BUILD)
	await frames(3)
	check(not menu.visible, "il se ferme en passant en mode Construire")
	game_mode.set_mode(game_mode.Mode.LIVE)
	await frames(3)
