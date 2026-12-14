class_name PauseMenu
extends Control
## Menu en jeu (Échap) : Reprendre, Sauvegarder, Sauvegarder sous…, Charger…,
## Menu principal, Quitter. Le temps est arrêté tant que le menu est ouvert.
## Ctrl+S sauvegarde directement, même menu fermé.

## Résultat à annoncer : texte, réussite ou échec (avec une action pour réessayer).
signal message(text: String, ok: bool, retry: Callable)

const CARD_WIDTH := 376.0
const BUTTON_WIDTH := 320.0
const COIN := preload("res://assets/sprites/piece_mz.svg")

## Vrai quand un menu en jeu est ouvert (les raccourcis de vitesse sont alors ignorés).
static var is_open := false

## « Revoir le tutoriel » (le HUD le relance).
signal tutorial_requested

var world: World
var _card := PanelContainer.new()
var _title := Label.new()
var _subtitle := Label.new()
## Les boutons du menu : en colonne, ou sur deux colonnes sur téléphone (pour tenir en hauteur).
var _buttons: Container = GridContainer.new() if Device.mobile else VBoxContainer.new()
var _save_as := VBoxContainer.new()
## Page des objectifs et succès (voir Goals).
var _goals := VBoxContainer.new()
var _goals_list := VBoxContainer.new()
var _goals_button: Button
## Page des comptes de la famille (voir Accounts).
var _accounts := VBoxContainer.new()
var _accounts_list := VBoxContainer.new()
## Page de fin : le dernier Mouz de la famille est mort (voir Mortality).
var _ended := VBoxContainer.new()
var _ended_text := Label.new()
var _death_button: Button
## Page « Mort des Mouz » (une cause par ligne).
var _deaths := VBoxContainer.new()
var _death_toggles: Dictionary[StringName, CheckButton] = {}
var _name_field := LineEdit.new()
var _load_panel := LoadPanel.new()
var _speed_before := 1
var _save_as_button: Button


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(Palette.ENCRE, 0.55)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_card.custom_minimum_size.x = CARD_WIDTH
	center.add_child(_card)
	_load_panel.visible = false
	_load_panel.closed.connect(_show_buttons)
	center.add_child(_load_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_card.add_child(column)
	_title.add_theme_font_override("font", HudTheme.font(HudTheme.BALOO, 800))
	_title.add_theme_font_size_override("font_size", 24)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	_subtitle.theme_type_variation = &"MutedLabel"
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_subtitle)
	column.add_child(_buttons)
	column.add_child(_save_as)
	column.add_child(_goals)
	column.add_child(_accounts)
	column.add_child(_ended)
	column.add_child(_deaths)
	Mortality.load_setting()
	_build_buttons()
	_build_save_as()
	_build_goals()
	_build_accounts()
	_build_ended()
	_build_deaths()


# Changer de partie depuis le menu remplace la scène : le menu n'est alors plus ouvert.
func _exit_tree() -> void:
	is_open = false


func setup(p_world: World) -> void:
	world = p_world


