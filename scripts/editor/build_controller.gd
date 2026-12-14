class_name BuildController
extends Node2D
## Mode Construire : traduit la souris en opérations de l'éditeur selon l'outil choisi,
## et dessine l'aperçu. Échap ou clic droit annule le geste en cours.
##  - mur / clôture / démolir : glisser le long de la grille ;
##  - porte / fenêtre : cliquer sur un mur (R inverse la charnière d'une porte) ;
##  - sol / gomme : glisser pour couvrir un rectangle de cases ;
##  - pièce : glisser un rectangle : murs sur le pourtour et sol dedans ;
##  - papier peint : cliquer dans une pièce fermée ;
##  - sélection : glisser un rectangle, puis Copier, Déplacer ou Revendre ce qu'il contient (voir
##    LotPiece et PieceController) ;
##  - pièces : une pièce toute faite est prise en main (PieceController).

const HANDLE_RADIUS := 7.0
const PREVIEW_ALPHA := 0.45
const LINE_TOOLS: Array[StringName] = [&"wall", &"fence", &"demolish"]
const AREA_TOOLS: Array[StringName] = [&"floor", &"eraser", &"room", &"pool", &"select"]
const OPENING_TOOLS: Array[StringName] = [&"door", &"window"]

## Dernière position du pointeur (souris ou doigt), dans le monde, tirée des événements reçus.
var _pointer := Vector2.ZERO
var editor: LotEditor
var tool: StringName = &"wall"
## Option de l'outil : couleur de mur, sol, porte ou fenêtre.
var option: Resource

var _hover_point := Vector2i.ZERO
var _hover_cell := Vector2i.ZERO
var _hover_edge := Vector3i.ZERO
var _swing_positive := true
var _hinge_flipped := false
var _drag_start := Vector2i.ZERO
var _dragging := false


## Vrai pendant un tracé (Échap sert alors à l'annuler, pas à ouvrir le menu).
func is_busy() -> bool:
	return _dragging


func setup(p_editor: LotEditor) -> void:
	editor = p_editor
	# Un geste à deux doigts (défiler, zoomer) annule le tracé commencé par le premier doigt.
	editor.world.camera.gesture_started.connect(_cancel)


func _ready() -> void:
	EventBus.build_tool_selected.connect(_on_tool_selected)
	GameMode.mode_changed.connect(func(_mode: int) -> void: _cancel())


func _on_tool_selected(p_tool: StringName, p_option: Resource) -> void:
	tool = p_tool
	option = p_option
	_cancel()
	if editor == null:
		return
	var pieces := editor.world.piece_controller
	pieces.drop()
	# Une pièce toute faite choisie dans les options : elle est prise en main.
	if tool == &"pieces" and option is PieceDefinition:
		pieces.hold(LotPiece.from_lot(option.lot), option.display_name)


## Ce qu'on peut faire de la zone sélectionnée.
func _open_selection_menu(rect: Rect2i) -> void:
	rect = rect.intersection(Rect2i(Vector2i.ZERO, editor.lot.size))
	var piece := LotPiece.from_area(editor.data, rect)
	var title := "Sélection %d × %d" % [rect.size.x, rect.size.y]
	if piece.is_empty():
		EventBus.context_menu_requested.emit(title, [{"label": "Rien à prendre ici", "disabled": true}], _screen_point())
		return
	var pieces := editor.world.piece_controller
	var price := piece.price()
	var refund := editor.area_refund(rect)
	var area_problem := editor.area_problem(rect)
	var options: Array = [
		{"label": "Copier · %s" % Palette.format_mz(price), "icon": load("res://assets/icons/ink/copier.svg")
				if ResourceLoader.exists("res://assets/icons/ink/copier.svg") else load("res://assets/icons/ink/acheter.svg"),
			"disabled": not Wallet.can_afford(price),
			"callback": func() -> void: pieces.hold(piece, "Copie")},
		{"label": "Déplacer", "icon": load("res://assets/icons/ink/deplacer.svg"),
			"callback": func() -> void: pieces.hold(piece, "Déplacement", rect)},
		{"label": ("Revendre · +%s" % Palette.format_mz(refund)) if area_problem == "" else "Revendre (%s)" % area_problem.to_lower(),
			"icon": load("res://assets/icons/ink/vendre.svg"), "disabled": area_problem != "",
			"callback": func() -> void: editor.sell_area(rect)},
		{"label": "Les escaliers restent en place.", "disabled": true},
	]
	EventBus.context_menu_requested.emit(title, options, _screen_point())


func _screen_point() -> Vector2:
	return get_viewport().get_canvas_transform() * _pointer


