extends SceneTree
## Régression : nouveau quartier, emménager, visite de bienvenue, famille dans une maison à étage
## (monter l'escalier), sauvegarder, recharger. La partie créée est supprimée à la fin.
## godot --path . --script tools/regression.gd   (avec fenêtre : les vignettes demandent un rendu)


func _initialize() -> void:
	await process_frame
	var sm = root.get_node("SaveManager")
	var clock = root.get_node("GameClock")
	# Classes chargées ici : les nommer directement compilerait ce script avant les autoloads.
	var neighborhood = load("res://scripts/neighborhood/neighborhood.gd")
	var queued_action = load("res://scripts/characters/queued_action.gd")
	var levels = load("res://scripts/lot/levels.gd")
	sm.start_new_game()
	await _frames(15)
	var slot: String = sm.current_slot
	var target := ""
	for plot in sm.neighborhood["plots"]:
		if plot["household"].is_empty() and plot["house_name"] != "" and int(plot["price"]) <= 20000:
			target = plot["id"]
	sm.create_family_for(target)
	await _frames(15)
	current_scene._on_next()
	await _frames(20)
	var world = current_scene.get_node("World")
	print("emménagé : ", world.family.display_name(), " ; ", world.lot.objects.size(), " objets")
	clock.set_speed(3)
	var start: float = clock.total_minutes
	while clock.total_minutes - start < 90:
		clock.time_scale = 6.0
		await process_frame
	print("visiteurs : ", world.visitors.size())
	sm.leave_to_neighborhood(world)
	await _frames(15)
	var tall: Dictionary = neighborhood.plot(sm.neighborhood, "lilas_3")
	if tall["household"].is_empty():
		tall["household"] = {"family": neighborhood.random_family(RandomNumberGenerator.new()).to_dict(),
				"funds": 5000, "moved_in_day": 1}
	sm.play("lilas_3")
	await _frames(20)
	world = current_scene.get_node("World")
	var mouz = world.characters[0]
	for character in world.characters:
		character.brain.enabled = false
	mouz.queue.enqueue(queued_action.move_to(levels.nav(Vector2i(16, 12), 1)))
	clock.set_speed(1)
	for i in 6000:
		clock.time_scale = 3.0
		await process_frame
		if mouz.queue.is_empty() and not mouz.mover.is_moving():
			break
	print("en haut : niveau ", mouz.level)
	sm.save_current(world)
	sm.go_to_title()
	await _frames(10)
	sm.load_slot(slot)
	await _frames(20)
	world = current_scene.get_node_or_null("World")
	print("rechargé : ", world.family.display_name() if world else current_scene.name,
			" ; Mouz à l'étage ", world.characters[0].level if world else -1)
	sm.go_to_title()
	await _frames(5)
	sm.delete_slot(slot)
	quit()


func _frames(count: int) -> void:
	for i in count:
		await process_frame