func _build_buttons() -> void:
	var grid := _buttons as GridContainer
	if grid != null:
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
	else:
		_buttons.add_theme_constant_override("separation", 8)
		(_buttons as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	_add(_buttons, "Reprendre", &"PrimaryButton", close, "continuer", "Échap")
	_goals_button = _add(_buttons, "Objectifs", &"SecondaryButton", _show_goals, "valider")
	_add(_buttons, "Comptes de la famille", &"SecondaryButton", _show_accounts, "mz")
	_add(_buttons, "Sauvegarder", &"SecondaryButton", _on_save_pressed, "sauvegarder", "Ctrl S")
	_add(_buttons, "Sauvegarder sous…", &"SecondaryButton", _show_save_as, "sauvegarder")
	_add(_buttons, "Charger une partie…", &"SecondaryButton", _show_load, "charger")
	if not Device.mobile:
		var line := ColorRect.new()
		line.color = Palette.TRAIT
		line.custom_minimum_size = Vector2(BUTTON_WIDTH, 2)
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_buttons.add_child(line)
	_add(_buttons, "Retour au quartier", &"SecondaryButton", _on_neighborhood_pressed, "emmenager")
	_add(_buttons, "Revoir le tutoriel", &"QuietButton", func() -> void:
		close()
		tutorial_requested.emit(), "lire")
	_death_button = _add(_buttons, "", &"QuietButton", _show_deaths, "alerte")
	_refresh_death_button()
	_add(_buttons, "Menu principal", &"QuietButton", _on_title_pressed, "menu")
	if Device.can_go_fullscreen():
		_add(_buttons, "Plein écran", &"QuietButton", Device.toggle_fullscreen, "plein_ecran")
	# Dans un navigateur, « Quitter » ne ferme rien : on ferme l'onglet.
	if not OS.has_feature("web"):
		_add(_buttons, "Quitter le jeu", &"QuietButton", _on_quit_pressed, "quitter")


func _refresh_death_button() -> void:
	var count := Mortality.allowed_count()
	_death_button.text = "Mort des Mouz : %s" % ("non" if count == 0 else "%d / %d" % [count, Mortality.CAUSES.size()])
	_death_button.tooltip_text = "Choisir de quoi les Mouz peuvent mourir."


## Page « Mort des Mouz » : un interrupteur par cause (faim, noyade, incendie).
func _build_deaths() -> void:
	_deaths.visible = false
	_deaths.add_theme_constant_override("separation", 10)
	var intro := Label.new()
	intro.text = "De quoi les Mouz peuvent-ils mourir ? Sans la mort, ils s'évanouissent seulement d'épuisement."
	intro.theme_type_variation = &"MutedLabel"
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.x = CARD_WIDTH - 48
	_deaths.add_child(intro)
	for spec in Mortality.CAUSES:
		var cause: StringName = spec[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_theme_constant_override("separation", 0)
		var title := Label.new()
		title.text = spec[1]
		title.theme_type_variation = &"StrongLabel"
		texts.add_child(title)
		var detail := Label.new()
		detail.text = spec[2]
		detail.theme_type_variation = &"MutedLabel"
		texts.add_child(detail)
		row.add_child(texts)
		var toggle := CheckButton.new()
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.button_pressed = Mortality.allows(cause)
		toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		toggle.toggled.connect(func(on: bool) -> void:
			Mortality.set_allowed(cause, on)
			_refresh_death_button())
		_death_toggles[cause] = toggle
		row.add_child(toggle)
		_deaths.add_child(row)
	var back := Button.new()
	back.text = "Retour"
	back.theme_type_variation = &"SecondaryButton"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size.y = 40
	back.pressed.connect(_show_buttons)
	_deaths.add_child(back)


func _show_deaths() -> void:
	_buttons.visible = false
	_deaths.visible = true
	for cause in _death_toggles:
		_death_toggles[cause].set_pressed_no_signal(Mortality.allows(cause))


func _build_ended() -> void:
	_ended.visible = false
	_ended.add_theme_constant_override("separation", 14)
	_ended_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ended_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ended_text.custom_minimum_size.x = CARD_WIDTH - 48
	_ended.add_child(_ended_text)
	_add(_ended, "Retour au quartier", &"PrimaryButton", func() -> void:
		_resume_time()
		SaveManager.end_family(world), "emmenager")


## Le dernier Mouz est mort : la partie de cette famille s'arrête là.
func show_family_ended() -> void:
	open()
	_title.text = world.family.display_name() if world != null else "La famille"
	_subtitle.text = "Jour %d" % GameClock.get_day()
	_ended_text.text = "Il ne reste plus personne dans la famille. La maison est remise en vente, " \
			+ "avec ses meubles et la pierre tombale du jardin.\nUne autre famille peut y emménager."
	_buttons.visible = false
	_ended.visible = true


func _on_save_pressed() -> void:
	save_now()
	close()


func _on_neighborhood_pressed() -> void:
	_resume_time()
	SaveManager.leave_to_neighborhood(world)


func _on_title_pressed() -> void:
	save_now(false)
	_resume_time()
	SaveManager.go_to_title()


func _on_quit_pressed() -> void:
	save_now(false)
	get_tree().quit()


func _build_save_as() -> void:
	_save_as.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = "NOM DE LA COPIE"
	label.theme_type_variation = &"SectionTitle"
	_save_as.add_child(label)
	_name_field.max_length = 40
	_name_field.text_submitted.connect(func(_text: String) -> void: _confirm_save_as())
	_name_field.text_changed.connect(_on_copy_name_changed)
	_save_as.add_child(_name_field)
	var hint := Label.new()
	hint.text = "La partie en cours reste ouverte."
	hint.theme_type_variation = &"MutedLabel"
	_save_as.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_save_as.add_child(row)
	_add(row, "Retour", &"SecondaryButton", _show_buttons)
	_save_as_button = _add(row, "Enregistrer", &"PrimaryButton", _confirm_save_as, "sauvegarder")
	for button in row.get_children():
		button.custom_minimum_size.x = 0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Bouton de 320 px, avec une icône et une petite pastille de raccourci à droite.
func _add(parent: Control, text: String, variation: StringName, action: Callable, icon := "",
		shortcut := "") -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(260, 52) if Device.mobile else Vector2(BUTTON_WIDTH, 44)
	if Device.mobile:
		button.add_theme_font_size_override("font_size", 18)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if icon != "":
		button.icon = load("res://assets/icons/white/%s.svg" % icon)
	button.pressed.connect(action)
	# Pas de raccourci clavier à afficher sur un téléphone.
	if shortcut != "" and not Device.mobile:
		var light := variation == &"PrimaryButton"
		var pill := Label.new()
		pill.text = shortcut
		pill.add_theme_font_override("font", HudTheme.font(HudTheme.NUNITO, 800))
		pill.add_theme_font_size_override("font_size", 11)
		var ink := Palette.PAPIER if light else Palette.ENCRE
		pill.add_theme_color_override("font_color", ink)
		var style := HudTheme.box(Color.TRANSPARENT, 6, ink, 1)
		style.border_width_left = 2
		style.border_width_right = 2
		style.border_width_top = 2
		style.border_width_bottom = 2
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 1
		style.content_margin_bottom = 1
		pill.add_theme_stylebox_override("normal", style)
		pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		pill.offset_left = -64
		pill.offset_right = -14
		pill.offset_top = -11
		pill.offset_bottom = 11
		pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(pill)
	parent.add_child(button)
	return button


# --- Ouvrir et fermer ------------------------------------------------------------

func open() -> void:
	if visible:
		return
	_speed_before = GameClock.speed_index
	GameClock.set_speed(0)
	_title.text = SaveManager.current_name if SaveManager.current_name != "" else "Partie non enregistrée"
	_subtitle.text = "Jour %d · %02d:%02d · %s" % [GameClock.get_day(), GameClock.get_hour(),
			GameClock.get_minute(), Palette.format_mz(Wallet.funds)]
	_show_buttons()
	visible = true
	is_open = true


func close() -> void:
	if not visible:
		return
	visible = false
	is_open = false
	_resume_time()


func _resume_time() -> void:
	# En mode Construire ou Acheter, le temps reste en pause.
	if GameMode.is_live():
		GameClock.set_speed(_speed_before)


func _show_buttons() -> void:
	_card.visible = true
	_buttons.visible = true
	_save_as.visible = false
	_goals.visible = false
	_accounts.visible = false
	_ended.visible = false
	_deaths.visible = false
	if _death_button != null:
		_refresh_death_button()
	if world != null and _goals_button != null:
		_goals_button.text = "Objectifs (%d / %d)" % [world.goals.count_done(), Goals.LIST.size()]
	_load_panel.visible = false


## La page des objectifs : par thème, ce qui est atteint (et quel jour) et ce qui reste, avec la prime.
func _build_goals() -> void:
	_goals.visible = false
	_goals.add_theme_constant_override("separation", 10)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(CARD_WIDTH - 48, 230 if Device.mobile else 400)
	_goals_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goals_list.add_theme_constant_override("separation", 6)
	# Un peu d'air entre les primes et la barre de défilement.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_child(_goals_list)
	scroll.add_child(margin)
	_goals.add_child(scroll)
	var back := Button.new()
	back.text = "Retour"
	back.theme_type_variation = &"SecondaryButton"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size.y = 40
	back.pressed.connect(_show_buttons)
	_goals.add_child(back)


func _show_goals() -> void:
	if world == null:
		return
	_buttons.visible = false
	_goals.visible = true
	for child in _goals_list.get_children():
		child.queue_free()
	var theme_name := ""
	for entry in world.goals.entries():
		if entry["theme"] != theme_name:
			theme_name = entry["theme"]
			var section := Label.new()
			section.text = theme_name.to_upper()
			section.theme_type_variation = &"SectionTitle"
			_goals_list.add_child(section)
		_goals_list.add_child(_goal_row(entry))


func _goal_row(entry: Dictionary) -> Control:
	var reached: bool = entry["day"] >= 0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/icons/ink/%s.svg" % ("valider" if reached else entry["icon"]))
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = Palette.GAIN if reached else Color(Palette.ENCRE, 0.6)
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = entry["title"]
	title.theme_type_variation = &"StrongLabel"
	text.add_child(title)
	var description := Label.new()
	description.text = entry["description"]
	description.theme_type_variation = &"MutedLabel"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(description)
	row.add_child(text)
	var reward := Label.new()
	reward.text = "jour %d" % entry["day"] if reached else "+" + Palette.format_mz(entry["reward"])
	reward.theme_type_variation = &"MutedLabel" if reached else &"StrongLabel"
	reward.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(reward)
	if reached:
		title.add_theme_color_override("font_color", Palette.GAIN)
	return row


## Ouvre le menu directement sur les comptes (clic sur l'argent dans la barre du haut).
func open_accounts() -> void:
	open()
	_show_accounts()


## La page des comptes : bilan des 7 derniers jours, par poste, puis jour par jour.
func _build_accounts() -> void:
	_accounts.visible = false
	_accounts.add_theme_constant_override("separation", 10)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(CARD_WIDTH - 48, 230 if Device.mobile else 400)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 14)
	_accounts_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_accounts_list.add_theme_constant_override("separation", 6)
	margin.add_child(_accounts_list)
	scroll.add_child(margin)
	_accounts.add_child(scroll)
	var back := Button.new()
	back.text = "Retour"
	back.theme_type_variation = &"SecondaryButton"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size.y = 40
	back.pressed.connect(_show_buttons)
	_accounts.add_child(back)


func _show_accounts() -> void:
	if world == null:
		return
	_buttons.visible = false
	_goals.visible = false
	_accounts.visible = true
	for child in _accounts_list.get_children():
		child.queue_free()
	var accounts := world.accounts
	var total := accounts.summary()
	_accounts_list.add_child(_section("La maison"))
	_accounts_list.add_child(_house_value_row())
	_accounts_list.add_child(_section("%d derniers jours" % Accounts.SUMMARY_DAYS))
	_accounts_list.add_child(_money_row(null, "Entrées", total[0], false))
	_accounts_list.add_child(_money_row(null, "Sorties", -total[1], false))
	_accounts_list.add_child(_money_row(load("res://assets/icons/ink/mz.svg"), "Bilan", total[0] - total[1], true))
	var categories := accounts.by_category()
	if categories.is_empty():
		var empty := Label.new()
		empty.text = "Aucune dépense ni recette pour l'instant."
		empty.theme_type_variation = &"MutedLabel"
		_accounts_list.add_child(empty)
		return
	_accounts_list.add_child(_section("Par poste"))
	var biggest := 1
	for entry in categories:
		biggest = maxi(biggest, absi(entry[1] - entry[2]))
	for entry in categories:
		var row := _money_row(Accounts.category_icon(entry[0]), Accounts.category_name(entry[0]), entry[1] - entry[2], false)
		if entry[1] > 0 and entry[2] > 0:
			row.tooltip_text = "+%s / −%s" % [Palette.format_mz(entry[1]), Palette.format_mz(entry[2])]
		_accounts_list.add_child(row)
		_accounts_list.add_child(_bar(float(absi(entry[1] - entry[2])) / biggest, entry[1] >= entry[2]))
	_accounts_list.add_child(_section("Jour par jour"))
	var today := GameClock.get_day()
	for day in range(today, maxi(today - Accounts.SUMMARY_DAYS, 0), -1):
		var totals := accounts.day_totals(day)
		var label := "Aujourd'hui" if day == today else "%s %d" % [JobBoard.SHORT_DAYS[JobBoard.weekday(day)], day]
		var row := _money_row(null, label, totals[0] - totals[1], false)
		var detail := Label.new()
		detail.text = "+%s · −%s" % [Palette.format_mz(totals[0]), Palette.format_mz(totals[1])]
		detail.theme_type_variation = &"MutedLabel"
		row.add_child(detail)
		row.move_child(detail, row.get_child_count() - 2)
		_accounts_list.add_child(row)


func _section(text: String) -> Label:
	var section := Label.new()
	section.text = text.to_upper()
	section.theme_type_variation = &"SectionTitle"
	return section


## Une ligne « icône · nom · montant » (vert si positif, rouge si négatif).
func _money_row(icon_texture: Texture2D, text: String, amount: int, strong: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if icon_texture != null:
		var icon := TextureRect.new()
		icon.texture = icon_texture
		icon.custom_minimum_size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.modulate = Color(Palette.ENCRE, 0.75)
		row.add_child(icon)
	var name := Label.new()
	name.text = text
	name.theme_type_variation = &"StrongLabel" if strong else &"Label"
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var value := Label.new()
	value.text = ("+" if amount > 0 else ("−" if amount < 0 else "")) + Palette.format_mz(absi(amount))
	value.theme_type_variation = &"StrongLabel"
	value.add_theme_color_override("font_color", Palette.GAIN if amount > 0 else (Palette.CRITIQUE if amount < 0 else Palette.ENCRE_DOUCE))
	row.add_child(value)
	return row


## Ce que vaudrait la maison à la revente, et l'effet de la beauté de ses pièces sur ce prix.
func _house_value_row() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name := Label.new()
	name.text = "Valeur de la maison"
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var value := Label.new()
	value.text = Palette.format_mz(Neighborhood.price_of(world.lot))
	value.theme_type_variation = &"StrongLabel"
	row.add_child(value)
	box.add_child(row)
	var score := RoomBeauty.house_score(world.lot)
	var detail := Label.new()
	detail.theme_type_variation = &"MutedLabel"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if score < 0.0:
		detail.text = "Pas encore de pièce fermée : la beauté ne compte pas."
	else:
		var effect := roundi((RoomBeauty.price_factor(world.lot) - 1.0) * 100.0)
		detail.text = "Beauté des pièces : %d · %s · prix %s%d %%" % [roundi(score), RoomBeauty.label(score),
				"+" if effect >= 0 else "−", absi(effect)]
	box.add_child(detail)
	return box


func _bar(ratio: float, gain: bool) -> Control:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.max_value = 1.0
	bar.value = clampf(ratio, 0.02, 1.0)
	bar.add_theme_stylebox_override("background", HudTheme.box(Palette.PISTE, 3))
	bar.add_theme_stylebox_override("fill", HudTheme.box(Palette.GAIN if gain else Palette.CRITIQUE, 3))
	return bar


func _show_save_as() -> void:
	_buttons.visible = false
	_save_as.visible = true
	_name_field.text = (SaveManager.current_name + " (copie)") if SaveManager.current_name != "" else "Ma partie"
	_on_copy_name_changed(_name_field.text)
	_name_field.grab_focus()
	_name_field.select_all()


func _show_load() -> void:
	# On enregistre la partie en cours avant d'en ouvrir une autre.
	save_now(false)
	_card.visible = false
	_load_panel.visible = true


# --- Sauvegarder -------------------------------------------------------------------

## Sauvegarde la partie en cours (ou en crée une si elle n'a pas encore d'emplacement).
func save_now(announce := true) -> void:
	if world == null:
		return
	var ok: bool
	if SaveManager.current_slot == "":
		ok = SaveManager.save_as(world, "Ma partie")
	else:
		ok = SaveManager.save_current(world)
	if announce:
		message.emit("Partie enregistrée" if ok else "La sauvegarde a échoué", ok, save_now)


func _confirm_save_as() -> void:
	if _name_field.text.strip_edges() == "":
		return
	var ok := SaveManager.save_as(world, _name_field.text)
	message.emit(("Copie enregistrée : " + SaveManager.current_name) if ok else "La sauvegarde a échoué",
			ok, _confirm_save_as)
	close()


## Un nom vide : le champ passe en erreur et « Enregistrer » est inactif.
func _on_copy_name_changed(text: String) -> void:
	var empty := text.strip_edges() == ""
	_save_as_button.disabled = empty
	var style := HudTheme._padded(HudTheme.box(Color.WHITE, 10, Palette.CRITIQUE if empty else Palette.TRAIT, 2), 12, 8)
	_name_field.add_theme_stylebox_override("normal", style)


# --- Clavier -----------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_S and key.is_command_or_control_pressed():
		save_now()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if visible:
			if _ended.visible:
				pass
			elif _card.visible and _buttons.visible:
				close()
			else:
				_show_buttons()
		elif not _gesture_in_progress():
			open()
		else:
			return
		get_viewport().set_input_as_handled()


## Un tracé ou un objet en main : Échap est pour eux.
func _gesture_in_progress() -> bool:
	return world != null and (world.build_controller.is_busy() or world.buy_controller.is_busy()
			or world.piece_controller.is_busy())