func _active() -> bool:
	return GameMode.mode == GameMode.Mode.BUILD and editor != null


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = make_input_local(event).position
	if not _active():
		return
	if event is InputEventMouseMotion:
		_track_mouse()
		_update_preview()
		return
	if event.is_action_pressed("ui_cancel"):
		_cancel()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_R and tool == &"door":
		_hinge_flipped = not _hinge_flipped
		_update_preview()
		get_viewport().set_input_as_handled()
		return
	var click := event as InputEventMouseButton
	if click == null:
		return
	if click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		_cancel()
	elif click.button_index == MOUSE_BUTTON_LEFT and Touch.is_touch(click) and not (tool in LINE_TOOLS or tool in AREA_TOOLS):
		# Au doigt, une porte, un papier peint ou un toit se pose quand le doigt se lève sans avoir
		# glissé (pas au début d'un geste à deux doigts).
		if not click.pressed and not editor.world.camera.touch_moved():
			_on_left_button(true)
	elif click.button_index == MOUSE_BUTTON_LEFT:
		_on_left_button(click.pressed)
	else:
		return
	get_viewport().set_input_as_handled()


func _on_left_button(pressed: bool) -> void:
	# Au doigt, il n'y a pas de survol : la position se prend au moment où il touche.
	if pressed:
		_track_mouse()
	if tool in OPENING_TOOLS:
		if pressed and option is OpeningDefinition:
			editor.place_opening(_hover_edge, option, _swing_positive, _hinge_flipped)
	elif tool == &"wallpaper":
		if pressed and option is WallpaperDefinition:
			editor.apply_wallpaper(_hover_cell, option)
	elif tool == &"roof":
		if pressed and option is RoofDefinition:
			editor.set_roof(option)
	elif tool in LINE_TOOLS or tool in AREA_TOOLS:
		if pressed:
			_drag_start = _hover_point if tool in LINE_TOOLS else _hover_cell
			_dragging = true
		elif _dragging:
			_apply_drag()
			_dragging = false
	_update_preview()


## Position de la souris ramenée sur la grille (point, case et arête les plus proches).
func _track_mouse() -> void:
	var cs := float(editor.lot.cell_size)
	var mouse := _pointer
	_hover_point = Edges.nearest_point(mouse, cs)
	_hover_cell = Vector2i((mouse / cs).floor())
	_hover_edge = Edges.nearest(mouse, cs)
	# Le battant s'ouvre du côté du pointeur.
	var line := Vector2(_hover_edge.x, _hover_edge.y) * cs
	_swing_positive = mouse.y > line.y if _hover_edge.z == Edges.HORIZONTAL else mouse.x > line.x


func _drag_rect() -> Rect2i:
	var top_left := Vector2i(mini(_drag_start.x, _hover_cell.x), mini(_drag_start.y, _hover_cell.y))
	var bottom_right := Vector2i(maxi(_drag_start.x, _hover_cell.x), maxi(_drag_start.y, _hover_cell.y))
	return Rect2i(top_left, bottom_right - top_left + Vector2i.ONE)


func _apply_drag() -> void:
	match tool:
		&"wall":
			if option is WallStyleDefinition:
				editor.build_walls(Edges.line(_drag_start, _hover_point), option)
		&"fence":
			if option is FenceDefinition:
				editor.build_fences(Edges.line(_drag_start, _hover_point), option)
		&"demolish":
			editor.demolish_walls(Edges.line(_drag_start, _hover_point))
		&"floor":
			if option is FloorDefinition:
				editor.paint_floor(_drag_rect(), option)
		&"eraser":
			editor.erase_floor(_drag_rect())
		&"room":
			if option is RoomStyle:
				editor.build_room(_drag_rect(), option)
		&"pool":
			editor.build_pool(_drag_rect())
		&"select":
			_open_selection_menu(_drag_rect())


func _cancel() -> void:
	_dragging = false
	EventBus.cost_preview_changed.emit("", 0)
	queue_redraw()


