class_name InputController
extends Node2D
## Traduit les clics dans le monde en ordres pour le personnage sélectionné.
## Les clics sur l'interface sont absorbés avant d'arriver ici.
##  - clic sur le personnage sélectionné : son téléphone (petites annonces, démission) ;
##  - clic sur un autre personnage : menu (actions sociales, prendre le contrôle) ;
##  - clic sur un objet : menu de ses actions ;
##  - clic sur le sol : « Aller ici ».

@onready var world: World = get_parent()


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if not GameMode.is_live():
		return
	# Au doigt, on agit quand il se lève, et seulement s'il n'a pas glissé (sinon il faisait
	# défiler la caméra ou zoomer).
	if Touch.is_touch(click):
		if click.pressed:
			return
		if world.camera.touch_moved():
			return
	elif not click.pressed:
		return
	get_viewport().set_input_as_handled()
	# Position tirée du clic lui-même : au doigt, la « souris » ne suit pas toujours.
	var position_in_world: Vector2 = make_input_local(click).position
	var selected := world.selection.selected

	var character := world.get_character_at(position_in_world)
	if character != null:
		if selected == null:
			if not character.is_visitor():
				world.selection.select(character)
		elif character == selected:
			_open_phone_menu(character, click.position)
		else:
			_open_character_menu(selected, character, click.position)
		return
	if selected == null:
		return
	if selected.is_busy_with_job():
		EventBus.notice.emit("%s : %s" % [selected.get_display_name(), selected.busy_text().to_lower()])
		return

	var cell := world.navigation.world_to_cell(position_in_world, world.view_level)
	var smart_object := world.get_object_at_point(position_in_world)
	if smart_object == null:
		# Les flaques se traversent, mais on clique dessus pour les éponger.
		smart_object = world.mishaps.puddle_at(cell)
	if smart_object != null:
		if smart_object.has_actions():
			_open_object_menu(selected, smart_object, click.position)
	elif world.navigation.is_walkable(cell):
		selected.queue.enqueue(QueuedAction.move_to(cell))


func _open_object_menu(actor: Character, smart_object: SmartObject, screen_position: Vector2) -> void:
	var options: Array = []
	for action in smart_object.get_actions():
		var problem := smart_object.action_problem(action, world)
		if action.id == MouzSchool.HOMEWORK_ACTION and problem == "":
			problem = actor.school.homework_problem()
			if problem == "pas d'école":
				continue
		# Allumer / Éteindre : on ne montre que celui qui a un sens.
		if action.switch != ActionDefinition.Switch.NONE and problem != "":
			continue
		var label := action.display_name
		if problem != "":
			label += " (%s)" % problem
		elif world.outings.covers(action):
			label += " · garde-manger (%d)" % world.outings.pantry
		elif action.cost > 0:
			label += " · −%s" % Palette.format_mz(action.cost)
		elif action.earns():
			label += " · %s" % Palette.format_mz(action.earning_for(actor.skills.level(action.skill)))
		if action == Mishaps.EXTINGUISH and problem == "":
			label += " · %s" % ("sûr (extincteur)" if world.mishaps.has_object(&"extincteur", smart_object.level) \
					else "%d %% de réussite" % int(Mishaps.EXTINGUISH_CHANCE * 100))
		if action == Upkeep.REPAIR_ACTION and problem == "":
			label += " · %d %% de réussite" % int(Upkeep.repair_chance(actor.skills.level(&"bricolage")) * 100)
		options.append({
			"label": label,
			"icon": action.icon,
			"disabled": problem != "",
			"callback": func() -> void:
				actor.queue.enqueue(QueuedAction.use_object(action, smart_object)),
		})
	var title := smart_object.get_display_name()
	if smart_object.placed.label != "":
		title = smart_object.placed.label
	if smart_object.definition.id == Shop.COUNTER:
		title += " · ouverte" if world.shop.open else " · fermée"
		options.append_array(world.shop.counter_options())
	if smart_object.placed.is_burning():
		title += " · en feu !"
		if world.mishaps.firemen_at <= 0.0:
			options.append({
				"label": "Appeler les pompiers · %s" % Palette.format_mz(Mishaps.FIREMEN_FEE),
				"icon": load("res://assets/icons/ink/alerte.svg"),
				"callback": world.mishaps.call_firemen,
			})
		else:
			options.append({"label": "Les pompiers sont en route", "disabled": true})
	elif smart_object.placed.is_broken():
		title += " · en panne"
		if smart_object.placed.repair_at <= 0.0:
			var fee := world.upkeep.repairman_fee(smart_object)
			options.append({
				"label": "Appeler un réparateur · %s" % Palette.format_mz(fee),
				"icon": load("res://assets/icons/ink/alerte.svg"),
				"disabled": not Wallet.can_afford(fee),
				"callback": world.upkeep.call_repairman.bind(smart_object),
			})
	elif smart_object.placed.wear >= Upkeep.WORN:
		title += " · usé à %d %%" % int(smart_object.placed.wear)
	EventBus.context_menu_requested.emit(title, options, screen_position)


