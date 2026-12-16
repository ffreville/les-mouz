extends "res://tests/test_case.gd"
## Beauté des pièces (note, étiquette, prix de la maison) et jugement des visiteurs.


func run() -> void:
	await new_game()
	var world := await open_plot("lilas_3")
	check(world != null, "la maison s'ouvre")
	if world == null:
		return
	var rooms: Array = world.beauty.rooms(0)
	check(rooms.size() >= 3, "les pièces du rez-de-chaussée sont reconnues")
	for room in rooms:
		var score: float = room["eval"]["score"]
		check(score >= 0.0 and score <= 100.0, "une note entre 0 et 100 (%.0f)" % score)
		check(room["eval"]["label"] != "", "chaque pièce a son étiquette")
	var house := RoomBeauty.house_score(world.lot)
	check(house >= 0.0 and house <= 100.0, "la maison a une note (%.0f)" % house)
	var factor := RoomBeauty.price_factor(world.lot)
	check(factor >= 0.8 and factor <= 1.3, "le prix dépend de la beauté dans les limites (×%.2f)" % factor)

	# Une lampe de plus dans une pièce ne fait pas baisser sa note.
	var room: Dictionary = rooms[0]
	var before: float = room["eval"]["score"]
	var lamp: SmartObjectDefinition = load("res://data/catalog/objects/lampe_pied.tres")
	var funds: int = node("Wallet").funds
	for cell in room["cells"]:
		if world.editor.buy_object(lamp, cell, 0, lamp.default_collection()):
			break
	world.beauty.refresh()
	var after: Dictionary = world.beauty.room_at(room["cells"][0], 0)
	check(not after.is_empty() and float(after["score"]) >= before, "une lampe ne fait pas baisser la note")
	check(node("Wallet").funds <= funds, "la lampe est payée")

	# Un voisin de passage juge la maison.
	var neighbors: Array[Dictionary] = world.visits.neighbors()
	check(not neighbors.is_empty(), "des voisins peuvent venir")
	if neighbors.is_empty():
		return
	world.visits._arrive(neighbors[0]["ref"])
	await frames(3)
	check(not world.visitors.is_empty(), "le voisin arrive")
	if world.visitors.is_empty():
		return
	var judged := [-1.0]
	var on_judged := func(_visitor: Node, score: float) -> void: judged[0] = score
	node("EventBus").house_judged.connect(on_judged)
	var score := world.visits.judge(world.visitors[0])
	node("EventBus").house_judged.disconnect(on_judged)
	check(absf(score - RoomBeauty.house_score(world.lot)) < 0.01, "le voisin juge la maison d'après sa beauté")
	check(absf(judged[0] - score) < 0.01, "le jugement est annoncé")
