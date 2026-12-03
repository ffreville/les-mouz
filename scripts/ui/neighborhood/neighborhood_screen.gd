class_name NeighborhoodScreen
extends Control
## L'écran du quartier : la carte (deux rangées d'emplacements de part et d'autre de la rue)
## et, à droite, la fiche de l'emplacement choisi.
##  - Une famille jouée y vit : ses membres, son argent, « Jouer cette famille », « Laisser vivre… ».
##  - Des habitants du quartier y vivent (ils vivent seuls, voir NeighborhoodLife) : « Prendre en main ».
##  - Maison à vendre ou terrain libre : son prix, « Faire emménager une famille ».
## Double-clic sur un emplacement : même chose que le bouton de la fiche.
## « Déménager… » : on choisit sur la carte une maison à vendre ou un terrain libre ; la fiche
## montre la vente de l'ancienne maison, le prix de la nouvelle et ce qu'il restera.

const GRASS := preload("res://assets/floors/herbe.svg")
const COIN := preload("res://assets/sprites/piece_mz.svg")
const PLAY_ICON := preload("res://assets/icons/white/continuer.svg")
const MOVE_IN_ICON := preload("res://assets/icons/white/emmenager.svg")
const MENU_ICON := preload("res://assets/icons/white/menu.svg")
const SIDE_WIDTH := 350.0
const CARD_PLAN := Vector2(186, 124)
const SIDE_PLAN := Vector2(318, 212)
const ROAD := Color("#8E8A99")
const ROAD_LINE := Color("#F3EDE2")
const AGE_NAMES := {&"enfant": "Enfant", &"ado": "Ado", &"adulte": "Adulte", &"aine": "Aîné·e"}

var _plots: Array = []
## Les lieux publics, sur la place au bout de la rue.
var _places: Array = []
var _lots: Dictionary = {}
var _cards: Dictionary = {}
var _selected := ""
## Emplacement de la famille qui déménage ("" hors déménagement).
var _moving_from := ""
var _side := VBoxContainer.new()


func _ready() -> void:
	theme = HudTheme.build()
	Music.enter_menu()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if SaveManager.neighborhood.is_empty():
		SaveManager.go_to_title.call_deferred()
		return
	# Les jours passés pendant qu'on jouait ont déjà été vécus ; on rattrape ce qui manque.
	NeighborhoodLife.catch_up(SaveManager.neighborhood, GameClock.get_day() - 1)
	_plots = Neighborhood.homes(SaveManager.neighborhood)
	_places = Neighborhood.public_places(SaveManager.neighborhood)
	for plot in _plots + _places:
		_lots[plot["id"]] = LotSerializer.from_data(plot["lot"])
	var grass := TextureRect.new()
	grass.texture = GRASS
	grass.stretch_mode = TextureRect.STRETCH_TILE
	grass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(grass)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)
	page.add_child(_top_bar())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	body.add_child(_map())
	var side_panel := PanelContainer.new()
	side_panel.custom_minimum_size.x = SIDE_WIDTH
	_side.add_theme_constant_override("separation", 10)
	side_panel.add_child(_side)
	body.add_child(side_panel)
	# La carte défile (la place des lieux publics passe sous les maisons) ; sur téléphone, la fiche aussi.
	MobileLayout.scroll_wrap(body.get_child(0), true)
	if Device.mobile:
		MobileLayout.scroll_wrap(_side)
	# Menu des nouvelles du quartier (le même que les menus du jeu).
	var menu := ContextMenu.new()
	menu.theme = theme
	add_child(menu)
	_select(_first_selection())


func _first_selection() -> String:
	for plot in _plots:
		if Neighborhood.has_household(plot):
			return plot["id"]
	return _plots[0]["id"] if not _plots.is_empty() else ""


# --- Barre du haut ------------------------------------------------------------------