## Met à jour le dessin et l'étiquette de coût.
func _update_preview() -> void:
	queue_redraw()
	var text := ""
	var cost := 0
	if tool in OPENING_TOOLS and option is OpeningDefinition:
		text = option.display_name
		cost = option.price
	elif tool == &"roof" and option is RoofDefinition:
		var quote := editor.quote_roof(option)
		text = (("Retirer le toit" if option.id == LotEditor.NO_ROOF else "Toit · %d cases" % quote["cells"])
				if quote["valid"] else quote["reason"])
		cost = quote["cost"]
	elif tool == &"wallpaper" and option is WallpaperDefinition:
		var quote := editor.quote_wallpaper(_hover_cell, option)
		text = (("Retirer · " if option.id == LotEditor.NO_WALLPAPER else "") + _count(quote["edges"].size(), "pan")) \
				if quote["valid"] else quote["reason"]
		cost = quote["cost"]
	elif _dragging:
		match tool:
			&"wall":
				if option is WallStyleDefinition:
					var quote := editor.quote_walls(Edges.line(_drag_start, _hover_point), option)
					text = _count(quote["edges"].size(), "mur")
					cost = quote["cost"]
			&"fence":
				if option is FenceDefinition:
					var quote := editor.quote_fences(Edges.line(_drag_start, _hover_point), option)
					text = _count(quote["edges"].size(), "segment") + " de clôture"
					cost = quote["cost"]
			&"demolish":
				var quote := editor.quote_demolish(Edges.line(_drag_start, _hover_point))
				var count: int = quote["edges"].size() + quote["fences"].size()
				text = ("Démolir " + _count(count, "segment")) if quote["reason"] == "" else quote["reason"]
				cost = -quote["refund"] if quote["reason"] == "" else 0
			&"floor":
				if option is FloorDefinition:
					var quote := editor.quote_floor(_drag_rect(), option)
					text = _count(quote["cells"].size(), "case")
					cost = quote["cost"]
			&"eraser":
				var quote := editor.quote_erase(_drag_rect())
				text = "Gommer " + _count(quote["cells"].size() + quote["pool"].size(), "case")
				cost = -quote["refund"]
			&"pool":
				var quote := editor.quote_pool(_drag_rect())
				var size := _drag_rect().size
				text = "Piscine %d × %d" % [size.x, size.y] if quote["valid"] else quote["reason"]
				cost = quote["cost"]
			&"select":
				var size := _drag_rect().size
				text = "Sélection %d × %d" % [size.x, size.y]
			&"room":
				if option is RoomStyle:
					var quote := editor.quote_room(_drag_rect(), option)
					var size := _drag_rect().size
					text = "Pièce %d × %d" % [size.x, size.y] if quote["valid"] else quote["reason"]
					cost = quote["cost"]
	EventBus.cost_preview_changed.emit(text, cost)


func _count(amount: int, word: String) -> String:
	return "%d %s%s" % [amount, word, "s" if amount > 1 else ""]


# --- Aperçu ----------------------------------------------------------------------

func _draw() -> void:
	if not _active():
		return
	var cs := float(editor.lot.cell_size)
	if tool in LINE_TOOLS:
		_draw_line_preview(cs)
	elif tool in AREA_TOOLS:
		_draw_area_preview(cs)
	elif tool in OPENING_TOOLS and option is OpeningDefinition:
		_draw_opening_preview(cs)
	elif tool == &"wallpaper" and option is WallpaperDefinition:
		_draw_wallpaper_preview(cs)


func _draw_line_preview(cs: float) -> void:
	if not _dragging:
		_draw_handle(Vector2(_hover_point) * cs)
		return
	for edge in Edges.line(_drag_start, _hover_point):
		var rect := Edges.to_rect(edge, cs, Palette.EPAISSEUR_MUR, Palette.EPAISSEUR_MUR / 2)
		if tool == &"demolish":
			if editor.lot.has_wall(edge, editor.level_index) or editor.level_index == 0 and editor.lot.fences.has(edge):
				draw_rect(rect, Color(Palette.CRITIQUE, PREVIEW_ALPHA))
			continue
		var allowed := editor.can_hold_fence(edge) if tool == &"fence" else editor.can_hold_wall(edge)
		var color: Color = option.color if option is WallStyleDefinition or option is FenceDefinition else Palette.MUR
		draw_rect(rect, Color(color if allowed else Palette.CRITIQUE, PREVIEW_ALPHA))
		_draw_dashed_rect(rect.grow(1), Palette.ACCENT if allowed else Palette.CRITIQUE)
	_draw_handle(Vector2(_drag_start) * cs)
	_draw_handle(Vector2(Edges.snap_line_end(_drag_start, _hover_point)) * cs)


