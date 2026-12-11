class_name LotPiece
extends RefCounted
## Un morceau de maison : murs, sols, portes et fenêtres, papiers peints et objets d'une zone
## rectangulaire, en coordonnées relatives (la case (0, 0) est le coin haut-gauche de la zone).
## Il sert à copier, déplacer ou revendre une zone (outil Sélection), et aux pièces toutes faites
## (outil Pièces). Il se tourne d'un quart de tour (`rotated`).
## Les escaliers ne sont pas emportés : ils relient deux niveaux et restent où ils sont.

## Taille en cases.
var size := Vector2i.ONE
var walls: Dictionary[Vector3i, PlacedWall] = {}
var floors: Dictionary[Vector2i, PlacedFloor] = {}
var openings: Array[PlacedOpening] = []
var wallpapers: Dictionary[Vector3i, PlacedWallpaper] = {}
var objects: Array[PlacedObject] = []


func is_empty() -> bool:
	return walls.is_empty() and floors.is_empty() and openings.is_empty() and objects.is_empty()


## Ce que contient la zone `rect` du niveau `level` : murs sur les arêtes de la zone (bord compris),
## sols, ouvertures dont tous les segments sont dans la zone, objets entièrement dedans.
## Les éléments sont copiés (les originaux ne changent pas).
static func from_area(level: LotLevel, rect: Rect2i) -> LotPiece:
	var piece := LotPiece.new()
	piece.size = rect.size
	var origin := rect.position
	for edge in level.walls:
		if _edge_inside(edge, rect):
			piece.walls[_shift_edge(edge, -origin)] = level.walls[edge].duplicate()
	for edge in level.wallpapers:
		if _edge_inside(edge, rect):
			piece.wallpapers[_shift_edge(edge, -origin)] = level.wallpapers[edge].duplicate()
	for cell in level.floors:
		if rect.has_point(cell):
			piece.floors[cell - origin] = level.floors[cell].duplicate()
	for opening in level.openings:
		if _opening_inside(opening, rect):
			var copy: PlacedOpening = opening.duplicate()
			copy.edge = _shift_edge(opening.edge, -origin)
			piece.openings.append(copy)
	for placed in level.objects:
		if rect.encloses(placed.footprint()) and not placed.definition.is_stairs and Catalog.is_sold(placed.definition):
			var copy: PlacedObject = placed.duplicate()
			copy.cell = placed.cell - origin
			piece.objects.append(copy)
	return piece


## Tout le rez-de-chaussée d'un petit terrain (pièces toutes faites).
static func from_lot(lot: Lot) -> LotPiece:
	return from_area(lot.level(0), Rect2i(Vector2i.ZERO, lot.size))


## Ce que coûte le morceau au prix du catalogue (copie ou pièce toute faite).
func price() -> int:
	var total := 0
	for wall in walls.values():
		total += wall.style.price_per_segment
	for placed in floors.values():
		total += placed.definition.price_per_cell
	for opening in openings:
		total += opening.definition.price
	for paper in wallpapers.values():
		total += paper.definition.price_per_segment
	for placed in objects:
		total += placed.definition.price
	return total


## Le morceau tourné d'un quart de tour dans le sens horaire.
func rotated() -> LotPiece:
	var turned := LotPiece.new()
	var h := size.y
	turned.size = Vector2i(size.y, size.x)
	for edge in walls:
		turned.walls[_turn_edge(edge, h)] = walls[edge]
	for edge in wallpapers:
		# Le papier peint habille la face sud d'un mur horizontal : il ne suit pas un mur devenu vertical.
		var new_edge := _turn_edge(edge, h)
		if new_edge.z == Edges.HORIZONTAL:
			turned.wallpapers[new_edge] = wallpapers[edge]
	for cell in floors:
		turned.floors[Vector2i(h - 1 - cell.y, cell.x)] = floors[cell]
	for opening in openings:
		var copy: PlacedOpening = opening.duplicate()
		var width := opening.definition.width_segments
		if opening.edge.z == Edges.HORIZONTAL:
			copy.edge = Vector3i(h - opening.edge.y, opening.edge.x, Edges.VERTICAL)
			copy.swing_positive = not opening.swing_positive
		else:
			copy.edge = Vector3i(h - opening.edge.y - width, opening.edge.x, Edges.HORIZONTAL)
		turned.openings.append(copy)
	for placed in objects:
		var copy: PlacedObject = placed.duplicate()
		var rect := placed.footprint()
		copy.cell = Vector2i(h - rect.position.y - rect.size.y, rect.position.x)
		copy.rotation = (placed.rotation + 1) % 4
		turned.objects.append(copy)
	return turned


# --- Arêtes ---------------------------------------------------------------------------------

## Vrai si l'arête est dans la zone, bord compris.
static func _edge_inside(edge: Vector3i, rect: Rect2i) -> bool:
	if edge.z == Edges.HORIZONTAL:
		return edge.x >= rect.position.x and edge.x < rect.end.x and edge.y >= rect.position.y and edge.y <= rect.end.y
	return edge.x >= rect.position.x and edge.x <= rect.end.x and edge.y >= rect.position.y and edge.y < rect.end.y


static func _opening_inside(opening: PlacedOpening, rect: Rect2i) -> bool:
	for i in opening.definition.width_segments:
		if not _edge_inside(Edges.next_along(opening.edge, i), rect):
			return false
	return true


static func shift_edge(edge: Vector3i, offset: Vector2i) -> Vector3i:
	return _shift_edge(edge, offset)


static func _shift_edge(edge: Vector3i, offset: Vector2i) -> Vector3i:
	return Vector3i(edge.x + offset.x, edge.y + offset.y, edge.z)


## Un quart de tour horaire dans un morceau de hauteur `h` : le point (x, y) va en (h − y, x).
static func _turn_edge(edge: Vector3i, h: int) -> Vector3i:
	if edge.z == Edges.HORIZONTAL:
		return Vector3i(h - edge.y, edge.x, Edges.VERTICAL)
	return Vector3i(h - edge.y - 1, edge.x, Edges.HORIZONTAL)