func _top_bar() -> Control:
	var bar := PanelContainer.new()
	var style := HudTheme.box(Palette.PAPIER, 16, Palette.TRAIT, 2)
	style.content_margin_left = 16
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	bar.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var logo := Label.new()
	logo.text = "Les Mouz"
	logo.add_theme_font_override("font", HudTheme.font(HudTheme.BALOO, 800))
	logo.add_theme_font_size_override("font_size", 24)
	row.add_child(logo)
	var subtitle := Label.new()
	subtitle.text = "· %s · %s" % [SaveManager.neighborhood.get("name", "Quartier"), GameClock.format_time()]
	subtitle.theme_type_variation = &"MutedLabel"
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(subtitle)
	var news := Button.new()
	news.text = "Nouvelles du quartier"
	news.icon = load("res://assets/icons/ink/lire.svg")
	news.theme_type_variation = &"QuietButton"
	news.focus_mode = Control.FOCUS_NONE
	news.add_theme_constant_override("icon_max_width", 18)
	news.pressed.connect(func() -> void: _show_news(news))
	row.add_child(news)
	var life := Button.new()
	life.text = "Quartier vivant"
	life.theme_type_variation = &"ToggleChip"
	life.toggle_mode = true
	life.focus_mode = Control.FOCUS_NONE
	life.button_pressed = NeighborhoodLife.enabled(SaveManager.neighborhood)
	life.tooltip_text = "Allumé : les habitants du quartier vivent leur vie (argent, boutiques, déménagements) et toutes les familles se font des amis. Éteint : le quartier reste figé."
	life.toggled.connect(func(on: bool) -> void:
		NeighborhoodLife.set_enabled(SaveManager.neighborhood, on)
		SaveManager.save_neighborhood())
	row.add_child(life)
	var menu := Button.new()
	menu.text = "Menu principal"
	menu.icon = MENU_ICON
	menu.theme_type_variation = &"QuietButton"
	menu.focus_mode = Control.FOCUS_NONE
	menu.add_theme_constant_override("icon_max_width", 18)
	menu.pressed.connect(SaveManager.go_to_title)
	row.add_child(menu)
	return bar


# --- Carte --------------------------------------------------------------------------

## Deux rangées d'emplacements, la rue entre les deux.
func _map() -> Control:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	center.add_child(column)
	var half := ceili(_plots.size() / 2.0)
	column.add_child(_row(_plots.slice(0, half)))
	column.add_child(_road(half))
	column.add_child(_row(_plots.slice(half)))
	if not _places.is_empty():
		var square := _label("PLACE DES TILLEULS · LIEUX PUBLICS", &"SectionTitle", 12)
		square.custom_minimum_size.y = 34
		square.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		column.add_child(square)
		column.add_child(_row(_places))
	return center