func _draw_area_preview(cs: float) -> void:
	var rect := _drag_rect() if _dragging else Rect2i(_hover_cell, Vector2i.ONE)
	rect = rect.intersection(Rect2i(Vector2i.ZERO, editor.lot.size))
	if rect.size == Vector2i.ZERO:
		return
	var area := Rect2(Vector2(rect.position) * cs, Vector2(rect.size) * cs)
	if tool == &"room" and option is RoomStyle:
		_draw_room_preview(rect, cs)
		return
	if tool == &"pool":
		var valid: bool = not _dragging or editor.quote_pool(rect)["valid"]
		draw_rect(Rect2(Vector2(rect.position) * cs, Vector2(rect.size) * cs), Color(PoolView.WATER if valid else Palette.CRITIQUE, 0.6))
		_draw_dashed_rect(Rect2(Vector2(rect.position) * cs, Vector2(rect.size) * cs), Palette.ACCENT if valid else Palette.CRITIQUE)
		return
	if tool == &"floor" and option is FloorDefinition and option.texture != null:
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				draw_texture_rect(option.texture, Rect2(Vector2(x, y) * cs, Vector2(cs, cs)), false,
						Color(1, 1, 1, 0.75))
		_draw_dashed_rect(area, Palette.ACCENT)
	elif tool == &"select":
		# Brief n° 12 : voile orange à 12 %, pointillés et 8 poignées blanches de 8 px.
		draw_rect(area, Color(Palette.ACCENT, 0.12))
		_draw_dashed_rect(area, Palette.ACCENT)
		if _dragging:
			for x in [area.position.x, area.get_center().x, area.end.x]:
				for y in [area.position.y, area.get_center().y, area.end.y]:
					if Vector2(x, y) == area.get_center():
						continue
					var handle := Rect2(Vector2(x, y) - Vector2(4, 4), Vector2(8, 8))
					draw_rect(handle, Palette.PAPIER)
					draw_rect(handle, Palette.ACCENT, false, 1.5)
	else:
		draw_rect(area, Color(Palette.CRITIQUE, 0.18))
		_draw_dashed_rect(area, Palette.CRITIQUE)


## Sol de la pièce et murs du pourtour (en rouge là où un meuble gêne).
func _draw_room_preview(rect: Rect2i, cs: float) -> void:
	if option.floor.texture != null:
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				draw_texture_rect(option.floor.texture, Rect2(Vector2(x, y) * cs, Vector2(cs, cs)), false, Color(1, 1, 1, 0.7))
	for edge in LotEditor.room_edges(rect):
		var allowed := editor.can_hold_wall(edge)
		var wall_rect := Edges.to_rect(edge, cs, Palette.EPAISSEUR_MUR, Palette.EPAISSEUR_MUR / 2)
		draw_rect(wall_rect, Color(option.wall.color if allowed else Palette.CRITIQUE, 0.7))
	_draw_dashed_rect(Rect2(Vector2(rect.position) * cs, Vector2(rect.size) * cs).grow(Palette.EPAISSEUR_MUR / 2), Palette.ACCENT)


## La pièce visée, et les murs qui recevront le papier peint.
func _draw_wallpaper_preview(cs: float) -> void:
	var quote := editor.quote_wallpaper(_hover_cell, option)
	var room: Array[Vector2i] = quote["room"]
	if room.is_empty():
		draw_rect(Rect2(Vector2(_hover_cell) * cs, Vector2(cs, cs)), Color(Palette.CRITIQUE, 0.18))
		return
	for cell in room:
		draw_rect(Rect2(Vector2(cell) * cs, Vector2(cs, cs)), Color(Palette.ACCENT, 0.12))
	for edge in quote["edges"]:
		var rect := Edges.to_rect(edge, cs, Palette.EPAISSEUR_MUR + 6)
		if option.id == LotEditor.NO_WALLPAPER:
			draw_rect(rect, Color(Palette.CRITIQUE, 0.5))
		else:
			option.draw(self, rect)
		_draw_dashed_rect(rect, Palette.ACCENT)


func _draw_opening_preview(cs: float) -> void:
	var ghost := PlacedOpening.new()
	ghost.definition = option
	ghost.edge = _hover_edge
	ghost.swing_positive = _swing_positive
	ghost.hinge_flipped = _hinge_flipped
	var valid: bool = editor.quote_opening(_hover_edge, option)["valid"]
	for edge in ghost.edges():
		var rect := Edges.to_rect(edge, cs, Palette.EPAISSEUR_MUR + 4)
		draw_rect(rect, Color(Palette.ACCENT if valid else Palette.CRITIQUE, 0.18))
		_draw_dashed_rect(rect, Palette.ACCENT if valid else Palette.CRITIQUE)
	WallView.draw_opening(self, ghost, cs, Color(1, 1, 1, 0.6))


func _draw_dashed_rect(rect: Rect2, color: Color) -> void:
	var points := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]
	for i in 4:
		draw_dashed_line(points[i], points[i + 1], color, 2.0, 4.0)


func _draw_handle(at: Vector2) -> void:
	draw_circle(at, HANDLE_RADIUS, Color.WHITE)
	draw_circle(at, HANDLE_RADIUS, Palette.ACCENT, false, 3.0, true)
