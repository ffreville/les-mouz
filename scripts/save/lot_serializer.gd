class_name LotSerializer
extends RefCounted
## Convertit un terrain en données JSON (et inversement).
## Les éléments du catalogue sont désignés par leur `id` : la sauvegarde ne contient
## aucune ressource ni aucun script, et survit aux réorganisations de fichiers.
## Un identifiant inconnu (élément retiré du catalogue) est ignoré au chargement.


static func to_data(lot: Lot) -> Dictionary:
	var fences: Array = []
	for edge in lot.fences:
		var fence: PlacedFence = lot.fences[edge]
		fences.append({"edge": _edge(edge), "fence": String(fence.definition.id)}.merged(_purchase(fence)))
	var levels: Array = []
	for index in lot.used_levels():
		levels.append(_level_to_data(lot.level(index)))
	return {
		"size": _cell(lot.size),
		"default_floor": String(lot.default_floor.id) if lot.default_floor != null else "",
		"fences": fences,
		"pool": lot.pool.keys().map(func(cell: Vector2i) -> Dictionary: return {"cell": _cell(cell)}.merged(_purchase(lot.pool[cell]))),
		"roof": {"roof": String(lot.roof.definition.id)}.merged(_purchase(lot.roof)) if lot.roof != null else {},
		"levels": levels,
		"spawn_cells": lot.spawn_cells.map(_cell),
	}


## Un niveau : murs, sols, ouvertures, papiers peints, objets.
static func _level_to_data(lot: LotLevel) -> Dictionary:
	var walls: Array = []
	for edge in lot.walls:
		var wall: PlacedWall = lot.walls[edge]
		walls.append({"edge": _edge(edge), "style": String(wall.style.id)}.merged(_purchase(wall)))
	var floors: Array = []
	for cell in lot.floors:
		var placed: PlacedFloor = lot.floors[cell]
		floors.append({"cell": _cell(cell), "floor": String(placed.definition.id)}.merged(_purchase(placed)))
	var openings: Array = []
	for opening in lot.openings:
		openings.append({
			"edge": _edge(opening.edge), "opening": String(opening.definition.id),
			"swing_positive": opening.swing_positive, "hinge_flipped": opening.hinge_flipped,
		}.merged(_purchase(opening)))
	var wallpapers: Array = []
	for edge in lot.wallpapers:
		var paper: PlacedWallpaper = lot.wallpapers[edge]
		wallpapers.append({"edge": _edge(edge), "wallpaper": String(paper.definition.id)}.merged(_purchase(paper)))
	var objects: Array = []
	for placed in lot.objects:
		objects.append({
			"cell": _cell(placed.cell), "object": String(placed.definition.id), "rotation": placed.rotation,
			"style": String(placed.get_collection()), "on": placed.switched_on,
			"wear": snappedf(placed.wear, 0.01), "repair_at": placed.repair_at,
			"growth": snappedf(placed.growth, 0.01), "water": snappedf(placed.water, 0.01),
			"fire": snappedf(placed.fire, 0.01), "since": placed.since,
		}.merged(_purchase(placed)))
		if placed.label != "":
			objects[-1]["label"] = placed.label
	return {"walls": walls, "floors": floors, "openings": openings, "wallpapers": wallpapers, "objects": objects}


static func from_data(data: Dictionary) -> Lot:
	var lot := Lot.new()
	lot.size = _to_cell(data.get("size", [30, 20]))
	lot.default_floor = Catalog.find(Catalog.FLOORS, StringName(data.get("default_floor", "herbe")))
	for entry in data.get("fences", []):
		var fence_definition := Catalog.find(Catalog.FENCES, StringName(entry.get("fence", ""))) as FenceDefinition
		if _known(fence_definition, entry, "fence"):
			var fence := PlacedFence.new()
			fence.definition = fence_definition
			_restore_purchase(fence, entry)
			lot.fences[_to_edge(entry["edge"])] = fence
	for entry in data.get("pool", []):
		var water := PlacedPool.new()
		_restore_purchase(water, entry)
		lot.pool[_to_cell(entry["cell"])] = water
	var roof_entry: Dictionary = data.get("roof", {})
	if not roof_entry.is_empty():
		var roof_definition := Catalog.find(Catalog.ROOFS, StringName(roof_entry.get("roof", ""))) as RoofDefinition
		if _known(roof_definition, roof_entry, "roof"):
			lot.roof = PlacedRoof.new()
			lot.roof.definition = roof_definition
			_restore_purchase(lot.roof, roof_entry)
	# Avant les étages, le terrain gardait son unique niveau à la racine.
	var levels: Array = data.get("levels", [data])
	for index in levels.size():
		_level_from_data(lot.level(index), levels[index])
	var spawns: Array[Vector2i] = []
	for cell in data.get("spawn_cells", []):
		spawns.append(_to_cell(cell))
	if not spawns.is_empty():
		lot.spawn_cells = spawns
	return lot


