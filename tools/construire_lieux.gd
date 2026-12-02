extends SceneTree
## Construit les lieux publics du quartier (data/quartier/lieux/*.tres) et les range dans
## data/quartier/quartier.tres (sans toucher aux maisons) :
##   godot --headless --script tools/construire_lieux.gd
## Terrains de 30 × 20, la rue en bas, comme les maisons (voir tools/construire_quartier.gd).

const PLACES_DIR := "res://data/quartier/lieux/%s.tres"
const NEIGHBORHOOD := "res://data/quartier/quartier.tres"
const H := Edges.HORIZONTAL
const V := Edges.VERTICAL


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://data/quartier/lieux")
	var places := [
		[&"place_epicerie", "1 place des Tilleuls", "L'Épicerie du coin", &"epicerie", epicerie()],
		[&"place_cafe", "2 place des Tilleuls", "Le Café des Lilas", &"cafe", cafe()],
		[&"place_parc", "3 place des Tilleuls", "Le Parc et son marché", &"parc", parc()],
	]
	var neighborhood: NeighborhoodDefinition = load(NEIGHBORHOOD)
	neighborhood.public_places.clear()
	for entry in places:
		var lot: Lot = entry[4]
		_check(entry[0], lot)
		print("%s : %s" % [entry[0], error_string(ResourceSaver.save(lot, PLACES_DIR % entry[3]))])
		var plot := PlotDefinition.new()
		plot.id = entry[0]
		plot.address = entry[1]
		plot.house_name = entry[2]
		plot.public = entry[3]
		plot.lot = load(PLACES_DIR % entry[3])
		neighborhood.public_places.append(plot)
	print("quartier : %s" % error_string(ResourceSaver.save(neighborhood, NEIGHBORHOOD)))
	quit()


## L'épicerie : une grande salle carrelée bordée de rayons.
func epicerie() -> Lot:
	var b := HouseBuilder.new(&"brique", &"nature")
	b.room(Rect2i(6, 4, 18, 10), &"carrelage")
	b.door(Vector3i(14, 14, H)).window(Vector3i(8, 14, H), true).window(Vector3i(19, 14, H), true)
	for x in [8, 11, 17, 20]:
		b.put(&"rayon", Vector2i(x, 4), 2).put(&"rayon", Vector2i(x, 8), 2)
	b.put(&"rayon", Vector2i(13, 4), 2)
	b.put(&"plante", Vector2i(22, 12)).put(&"poubelle", Vector2i(7, 12))
	b.put(&"arbre", Vector2i(2, 13)).put(&"arbre", Vector2i(26, 3)).put(&"massif_fleurs", Vector2i(18, 16), 2)
	b.roof(&"tuiles")
	return b.spawn([Vector2i(14, 17), Vector2i(15, 17)]).build()


## Le café : comptoir à café, tables et chaises, musique, et une terrasse sur la rue.
func cafe() -> Lot:
	var b := HouseBuilder.new(&"prune", &"retro")
	b.room(Rect2i(6, 3, 18, 10), &"parquet_fonce")
	b.door(Vector3i(14, 13, H)).window(Vector3i(8, 13, H), true).window(Vector3i(19, 13, H), true)
	b.put(&"machine_cafe", Vector2i(7, 3), 2).put(&"machine_cafe", Vector2i(8, 3), 2).put(&"plan_travail", Vector2i(9, 3), 2)
	b.put(&"piano", Vector2i(19, 3), 2).put(&"chaine_hifi", Vector2i(22, 3), 2)
	b.put(&"table", Vector2i(8, 6)).put(&"chaise", Vector2i(7, 6), 1).put(&"chaise", Vector2i(10, 7), 3)
	b.put(&"table", Vector2i(16, 6)).put(&"chaise", Vector2i(15, 6), 1).put(&"chaise", Vector2i(18, 7), 3)
	b.put(&"table_jeux", Vector2i(8, 10)).put(&"table_jeux", Vector2i(19, 9))
	b.put(&"plante", Vector2i(22, 11)).put(&"plante", Vector2i(6, 12))
	_paint(b.lot, Rect2i(6, 14, 18, 2), &"terrasse")
	b.put(&"salon_jardin", Vector2i(8, 14), 0, &"nature").put(&"salon_jardin", Vector2i(19, 14), 0, &"nature")
	b.roof(&"ardoise")
	return b.spawn([Vector2i(14, 17), Vector2i(15, 17)]).build()


## Le parc : allées de gravier, arbres et fleurs, jeux, et les étals du marché le long de l'allée.
func parc() -> Lot:
	var b := HouseBuilder.new(&"sauge", &"nature")
	_paint(b.lot, Rect2i(0, 14, 30, 2), &"gravier")
	_paint(b.lot, Rect2i(14, 2, 2, 12), &"gravier")
	for x in [3, 6, 20, 23]:
		b.put(&"etal", Vector2i(x, 12), 2)
	b.put(&"arbre", Vector2i(2, 2)).put(&"arbre", Vector2i(25, 2)).put(&"arbre", Vector2i(2, 7)).put(&"arbre", Vector2i(25, 7))
	b.put(&"arbre", Vector2i(10, 3)).put(&"arbre", Vector2i(18, 3))
	b.put(&"massif_fleurs", Vector2i(6, 3), 2).put(&"massif_fleurs", Vector2i(21, 3), 2)
	b.put(&"massif_fleurs", Vector2i(11, 16), 2).put(&"massif_fleurs", Vector2i(17, 16), 2)
	b.put(&"balancoire", Vector2i(6, 8), 2).put(&"salon_jardin", Vector2i(10, 8)).put(&"salon_jardin", Vector2i(18, 8))
	b.put(&"hamac", Vector2i(21, 9), 2).put(&"telescope", Vector2i(16, 5), 2).put(&"poubelle", Vector2i(13, 13))
	return b.spawn([Vector2i(14, 17), Vector2i(15, 17)]).build()


## Un sol posé sans murs (allées, terrasse).
func _paint(lot: Lot, rect: Rect2i, floor_id: StringName) -> void:
	var definition: FloorDefinition = Catalog.find(Catalog.FLOORS, floor_id)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var placed := PlacedFloor.new()
			placed.definition = definition
			placed.price = definition.price_per_cell
			lot.floors[Vector2i(x, y)] = placed


## Prévient si deux objets solides se chevauchent ou sortent du terrain.
func _check(id: StringName, lot: Lot) -> void:
	var objects := lot.objects
	for i in objects.size():
		var a: PlacedObject = objects[i]
		if not Rect2i(Vector2i.ZERO, lot.size).encloses(a.footprint()):
			print("  %s : %s hors du terrain" % [id, a.definition.id])
		for j in range(i + 1, objects.size()):
			var other: PlacedObject = objects[j]
			if a.definition.blocks_movement and other.definition.blocks_movement and a.footprint().intersects(other.footprint()):
				print("  %s : %s et %s se chevauchent" % [id, a.definition.id, other.definition.id])