func _row(plots: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for plot in plots:
		var card := _plot_card(plot)
		row.add_child(card)
		_cards[plot["id"]] = card
	return row


## La rue des Lilas : une chaussée grise avec ses pointillés.
func _road(count: int) -> Control:
	var road := Control.new()
	road.custom_minimum_size = Vector2(count * (CARD_PLAN.x + 24) + (count - 1) * 12, 56)
	var paint := func() -> void:
		road.draw_rect(Rect2(0, 12, road.size.x, 32), ROAD)
		var x := 8.0
		while x < road.size.x - 8:
			road.draw_line(Vector2(x, 28), Vector2(minf(x + 18, road.size.x - 8), 28), ROAD_LINE, 3)
			x += 32
	road.draw.connect(paint)
	return road


func _plot_card(plot: Dictionary) -> Button:
	var card := Button.new()
	card.theme_type_variation = &"OptionCard"
	card.toggle_mode = true
	card.focus_mode = Control.FOCUS_NONE
	var chosen := HudTheme.box(Palette.ACCENT_DOUX, 14, Palette.ACCENT, 3, 10)
	card.add_theme_stylebox_override("normal", HudTheme.box(Palette.PAPIER, 14, Palette.TRAIT, 2, 10))
	card.add_theme_stylebox_override("hover", HudTheme.box(Palette.PAPIER, 14, Palette.ACCENT, 2, 10))
	card.add_theme_stylebox_override("pressed", chosen)
	card.add_theme_stylebox_override("hover_pressed", chosen)
	card.custom_minimum_size = CARD_PLAN + Vector2(24, 70)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 12
	column.offset_top = 10
	column.offset_right = -12
	column.offset_bottom = -8
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	column.add_child(LotPlan.new(_lots[plot["id"]], CARD_PLAN))
	var title := _label(plot["address"], &"StrongLabel", 13)
	column.add_child(title)
	var status := _label(_status_text(plot), &"MutedLabel", 12)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if Neighborhood.has_household(plot):
		status.add_theme_color_override("font_color", Palette.ACCENT_TEXTE)
	column.add_child(status)
	card.pressed.connect(_select.bind(plot["id"]))
	card.gui_input.connect(_on_card_input.bind(plot["id"]))
	return card


## « Famille Martin », « À vendre · 10 500 Mz », « Terrain libre ».
func _status_text(plot: Dictionary) -> String:
	if Neighborhood.is_public(plot):
		return "Lieu public · %s" % Outings.KIND_NAMES.get(StringName(plot["public"]), "")
	if Neighborhood.has_household(plot):
		var name := Family.from_dict(plot["household"]["family"]).display_name()
		return name if NeighborhoodLife.is_played(plot) else name + " · habitants"
	if plot["house_name"] != "":
		return "À vendre · %s" % Palette.format_mz(int(plot["price"]))
	return "Terrain libre"


func _on_card_input(event: InputEvent, plot_id: String) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.double_click and click.button_index == MOUSE_BUTTON_LEFT and _moving_from == "":
		_activate(plot_id)


# --- Fiche --------------------------------------------------------------------------

func _select(plot_id: String) -> void:
	_selected = plot_id
	for id in _cards:
		_cards[id].set_pressed_no_signal(id == plot_id)
	for child in _side.get_children():
		child.queue_free()
	var plot := Neighborhood.plot(SaveManager.neighborhood, plot_id)
	if plot.is_empty():
		return
	var title := Label.new()
	title.text = plot["house_name"] if plot["house_name"] != "" else "Terrain libre"
	title.add_theme_font_override("font", HudTheme.font(HudTheme.BALOO, 800))
	title.add_theme_font_size_override("font_size", 24)
	_side.add_child(title)
	var lot: Lot = _lots[plot_id]
	_side.add_child(_label("%s · %d × %d cases" % [plot["address"], lot.size.x, lot.size.y], &"MutedLabel", 13))
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", HudTheme.box(Palette.JARDIN, 10))
	# Pendant un déménagement, le devis prend de la place : le plan rétrécit.
	frame.add_child(LotPlan.new(lot, SIDE_PLAN if _moving_from == "" else Vector2(SIDE_PLAN.x, 140)))
	_side.add_child(frame)
	if Neighborhood.is_public(plot):
		_place_details(plot)
	elif _moving_from != "":
		_move_details(plot)
	elif Neighborhood.has_household(plot):
		_household_details(plot)
	else:
		_sale_details(plot)


func _household_details(plot: Dictionary) -> void:
	var household: Dictionary = plot["household"]
	var family := Family.from_dict(household["family"])
	var section := Label.new()
	section.text = family.display_name().to_upper()
	section.theme_type_variation = &"SectionTitle"
	_side.add_child(section)
	var members := VBoxContainer.new()
	members.add_theme_constant_override("separation", 4)
	for member in family.members:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var face := MouzPortrait.new(34)
		face.appearance = member["appearance"]
		face.background = Palette.PAPIER_2
		row.add_child(face)
		var name_label := _label(member["first_name"], &"StrongLabel", 14)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(name_label)
		var age := _label(AGE_NAMES.get(member["appearance"].age, ""), &"MutedLabel", 12)
		age.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(age)
		members.add_child(row)
	_side.add_child(members)
	_side.add_child(_money_row("Argent du foyer", int(household.get("funds", 0))))
	if household.has("boutique"):
		_side.add_child(_wrapped("Tient %s." % NeighborhoodLife.SHOP_KINDS.get(household["boutique"], "une boutique")))
	_side.add_child(_spacer())
	if not NeighborhoodLife.is_played(plot):
		_side.add_child(_wrapped("Habitants du quartier : ils vivent leur vie sans toi (travail, factures, boutique, déménagements). En les prenant en main, ils ne bougeront plus sans toi."))
		var take := _action_button("Prendre en main", PLAY_ICON)
		take.pressed.connect(func() -> void:
			NeighborhoodLife.set_mode(plot, NeighborhoodLife.PLAYED)
			SaveManager.save_neighborhood()
			_refresh_card(plot["id"])
			_select(plot["id"]))
		_side.add_child(take)
		return
	var release := _action_button("Laisser vivre…", null)
	release.theme_type_variation = &"QuietButton"
	release.tooltip_text = "Rendre cette famille au quartier : elle vivra seule et pourra changer sans toi."
	release.pressed.connect(func() -> void:
		if release.text != "Confirmer : laisser vivre":
			release.text = "Confirmer : laisser vivre"
			release.theme_type_variation = &"SecondaryButton"
			return
		NeighborhoodLife.set_mode(plot, NeighborhoodLife.LOCALS)
		SaveManager.save_neighborhood()
		_refresh_card(plot["id"])
		_select(plot["id"]))
	_side.add_child(release)
	var move := _action_button("Déménager…", MOVE_IN_ICON)
	move.theme_type_variation = &"SecondaryButton"
	move.tooltip_text = "Vendre cette maison et en choisir une autre dans le quartier."
	move.pressed.connect(_start_move.bind(plot["id"]))
	_side.add_child(move)
	var play := _action_button("Jouer cette famille", PLAY_ICON)
	play.pressed.connect(_activate.bind(plot["id"]))
	_side.add_child(play)


# --- Déménager -------------------------------------------------------------------------

func _start_move(plot_id: String) -> void:
	_moving_from = plot_id
	_select(plot_id)


func _cancel_move() -> void:
	var from := _moving_from
	_moving_from = ""
	_select(from)


## Fiche pendant un déménagement : le devis si l'emplacement est libre.
func _move_details(plot: Dictionary) -> void:
	var from := Neighborhood.plot(SaveManager.neighborhood, _moving_from)
	var family := Family.from_dict(from["household"]["family"])
	var section := Label.new()
	section.text = "DÉMÉNAGEMENT · %s" % family.display_name().to_upper()
	section.theme_type_variation = &"SectionTitle"
	_side.add_child(section)
	var quote := Neighborhood.move_quote(SaveManager.neighborhood, _moving_from, plot["id"])
	if plot["id"] == _moving_from:
		_side.add_child(_wrapped("Choisis sur la carte une maison à vendre ou un terrain libre."))
	elif Neighborhood.has_household(plot):
		_side.add_child(_wrapped("Une famille vit déjà ici. Choisis une maison à vendre ou un terrain libre."))
	else:
		_side.add_child(_money_row("Argent du foyer", quote["funds"]))
		_side.add_child(_money_row("Vente de la maison (%s)" % from["address"], quote["sale"], "+"))
		_side.add_child(_money_row("Prix ici", quote["price"], "−"))
		_side.add_child(_money_row("Il restera", quote["after"]))
		if quote["problem"] != "":
			var problem := _wrapped("⚠ " + quote["problem"])
			problem.add_theme_color_override("font_color", Palette.CRITIQUE)
			_side.add_child(problem)
		else:
			_side.add_child(_wrapped("Les Mouz emportent tout ce qu'ils sont (métiers, compétences, amitiés) ; les meubles restent avec la maison vendue."))
	_side.add_child(_spacer())
	var cancel := _action_button("Annuler", MENU_ICON)
	cancel.icon = null
	cancel.theme_type_variation = &"SecondaryButton"
	cancel.pressed.connect(_cancel_move)
	_side.add_child(cancel)
	if plot["id"] != _moving_from and not Neighborhood.has_household(plot):
		var confirm := _action_button("Déménager ici", MOVE_IN_ICON)
		confirm.disabled = quote["problem"] != ""
		confirm.pressed.connect(func() -> void: SaveManager.move_family(_moving_from, plot["id"]))
		_side.add_child(confirm)


## Fiche d'un lieu public : ce qu'on y fait, et comment y aller.
func _place_details(plot: Dictionary) -> void:
	_side.add_child(_wrapped(Outings.DESCRIPTIONS.get(StringName(plot["public"]), "")))
	_side.add_child(_wrapped("Pour y aller : joue une famille, touche un de ses Mouz, puis « Sortir »."))


func _sale_details(plot: Dictionary) -> void:
	var price := int(plot["price"])
	if plot["house_name"] != "":
		_side.add_child(_wrapped("Maison meublée, prête à habiter."))
		_side.add_child(_money_row("Prix", price))
	else:
		_side.add_child(_wrapped("Un terrain nu : la famille construit sa maison avec son budget."))
		_side.add_child(_money_row("Prix", 0))
	_side.add_child(_money_row("Budget d'une nouvelle famille", Wallet.settings.start_funds))
	_side.add_child(_spacer())
	var move_in := _action_button("Faire emménager une famille", MOVE_IN_ICON)
	move_in.disabled = price > Wallet.settings.start_funds
	if move_in.disabled:
		move_in.tooltip_text = "Trop cher pour une nouvelle famille."
	move_in.pressed.connect(_activate.bind(plot["id"]))
	_side.add_child(move_in)


## Jouer la famille de l'emplacement, ou y faire emménager une nouvelle famille.
func _activate(plot_id: String) -> void:
	var plot := Neighborhood.plot(SaveManager.neighborhood, plot_id)
	if Neighborhood.is_public(plot):
		return
	# Des habitants du quartier : on les prend d'abord en main (bouton de la fiche).
	if Neighborhood.has_household(plot) and not NeighborhoodLife.is_played(plot):
		return
	if Neighborhood.has_household(plot):
		SaveManager.play(plot_id)
	elif int(plot.get("price", 0)) <= Wallet.settings.start_funds:
		SaveManager.create_family_for(plot_id)


## Met à jour l'étiquette d'une carte (famille prise en main ou rendue au quartier).
func _refresh_card(plot_id: String) -> void:
	var card: Button = _cards.get(plot_id)
	if card == null:
		return
	var plot := Neighborhood.plot(SaveManager.neighborhood, plot_id)
	var column := card.get_child(0)
	var status: Label = column.get_child(column.get_child_count() - 1)
	status.text = _status_text(plot)


## Les nouvelles du quartier, les plus récentes en premier.
func _show_news(anchor: Control) -> void:
	var options: Array = []
	var entries := NeighborhoodLife.journal(SaveManager.neighborhood)
	if not NeighborhoodLife.enabled(SaveManager.neighborhood):
		options.append({"label": "Le quartier est figé (« Quartier vivant » éteint).", "disabled": true})
	for entry in entries.slice(0, 15):
		options.append({"label": "Jour %d · %s" % [int(entry["day"]), entry["text"]], "disabled": true})
	if entries.is_empty():
		options.append({"label": "Rien de neuf pour l'instant.", "disabled": true})
	EventBus.context_menu_requested.emit("Nouvelles du quartier", options, anchor.get_global_rect().position + Vector2(0, anchor.size.y))


# --- Petits éléments ----------------------------------------------------------------

func _money_row(text: String, amount: int, sign := "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := _label(text, &"MutedLabel", 13)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var coin := TextureRect.new()
	coin.texture = COIN
	coin.custom_minimum_size = Vector2(16, 16)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(coin)
	var value := _label("Gratuit" if amount == 0 and sign == "" else sign + Palette.format_mz(amount), &"StrongLabel", 14)
	if sign == "+":
		value.add_theme_color_override("font_color", Palette.GAIN)
	elif sign == "−":
		value.add_theme_color_override("font_color", Palette.CRITIQUE)
	row.add_child(value)
	return row


func _action_button(text: String, icon: Texture2D) -> Button:
	var button := Button.new()
	button.text = text
	button.icon = icon
	button.theme_type_variation = &"PrimaryButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 44
	button.add_theme_constant_override("icon_max_width", 18)
	return button


func _wrapped(text: String) -> Label:
	var label := _label(text, &"MutedLabel", 13)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _spacer() -> Control:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return spacer


func _label(text: String, variation: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _moving_from != "":
			_cancel_move()
		else:
			SaveManager.go_to_title()
		get_viewport().set_input_as_handled()