## Remplit un niveau depuis ses données.
static func _level_from_data(lot: LotLevel, data: Dictionary) -> void:
	for entry in data.get("walls", []):
		var style := Catalog.find(Catalog.WALLS, StringName(entry.get("style", ""))) as WallStyleDefinition
		if _known(style, entry, "style"):
			var wall := PlacedWall.new()
			wall.style = style
			_restore_purchase(wall, entry)
			lot.walls[_to_edge(entry["edge"])] = wall
	for entry in data.get("floors", []):
		var definition := Catalog.find(Catalog.FLOORS, StringName(entry.get("floor", ""))) as FloorDefinition
		if _known(definition, entry, "floor"):
			var placed := PlacedFloor.new()
			placed.definition = definition
			_restore_purchase(placed, entry)
			lot.floors[_to_cell(entry["cell"])] = placed
	for entry in data.get("openings", []):
		var definition := Catalog.find(Catalog.OPENINGS, StringName(entry.get("opening", ""))) as OpeningDefinition
		if _known(definition, entry, "opening"):
			var opening := PlacedOpening.new()
			opening.definition = definition
			opening.edge = _to_edge(entry["edge"])
			opening.swing_positive = bool(entry.get("swing_positive", true))
			opening.hinge_flipped = bool(entry.get("hinge_flipped", false))
			_restore_purchase(opening, entry)
			lot.openings.append(opening)
	for entry in data.get("wallpapers", []):
		var paper_definition := Catalog.find(Catalog.WALLPAPERS, StringName(entry.get("wallpaper", ""))) as WallpaperDefinition
		if _known(paper_definition, entry, "wallpaper"):
			var paper := PlacedWallpaper.new()
			paper.definition = paper_definition
			_restore_purchase(paper, entry)
			lot.wallpapers[_to_edge(entry["edge"])] = paper
	for entry in data.get("objects", []):
		var definition := Catalog.find(Catalog.OBJECTS, StringName(entry.get("object", ""))) as SmartObjectDefinition
		if _known(definition, entry, "object"):
			var placed := PlacedObject.new()
			placed.definition = definition
			placed.cell = _to_cell(entry["cell"])
			placed.rotation = int(entry.get("rotation", 0)) % 4
			placed.collection = StringName(entry.get("style", ""))
			placed.switched_on = bool(entry.get("on", false))
			placed.wear = float(entry.get("wear", 0.0))
			placed.repair_at = float(entry.get("repair_at", 0.0))
			placed.growth = float(entry.get("growth", 100.0))
			placed.water = float(entry.get("water", 100.0))
			placed.fire = float(entry.get("fire", 0.0))
			placed.since = float(entry.get("since", 0.0))
			placed.label = String(entry.get("label", ""))
			_restore_purchase(placed, entry)
			lot.objects.append(placed)


static func _purchase(item: Purchase) -> Dictionary:
	return {"price": item.price, "day": item.bought_day}


static func _restore_purchase(item: Purchase, entry: Dictionary) -> void:
	item.price = int(entry.get("price", 0))
	item.bought_day = int(entry.get("day", 1))


static func _known(definition: Resource, entry: Dictionary, key: String) -> bool:
	if definition == null:
		push_warning("Sauvegarde : élément inconnu ignoré (%s = %s)" % [key, entry.get(key, "?")])
	return definition != null


static func _cell(cell: Vector2i) -> Array:
	return [cell.x, cell.y]


static func _edge(edge: Vector3i) -> Array:
	return [edge.x, edge.y, edge.z]


static func _to_cell(value: Array) -> Vector2i:
	return Vector2i(int(value[0]), int(value[1]))


static func _to_edge(value: Array) -> Vector3i:
	return Vector3i(int(value[0]), int(value[1]), int(value[2]))
