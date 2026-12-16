extends "res://tests/test_case.gd"
## Parcours d'une partie : nouveau quartier, emménager, visite de bienvenue, famille dans une maison
## à étage (monter l'escalier), sauvegarder, recharger.


func run() -> void:
	var saves := node("SaveManager")
	var clock := node("GameClock")
	await new_game()
	var slot: String = saves.current_slot
	var target := ""
	for plot in saves.neighborhood["plots"]:
		if plot["household"].is_empty() and plot["house_name"] != "" and int(plot["price"]) <= 20000:
			target = plot["id"]
	check(target != "", "une maison libre à moins de 20 000 Mz")
	saves.create_family_for(target)
	await frames(15)
	tree.current_scene._on_next()
	var world := await wait_world()
	check(world != null, "la maison s'ouvre après la création de la famille")
	if world == null:
		return
	check(world.family != null and world.family.display_name() != "", "la famille a un nom")
	check(world.lot.objects.size() > 0, "la maison est meublée")
	# Une heure et demie de jeu accéléré : la visite de bienvenue arrive.
	clock.set_speed(3)
	var start: float = clock.total_minutes
	while clock.total_minutes - start < 90:
		await tree.process_frame
	check(world.visitors.size() > 0, "des voisins viennent souhaiter la bienvenue")
	saves.leave_to_neighborhood(world)
	await frames(15)

	world = await open_plot("lilas_3")
	check(world != null, "la maison à étage s'ouvre")
	if world == null:
		return
	var mouz: Character = world.characters[0]
	mouz.queue.enqueue(QueuedAction.move_to(Levels.nav(Vector2i(16, 12), 1)))
	# Jeu accéléré, et assez d'images pour monter même s'il s'arrête discuter en chemin.
	clock.set_speed(3)
	for i in 20000:
		await tree.process_frame
		if mouz.queue.is_empty() and not mouz.mover.is_moving():
			break
	clock.set_speed(0)
	eq(mouz.level, 1, "le Mouz monte l'escalier")
	check(saves.save_current(world), "la partie se sauvegarde")
	saves.go_to_title()
	await frames(10)
	check(saves.load_slot(slot), "la partie se recharge")
	world = await wait_world()
	check(world != null, "la maison s'ouvre au rechargement")
	if world != null:
		eq(world.characters[0].level, 1, "le Mouz est toujours à l'étage après rechargement")
