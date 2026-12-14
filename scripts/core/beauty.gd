class_name Beauty
extends Node2D
## Beauté des pièces dans la partie (enfant du monde, voir RoomBeauty pour le calcul) :
##  - en Construire et Acheter, chaque pièce du niveau regardé porte une étiquette avec sa note,
##    son appréciation et ce qui lui manque le plus ; elle se met à jour à chaque changement ;
##  - en Vivre, un Mouz dans une pièce gagne ou perd du plaisir selon sa beauté
##    (`(note − 40) / 20` points par heure : −2 dans une pièce triste, +3 dans une magnifique).

const NEUTRAL := 40.0
const PLEASURE_SPAN := 20.0
## Étiquette : taille à l'écran, quel que soit le zoom.
const FONT_SIZE := 13
const HINT_SIZE := 11
const PADDING := Vector2(9, 5)

var world: World
## Par niveau : liste de { "cells": Array, "center": Vector2, "eval": Dictionary }.
var _rooms: Dictionary[int, Array] = {}
## Par niveau : case -> index de la pièce.
var _by_cell: Dictionary[int, Dictionary] = {}
var _font := HudTheme.font(HudTheme.NUNITO, 800)
var _font_light := HudTheme.font(HudTheme.NUNITO, 600)


func setup(p_world: World) -> void:
	world = p_world
	z_index = World.LEVEL_Z * Levels.COUNT + 6
	refresh()
	EventBus.lot_changed.connect(refresh)
	GameMode.mode_changed.connect(func(_mode: int) -> void: queue_redraw())
	EventBus.view_level_changed.connect(func(_level: int) -> void: queue_redraw())
	GameClock.ticked.connect(_on_ticked)


## Recalcule toutes les pièces (le terrain a changé).
func refresh() -> void:
	if world == null:
		return
	_rooms.clear()
	_by_cell.clear()
	var cell_size := float(world.lot.cell_size)
	for level in world.lot.used_levels():
		var list: Array = []
		var index := {}
		for room in RoomBeauty.rooms(world.lot, level):
			var sum := Vector2.ZERO
			for cell in room:
				sum += Vector2(cell)
				index[cell] = list.size()
			var center: Vector2 = (sum / room.size() + Vector2(0.5, 0.5)) * cell_size
			list.append({"cells": room, "center": center, "eval": RoomBeauty.evaluate(world.lot, room, level)})
		_rooms[level] = list
		_by_cell[level] = index
	queue_redraw()


## La note de la pièce où se trouve cette case ({} dehors).
func room_at(cell: Vector2i, level := 0) -> Dictionary:
	var index: Dictionary = _by_cell.get(level, {})
	if not index.has(cell):
		return {}
	return _rooms[level][index[cell]]["eval"]


## Les cases de la pièce où se trouve cette case ({} dehors), en dictionnaire case -> vrai.
func room_cells_at(cell: Vector2i, level := 0) -> Dictionary:
	var index: Dictionary = _by_cell.get(level, {})
	if not index.has(cell):
		return {}
	var room: Dictionary = _rooms[level][index[cell]]
	if not room.has("set"):
		var cells := {}
		for room_cell in room["cells"]:
			cells[room_cell] = true
		room["set"] = cells
	return room["set"]


## Toutes les pièces d'un niveau ({ "cells", "center", "eval" }).
func rooms(level := 0) -> Array:
	return _rooms.get(level, [])


func _on_ticked(game_minutes: float) -> void:
	if not is_inside_tree() or game_minutes <= 0.0:
		return
	for character in world.characters:
		if character.is_away():
			continue
		var room := room_at(Levels.flat(character.get_cell()), character.level)
		if room.is_empty():
			continue
		var rate := (float(room["score"]) - NEUTRAL) / PLEASURE_SPAN
		character.needs.change(&"plaisir", rate * game_minutes / 60.0, false)


func _process(_delta: float) -> void:
	# Les étiquettes gardent leur taille à l'écran : on les redessine quand le zoom change.
	if not GameMode.is_live():
		queue_redraw()


func _draw() -> void:
	if GameMode.is_live() or world == null:
		return
	var zoom := world.camera.zoom.x if world.camera != null else 1.0
	for room in rooms(world.view_level):
		_draw_tag(room, 1.0 / maxf(zoom, 0.01))


func _draw_tag(room: Dictionary, scale: float) -> void:
	var evaluation: Dictionary = room["eval"]
	var title := "%d · %s" % [evaluation["score"], evaluation["label"]]
	var hint: String = evaluation["hint"]
	var hint_text := ("+ " + hint) if hint != "" else "Rien à redire"
	var title_size := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var hint_size := _font_light.get_string_size(hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, HINT_SIZE)
	var dot := 10.0
	var width := maxf(title_size.x + dot + 6.0, hint_size.x) + PADDING.x * 2.0
	var height := title_size.y + hint_size.y + PADDING.y * 2.0
	draw_set_transform(room["center"], 0.0, Vector2.ONE * scale)
	var rect := Rect2(Vector2(-width / 2.0, -height / 2.0), Vector2(width, height))
	draw_style_box(HudTheme.box(Color(Palette.PAPIER, 0.94), 10, Palette.CONTOUR, 2), rect)
	var color := _color(evaluation["score"])
	var top := rect.position + PADDING
	draw_circle(top + Vector2(dot / 2.0, title_size.y / 2.0 + 1.0), dot / 2.0, color)
	draw_string(_font, top + Vector2(dot + 6.0, _font.get_ascent(FONT_SIZE)), title,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.ENCRE)
	draw_string(_font_light, top + Vector2(0, title_size.y + _font_light.get_ascent(HINT_SIZE)), hint_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, HINT_SIZE, Palette.ENCRE_DOUCE)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Pastille : rouge (triste) → orange → vert (magnifique).
static func _color(score: int) -> Color:
	if score >= 60:
		return Palette.GAIN
	if score >= 40:
		return Color("#7DB36A")
	if score >= 20:
		return Palette.ACCENT
	return Palette.CRITIQUE
