extends SceneTree
## Construit les pièces toutes faites de l'outil Pièces (data/catalog/pieces/*.tres) :
##   godot --headless --script tools/construire_pieces.gd
## Chaque pièce est un petit terrain : murs tout autour, porte en bas, meubles en collection Nature.

const PIECES_DIR := "res://data/catalog/pieces/%s.tres"
const H := Edges.HORIZONTAL
const V := Edges.VERTICAL


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://data/catalog/pieces")
	var pieces := [
		[&"cuisine", "Cuisine équipée", "Frigo, cuisinière, plan de travail, table et deux chaises.", cuisine()],
		[&"salle_de_bain", "Salle de bain", "Lavabo, douche et toilettes.", salle_de_bain()],
		[&"chambre", "Chambre", "Grand lit, table de nuit, lampe et commode.", chambre()],
		[&"salon", "Salon", "Canapé face à la télé, table basse, fauteuil et plante.", salon()],
		[&"coin_jardin", "Coin jardin", "Terrasse, salon de jardin, barbecue et fleurs (sans murs).", coin_jardin()],
	]
	for entry in pieces:
		var piece := PieceDefinition.new()
		piece.id = entry[0]
		piece.display_name = entry[1]
		piece.description = entry[2]
		piece.lot = entry[3]
		_check(entry[0], piece.lot)
		print("%s : %s (%d Mz)" % [entry[0], error_string(ResourceSaver.save(piece, PIECES_DIR % entry[0])), piece.price()])
	quit()


func cuisine() -> Lot:
	var b := HouseBuilder.new(&"sauge", &"nature", Vector2i(6, 4))
	b.room(Rect2i(0, 0, 6, 4), &"carrelage")
	b.door(Vector3i(2, 4, H)).window(Vector3i(4, 0, H))
	b.put(&"frigo", Vector2i(0, 0), 2).put(&"cuisiniere", Vector2i(1, 0), 2).put(&"plan_travail", Vector2i(2, 0), 2)
	b.put(&"table", Vector2i(3, 2)).put(&"chaise", Vector2i(5, 2), 3).put(&"chaise", Vector2i(5, 3), 3)
	return b.build()


func salle_de_bain() -> Lot:
	var b := HouseBuilder.new(&"sauge", &"nature", Vector2i(4, 3))
	b.room(Rect2i(0, 0, 4, 3), &"faience")
	b.door(Vector3i(1, 3, H))
	b.put(&"lavabo", Vector2i(0, 0), 2).put(&"douche", Vector2i(1, 0), 2).put(&"toilettes", Vector2i(3, 0), 2)
	return b.build()


func chambre() -> Lot:
	var b := HouseBuilder.new(&"sauge", &"nature", Vector2i(5, 4))
	b.room(Rect2i(0, 0, 5, 4), &"moquette")
	b.door(Vector3i(2, 4, H)).window(Vector3i(3, 0, H))
	b.put(&"lit", Vector2i(0, 0), 2).put(&"table_nuit", Vector2i(2, 0), 2).put(&"lampe_pied", Vector2i(4, 0), 2)
	b.put(&"commode", Vector2i(3, 3), 0)
	return b.build()


func salon() -> Lot:
	var b := HouseBuilder.new(&"sauge", &"nature", Vector2i(6, 5))
	b.room(Rect2i(0, 0, 6, 5), &"parquet")
	b.door(Vector3i(5, 5, H)).window(Vector3i(4, 0, H), true)
	b.put(&"tele", Vector2i(1, 0), 2).put(&"plante", Vector2i(0, 0), 2)
	b.put(&"table_basse", Vector2i(1, 2), 0).put(&"canape", Vector2i(1, 3), 0).put(&"fauteuil", Vector2i(5, 2), 3)
	return b.build()


func coin_jardin() -> Lot:
	var b := HouseBuilder.new(&"sauge", &"nature", Vector2i(5, 3))
	var terrace: FloorDefinition = Catalog.find(Catalog.FLOORS, &"terrasse")
	for y in 3:
		for x in 5:
			var placed := PlacedFloor.new()
			placed.definition = terrace
			placed.price = terrace.price_per_cell
			b.lot.floors[Vector2i(x, y)] = placed
	b.put(&"salon_jardin", Vector2i(0, 0)).put(&"barbecue", Vector2i(3, 0), 2).put(&"massif_fleurs", Vector2i(3, 2), 2)
	return b.build()


## Prévient si deux objets solides se chevauchent ou sortent de la pièce.
func _check(id: StringName, lot: Lot) -> void:
	var objects := lot.objects
	for i in objects.size():
		var a: PlacedObject = objects[i]
		if not Rect2i(Vector2i.ZERO, lot.size).encloses(a.footprint()):
			print("  %s : %s hors de la pièce" % [id, a.definition.id])
		for j in range(i + 1, objects.size()):
			var other: PlacedObject = objects[j]
			if a.definition.blocks_movement and other.definition.blocks_movement and a.footprint().intersects(other.footprint()):
				print("  %s : %s et %s se chevauchent" % [id, a.definition.id, other.definition.id])
