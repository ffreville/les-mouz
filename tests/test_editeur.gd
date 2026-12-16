extends "res://tests/test_case.gd"
## Limites de l'éditeur : murs qui portent l'étage, escalier en service.


func run() -> void:
	await new_game()
	var world := await open_plot("lilas_3")
	check(world != null, "la maison à étage s'ouvre")
	if world == null:
		return
	var editor := world.editor
	world.set_view_level(0)

	# Murs porteurs : certains murs du rez-de-chaussée sont refusés, d'autres restent libres.
	var carrying: Array[Vector3i] = []
	var free := 0
	for edge in world.lot.level(0).walls.keys():
		var quote := editor.quote_demolish([edge] as Array[Vector3i])
		if quote["reason"] == LotEditor.CARRIES_FLOOR:
			carrying.append(edge)
		elif quote["valid"]:
			free += 1
	check(not carrying.is_empty(), "des murs portent l'étage du dessus")
	check(free > 0, "les autres murs se démolissent toujours")
	if not carrying.is_empty():
		check(not editor.demolish_walls([carrying[0]] as Array[Vector3i]), "un mur porteur ne se démolit pas")
		check(world.lot.has_wall(carrying[0], 0), "le mur porteur reste en place")

	# À l'étage, rien n'est porté : tous les murs se démolissent.
	world.set_view_level(1)
	var upper_refused := 0
	for edge in world.lot.level(1).walls.keys():
		if editor.quote_demolish([edge] as Array[Vector3i])["reason"] != "":
			upper_refused += 1
	eq(upper_refused, 0, "aucun mur du dernier étage n'est porteur")

	# Escalier : on ne le retire pas avec un Mouz seul en haut.
	world.set_view_level(0)
	var stairs: Array = world.lot.stairs_on(0)
	check(not stairs.is_empty(), "la maison a un escalier")
	if stairs.is_empty():
		return
	var mouz: Character = world.characters[world.characters.size() - 1]
	var upstairs: Vector2i = world.lot.level(1).floors.keys()[0]
	mouz.set_level(1)
	mouz.position = world.navigation.cell_to_world(Levels.nav(upstairs, 1))
	await frames(3)
	world.set_view_level(0)
	var problem := editor.stairs_removal_problem(stairs[0])
	check(problem != "" and mouz.get_display_name() in problem, "l'escalier est refusé, Mouz nommé (%s)" % problem)
	check(not editor.sell_object(stairs[0]), "l'escalier ne se revend pas")
	check(stairs[0] in world.lot.level(0).objects, "l'escalier reste en place")
	mouz.set_level(0)
	mouz.position = world.navigation.cell_to_world(world.navigation.nearest_walkable(world.lot.spawn_cells[0]))
	await frames(3)
	eq(editor.stairs_removal_problem(stairs[0]), "", "personne en haut : l'escalier peut partir")