## Le téléphone du Mouz : petites annonces, et démission s'il a un métier.
func _open_phone_menu(actor: Character, screen_position: Vector2) -> void:
	if actor.is_busy_with_job():
		EventBus.notice.emit("%s : %s" % [actor.get_display_name(), actor.busy_text().to_lower()])
		return
	var options: Array = [{
		"label": "Petites annonces (téléphone)",
		"icon": load("res://assets/icons/ink/surfer.svg"),
		"callback": func() -> void: EventBus.job_board_requested.emit(actor, &"telephone"),
	}]
	if world.weather.snow >= Weather.SNOWMAN_SNOW:
		var problem := world.weather.snowman_problem(actor)
		options.append({
			"label": "Faire un bonhomme de neige%s" % (" (%s)" % problem if problem != "" else ""),
			"icon": Weather.BUILD_SNOWMAN.icon,
			"disabled": problem != "",
			"callback": world.weather.build_snowman.bind(actor),
		})
	if world.outings.is_out():
		options.append({
			"label": "Rentrer à la maison",
			"icon": load("res://assets/icons/ink/emmenager.svg"),
			"callback": world.outings.go_home,
		})
	elif not Neighborhood.public_places(SaveManager.neighborhood).is_empty():
		options.append({
			"label": "Sortir en famille…",
			"icon": load("res://assets/icons/ink/sortir.svg") if ResourceLoader.exists("res://assets/icons/ink/sortir.svg") \
					else load("res://assets/icons/ink/quitter.svg"),
			"callback": func() -> void: _open_outing_menu.call_deferred(actor, screen_position),
		})
	if not world.visits.neighbors().is_empty() and not world.outings.is_out():
		options.append({
			"label": "Inviter un voisin…",
			"icon": load("res://assets/icons/ink/discuter.svg"),
			"callback": func() -> void: _open_invite_menu.call_deferred(actor, screen_position),
		})
	if actor.school.enrolled():
		options.append({
			"label": "%s · %s" % [actor.school.status_text(), actor.school.homework_text().to_lower()],
			"icon": load("res://assets/icons/ink/ecole.svg"),
			"disabled": true,
		})
		if actor.school.last_report != "":
			options.append({
				"label": "Dernier bulletin : %s" % actor.school.last_report.to_lower(),
				"icon": load("res://assets/icons/ink/bulletin.svg"),
				"disabled": true,
			})
	if actor.job.definition != null:
		options.append({
			"label": "Démissionner (%s)" % actor.job.definition.display_name,
			"icon": load("res://assets/icons/ink/quitter.svg"),
			"callback": actor.job.quit,
		})
	EventBus.context_menu_requested.emit(actor.get_display_name(), options, screen_position)


## Les lieux publics où emmener la famille (toute la famille part ensemble).
func _open_outing_menu(_actor: Character, screen_position: Vector2) -> void:
	var options: Array = []
	for place in world.outings.places():
		options.append({
			"label": "%s%s" % [place["name"], " (%s)" % place["problem"] if place["problem"] != "" else ""],
			"icon": Outings.icon(place["kind"]),
			"disabled": place["problem"] != "",
			"callback": world.outings.go_out.bind(place["id"]),
		})
	options.append({"label": "Toute la famille y va (%d min de trajet)." % int(Outings.TRAVEL_MINUTES), "disabled": true})
	EventBus.context_menu_requested.emit("Sortir en famille", options, screen_position)


## Les voisins du quartier, avec la relation de `actor` et ce qui empêche de les inviter.
func _open_invite_menu(actor: Character, screen_position: Vector2) -> void:
	var options: Array = []
	for neighbor in world.visits.neighbors():
		var problem := world.visits.invite_problem(neighbor)
		var tier := Palette.palier_relation(world.visits.relation_with(actor, neighbor["ref"]))
		options.append({
			"label": "%s %s · %s%s" % [neighbor["first_name"], neighbor["family"].trim_prefix("Famille "), tier,
					" (%s)" % problem if problem != "" else ""],
			"disabled": problem != "",
			"callback": world.visits.invite.bind(neighbor),
		})
	EventBus.context_menu_requested.emit("Inviter un voisin", options, screen_position)


func _open_character_menu(actor: Character, other: Character, screen_position: Vector2) -> void:
	var options: Array = []
	for action in world.social_actions:
		options.append({
			"label": action.display_name,
			"icon": action.icon,
			"callback": func() -> void:
				actor.queue.enqueue(QueuedAction.with_character(action, other)),
		})
	if other.is_visitor():
		options.append({
			"label": "Raccompagner à la porte",
			"icon": load("res://assets/icons/ink/quitter.svg"),
			"callback": world.visits.send_home.bind(other),
		})
		var title := "%s %s · en visite" % [other.get_display_name(), other.family_name]
		EventBus.context_menu_requested.emit(title, options, screen_position)
		return
	options.append({
		"label": "Contrôler %s" % other.get_display_name(),
		"callback": world.selection.select.bind(other),
	})
	EventBus.context_menu_requested.emit(other.get_display_name(), options, screen_position)
