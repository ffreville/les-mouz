class_name RoomBeauty
extends RefCounted
## Beauté des pièces (0 à 100), calculée à partir du terrain seul (sans le monde : elle sert aussi
## au prix des maisons du quartier). Sept parts :
##
## | Part      | Points | Pour le maximum                                                     |
## |-----------|--------|---------------------------------------------------------------------|
## | espace    | 15     | 12 cases ou plus (rien sous 2 cases)                                |
## | sol       | 10     | un sol posé sur toutes les cases                                    |
## | murs      | 10     | du papier peint sur tous les murs de la pièce                       |
## | fenêtres  | 20     | une fenêtre (un segment) par 10 cases, 4 au plus                    |
## | lumière   | 10     | une lampe ou une cheminée par 15 cases, 3 au plus                   |
## | déco      | 25     | 30 Mz de déco par case, entre 150 et 1 500 Mz (meubles : un cinquième) |
## | ordre     | 10     | ni flaque (−5), ni objet en panne (−4) ou en feu (−10), pas encombrée |
##
## Une belle pièce remonte le plaisir de ceux qui y sont (voir Beauty), et une belle maison se vend
## plus cher (`price_factor`).

const PARTS := [
	[&"espace", "de l'espace", 15.0],
	[&"sol", "un sol", 10.0],
	[&"murs", "du papier peint", 10.0],
	[&"fenetres", "des fenêtres", 20.0],
	[&"lumiere", "de la lumière", 10.0],
	[&"deco", "de la déco", 25.0],
	[&"ordre", "du rangement", 10.0],
]
const FULL_AREA := 12.0
const EMPTY_AREA := 2.0
const CELLS_PER_WINDOW := 10.0
const MAX_WINDOWS := 4.0
const CELLS_PER_LAMP := 15.0
const MAX_LAMPS := 3.0
const LAMPS: Array[StringName] = [&"lampe_pied", &"lampe_chevet", &"cheminee"]
const DECO_PER_CELL := 30.0
const DECO_RANGE := Vector2(150.0, 1500.0)
## Part du prix des meubles (hors déco) qui compte comme déco.
const FURNITURE_SHARE := 0.2
## Objets qui ne comptent ni comme meubles ni comme déco.
const NOT_FURNITURE: Array[StringName] = [&"incident", &"meteo", &"souvenir", &"construire", &"lieu"]
## Au-delà de cette part de cases occupées, la pièce est encombrée.
const CLUTTER := 0.6
## Appréciations, du seuil le plus haut au plus bas.
const LABELS := [[80, "Magnifique"], [60, "Belle"], [40, "Agréable"], [20, "Simple"], [0, "Triste"]]
## Prix d'une maison : beauté moyenne de ses pièces (selon leur taille) ; 40 ne change rien,
## 100 vend 30 % plus cher, 0 vend 20 % moins cher.
const NEUTRAL := 40.0


## Toutes les pièces fermées d'un niveau (listes de cases).
static func rooms(lot: Lot, level := 0) -> Array:
	var interior := lot.interior_cells(level)
	var seen := {}
	var result: Array = []
	for cell in interior:
		if seen.has(cell):
			continue
		var room := lot.room_cells(cell, level)
		for room_cell in room:
			seen[room_cell] = true
		result.append(room)
	return result


## Note d'une pièce : { "score", "label", "hint", "parts": { part: points } }.
static func evaluate(lot: Lot, room: Array, level := 0) -> Dictionary:
	var data := lot.level(level)
	var area := float(room.size())
	var cells := {}
	for cell in room:
		cells[cell] = true
	var parts := {}
	parts[&"espace"] = 15.0 * clampf((area - EMPTY_AREA) / (FULL_AREA - EMPTY_AREA), 0.0, 1.0)
	var floored := 0
	for cell in room:
		if data.floors.has(cell):
			floored += 1
	parts[&"sol"] = 10.0 * floored / area
	var typed_room: Array[Vector2i] = []
	typed_room.assign(room)
	var faces := lot.room_wall_faces(typed_room, level)
	var papered := 0
	for edge in faces:
		if data.wallpapers.has(edge):
			papered += 1
	parts[&"murs"] = 10.0 * papered / faces.size() if not faces.is_empty() else 0.0
	var windows := 0
	for opening in data.openings:
		if opening.definition.kind != OpeningDefinition.Kind.WINDOW:
			continue
		for edge in opening.edges():
			if _bounds(edge, cells):
				windows += 1
	parts[&"fenetres"] = 20.0 * minf(windows / clampf(ceilf(area / CELLS_PER_WINDOW), 1.0, MAX_WINDOWS), 1.0)
	var lamps := 0
	var deco := 0.0
	var order := 10.0
	var covered := 0
	for placed in data.objects:
		var inside := 0
		var rect := placed.footprint()
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				if cells.has(Vector2i(x, y)):
					inside += 1
		if inside == 0:
			continue
		var definition := placed.definition
		if definition.category == &"incident":
			order -= 5.0
			continue
		if definition.blocks_movement:
			covered += inside
		if placed.is_burning():
			order -= 10.0
		elif placed.is_broken():
			order -= 4.0
		if definition.id in LAMPS:
			lamps += 1
		if definition.category == &"deco":
			deco += definition.price
		elif not definition.category in NOT_FURNITURE:
			deco += definition.price * FURNITURE_SHARE
	if covered / area > CLUTTER:
		order -= 5.0
	parts[&"lumiere"] = 10.0 * minf(lamps / clampf(ceilf(area / CELLS_PER_LAMP), 1.0, MAX_LAMPS), 1.0)
	parts[&"deco"] = 25.0 * minf(deco / clampf(area * DECO_PER_CELL, DECO_RANGE.x, DECO_RANGE.y), 1.0)
	parts[&"ordre"] = maxf(order, 0.0)
	var score := 0.0
	for part in parts:
		score += parts[part]
	score = clampf(roundf(score), 0.0, 100.0)
	return {"score": int(score), "label": label(score), "hint": hint(parts), "parts": parts}


## Ce qui manque le plus (« des fenêtres »), ou "" si la pièce est déjà presque parfaite.
static func hint(parts: Dictionary) -> String:
	var best := ""
	var best_missing := 3.0
	for spec in PARTS:
		var missing: float = spec[2] - parts.get(spec[0], 0.0)
		if missing > best_missing:
			best_missing = missing
			best = spec[1]
	return best


static func label(score: float) -> String:
	for entry in LABELS:
		if score >= entry[0]:
			return entry[1]
	return LABELS[-1][1]


## Beauté moyenne de la maison (pièces de tous les niveaux, selon leur taille) ; -1 sans pièce.
static func house_score(lot: Lot) -> float:
	var total := 0.0
	var area := 0
	for level in lot.used_levels():
		for room in rooms(lot, level):
			total += evaluate(lot, room, level)["score"] * room.size()
			area += room.size()
	return total / area if area > 0 else -1.0


## Effet de la beauté sur le prix de la maison (1 sans pièce).
static func price_factor(lot: Lot) -> float:
	var score := house_score(lot)
	if score < 0.0:
		return 1.0
	if score >= NEUTRAL:
		return 1.0 + 0.3 * (score - NEUTRAL) / (100.0 - NEUTRAL)
	return 1.0 - 0.2 * (NEUTRAL - score) / NEUTRAL


## Le segment de mur sépare la pièce de l'extérieur de la pièce.
static func _bounds(edge: Vector3i, cells: Dictionary) -> bool:
	var sides := Edges.sides(edge)
	return cells.has(sides[0]) != cells.has(sides[1])
