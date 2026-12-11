class_name PieceController
extends Node2D
## Un morceau de maison en main (voir LotPiece) : la copie ou le déplacement d'une zone (outil
## Sélection), ou une pièce toute faite (outil Pièces).
##  - l'aperçu suit la souris (ou le doigt, un peu au-dessus de lui) ; R le tourne d'un quart de tour ;
##  - clic pour le poser (une copie ou une pièce se paie ; un déplacement est gratuit) ;
##  - clic droit ou Échap pour le lâcher.
## Au doigt, la barre de placement (PlacementBar) tourne, pose ou lâche.

## On prend un morceau en main (`holding`) ou on le lâche.
signal holding_changed(holding: bool)

const FINGER_OFFSET := 56.0
## Brief n° 12 : la pièce en main est dessinée à 85 %, soulevée de LIFT px au-dessus de son ombre.
const GHOST_ALPHA := 0.85
const LIFT := 6.0
const TURN_ICON := preload("res://assets/icons/white/tourner.svg")

var editor: LotEditor
var _piece: LotPiece
## Zone d'origine d'un déplacement (vide pour une copie ou une pièce toute faite), et son niveau.
var _moving := Rect2i()
var _moving_level := 0
## Nom affiché (« Copie », « Déplacement », nom de la pièce).
var _label := ""
var _origin := Vector2i.ZERO
var _pointer := Vector2.ZERO


func setup(p_editor: LotEditor) -> void:
	editor = p_editor
	GameMode.mode_changed.connect(func(_mode: int) -> void: drop())
	EventBus.view_level_changed.connect(func(_level: int) -> void:
		# Un déplacement se repose au même niveau.
		if _moving.has_area():
			drop())


func is_busy() -> bool:
	return _piece != null


## Prend un morceau en main. `moving` : la zone qu'on déplace (vide : copie achetée).
func hold(piece: LotPiece, label: String, moving := Rect2i()) -> void:
	if piece == null or piece.is_empty():
		return
	_piece = piece
	_label = label
	_moving = moving
	_moving_level = editor.level_index
	if Device.mobile:
		_track(editor.world.camera.get_screen_center_position())
	elif moving.has_area():
		# Le déplacement part de là où est la zone.
		_origin = moving.position
	else:
		_track(_pointer)
	_update()
	holding_changed.emit(true)


# --- Barre de placement (même interface que BuyController) ----------------------------------

func turn() -> void:
	if _piece == null:
		return
	var center := Vector2(_origin) + Vector2(_piece.size) / 2.0
	_piece = _piece.rotated()
	_origin = Vector2i((center - Vector2(_piece.size) / 2.0).round())
	_update()


func place() -> void:
	if _piece == null:
		return
	if editor.paste_piece(_piece, _origin, _moving):
		Sfx.play(&"construire")
		# Une copie ou une pièce reste en main pour en poser une autre ; un déplacement est fini.
		if _moving.has_area() or not Wallet.can_afford(_piece.price()):
			drop()
		else:
			_update()
	else:
		Sfx.play(&"erreur")
		_update()


func drop() -> void:
	if _piece == null:
		return
	_piece = null
	_moving = Rect2i()
	EventBus.cost_preview_changed.emit("", 0)
	queue_redraw()
	holding_changed.emit(false)


func sell_moving() -> void:
	pass


func is_moving() -> bool:
	return false


# --- Entrées --------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = make_input_local(event).position
	if _piece == null:
		return
	if event is InputEventMouseMotion:
		if Touch.is_touch(event):
			_track(_pointer - Vector2(0, FINGER_OFFSET / maxf(get_canvas_transform().get_scale().x, 0.01)))
		else:
			_track(_pointer)
		_update()
		return
	if event.is_action_pressed("ui_cancel"):
		drop()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_R:
		turn()
		get_viewport().set_input_as_handled()
		return
	var click := event as InputEventMouseButton
	if click == null:
		return
	if Touch.is_touch(click):
		# Au doigt, le morceau suit le doigt ; on le pose avec la barre.
		_track(_pointer - Vector2(0, FINGER_OFFSET / maxf(get_canvas_transform().get_scale().x, 0.01)))
		_update()
	elif click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		place()
	elif click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		drop()
	else:
		return
	get_viewport().set_input_as_handled()


## Le morceau est centré sur ce point du monde.
func _track(point: Vector2) -> void:
	if _piece == null:
		return
	var cs := float(editor.lot.cell_size)
	_origin = Vector2i((point / cs - Vector2(_piece.size) / 2.0).round())


func _update() -> void:
	queue_redraw()
	if _piece == null:
		return
	var quote := editor.quote_piece(_piece, _origin, _moving)
	var text := "%s · %d × %d" % [_label, _piece.size.x, _piece.size.y]
	if not quote["valid"]:
		text += " · " + quote["reason"]
	EventBus.cost_preview_changed.emit(text, quote["cost"])


# --- Aperçu ---------------------------------------------------------------------------------

func _draw() -> void:
	if _piece == null:
		return
	var cs := float(editor.lot.cell_size)
	var valid: bool = editor.quote_piece(_piece, _origin, _moving)["valid"]
	var offset := Vector2(_origin) * cs
	var frame := Rect2(offset, Vector2(_piece.size) * cs)
	var color := Palette.ACCENT if valid else Palette.CRITIQUE
	# L'ombre au sol, puis la pièce soulevée.
	draw_rect(frame, Color(Palette.CONTOUR, 0.18))
	offset.y -= LIFT
	if _moving.has_area():
		# La zone de départ, en pointillés.
		_dashed(Rect2(Vector2(_moving.position) * cs, Vector2(_moving.size) * cs), Palette.ENCRE_DOUCE)
	for cell in _piece.floors:
		var floor_definition: FloorDefinition = _piece.floors[cell].definition
		var rect := Rect2(offset + Vector2(cell) * cs, Vector2(cs, cs))
		if floor_definition.texture != null:
			draw_texture_rect(floor_definition.texture, rect, false, Color(1, 1, 1, GHOST_ALPHA))
		else:
			draw_rect(rect, Color(Palette.ACCENT, 0.2))
	for edge in _piece.walls:
		var rect := Edges.to_rect(LotPiece.shift_edge(edge, _origin), cs, Palette.EPAISSEUR_MUR, Palette.EPAISSEUR_MUR / 2)
		draw_rect(rect, Color(_piece.walls[edge].style.color, 0.8))
	for opening in _piece.openings:
		for i in opening.definition.width_segments:
			var rect := Edges.to_rect(LotPiece.shift_edge(Edges.next_along(opening.edge, i), _origin), cs, Palette.EPAISSEUR_MUR + 4)
			draw_rect(rect, Color(Palette.PAPIER, 0.9))
	for placed in _piece.objects:
		SmartObject.draw_definition(self, placed.definition, placed.rotation, offset + Vector2(placed.cell) * cs, cs,
				Color(1, 1, 1, GHOST_ALPHA), placed.get_collection())
	var lifted := Rect2(offset, Vector2(_piece.size) * cs).grow(3)
	draw_rect(lifted, Color(color, 0.08))
	draw_rect(lifted, color, false, 2.5)
	# Pastille au coin : la pièce se tourne (R, ou « Tourner » au doigt).
	var badge := Vector2(lifted.end.x, lifted.position.y)
	draw_circle(badge, 11.0, color)
	draw_texture_rect(TURN_ICON, Rect2(badge - Vector2(7, 7), Vector2(14, 14)), false)


func _dashed(rect: Rect2, color: Color) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]
	for i in 4:
		draw_dashed_line(corners[i], corners[i + 1], color, 2.0, 6.0)
