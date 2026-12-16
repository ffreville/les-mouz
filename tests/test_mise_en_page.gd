extends "res://tests/test_case.gd"
## Mise en page sur téléphone (écran couché de 844 × 390, en mode mobile) : sur chaque écran visité,
## aucun élément visible de l'interface ne déborde de l'écran. Ce qui défile (ScrollContainer) ou
## est rogné par son parent n'est pas compté. Le mode ordinateur est remis à la fin.

## Écran d'un téléphone couché, en points.
const PHONE := Vector2i(844, 390)
## Marge tolérée (arrondis, ombres de quelques points).
const TOLERANCE := 2.0

var _scale_before := Vector2i.ZERO


func run() -> void:
	var device := node("Device")
	_scale_before = tree.root.content_scale_size
	device.mobile = true
	_phone_scale()
	await new_game()
	var world := await open_plot("lilas_3")
	check(world != null, "la maison s'ouvre en mode téléphone")
	if world == null:
		return
	var screen := tree.root.get_visible_rect()
	check(screen.size.y <= Device.MOBILE_HEIGHT + 1, "l'interface est calculée pour un téléphone (%s)" % screen.size)
	var scene := tree.current_scene
	var menu: Node = scene.find_child("PauseMenu", true, false)
	var game_mode := node("GameMode")

	await _check_screen("Vivre")
	game_mode.set_mode(game_mode.Mode.BUILD)
	await _check_screen("Construire")
	game_mode.set_mode(game_mode.Mode.BUY)
	await _check_screen("Acheter")
	game_mode.set_mode(game_mode.Mode.LIVE)
	var options := [{"label": "Déplacer", "callback": func() -> void: pass},
			{"label": "Une ligne d'explication assez longue pour remplir le menu", "callback": Callable(), "disabled": true}]
	node("EventBus").context_menu_requested.emit("Escalier", options, Vector2(screen.size.x - 20, screen.size.y - 20))
	await _check_screen("menu contextuel près du coin")
	game_mode.set_mode(game_mode.Mode.BUILD)
	game_mode.set_mode(game_mode.Mode.LIVE)
	if menu != null:
		menu.open()
		await _check_screen("menu du jeu")
		menu._show_accounts()
		await _check_screen("comptes de la famille")
		menu._show_buttons()
		menu._show_deaths()
		await _check_screen("mort des Mouz")
		menu.close()
		menu.show_family_ended()
		await _check_screen("fin de la famille")


## Les éléments visibles qui sortent de l'écran.
func _check_screen(label: String) -> void:
	await frames(6)
	var screen := tree.root.get_visible_rect().grow(TOLERANCE)
	var outside: Array[String] = []
	for found in tree.root.find_children("*", "Control", true, false):
		var control := found as Control
		if not control.is_visible_in_tree() or control.size.x < 1.0 or control.size.y < 1.0:
			continue
		if _scrolled_or_clipped(control):
			continue
		var rect := control.get_global_rect()
		var canvas := control.get_canvas_transform()
		rect = canvas * rect
		if not screen.encloses(rect):
			outside.append("%s %s" % [control.name, rect])
	for found in tree.root.find_children("*", "Window", true, false):
		var popup := found as Window
		if popup.visible:
			var popup_rect := Rect2(popup.position, popup.size)
			if not screen.encloses(popup_rect):
				outside.append("%s %s" % [popup.name, popup_rect])
	check(outside.is_empty(), "%s : rien ne déborde de l'écran%s" % [label, (" (" + ", ".join(outside.slice(0, 4)) + ")") if not outside.is_empty() else ""])


## Vrai si un parent fait défiler ou rogne cet élément.
func _scrolled_or_clipped(control: Control) -> bool:
	var parent := control.get_parent()
	while parent != null and parent is Control:
		if parent is ScrollContainer or (parent as Control).clip_contents:
			return true
		parent = parent.get_parent()
	return false


## Même calcul que Device._apply_scale pour un téléphone couché.
func _phone_scale() -> void:
	var units := Vector2(PHONE) * Device.MOBILE_HEIGHT / float(mini(PHONE.x, PHONE.y))
	tree.root.content_scale_size = Vector2i(roundi(units.x), roundi(units.y))
	tree.root.size = PHONE


func cleanup() -> void:
	await super()
	node("Device").mobile = false
	tree.root.content_scale_size = _scale_before
