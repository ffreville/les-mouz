class_name Tutorial
extends Control
## Le premier tutoriel (dans le HUD) : une bulle en haut de l'écran guide la première partie en
## quelques étapes, et entoure la partie de l'écran dont elle parle.
##  - Une étape « à faire » passe toute seule quand le joueur l'a faite (donner un ordre, passer en
##    Construire, construire, acheter un objet) ; une étape « à lire » a un bouton « Suivant ».
##  - « Passer » arrête le tutoriel. Il ne revient pas (réglage `tutoriel/fini` dans
##    user://reglages.cfg) ; le menu du jeu propose de le revoir.
## Les textes disent « touche » sur téléphone et « clique » ailleurs.

const SETTINGS := "user://reglages.cfg"
const BUBBLE_WIDTH := 400.0
## Étapes : [identifiant, titre, texte, cible (voir `_target`), à faire ("" : à lire)].
const STEPS := [
	[&"bienvenue", "Bienvenue chez toi !", "Voici ta famille. Les jauges de gauche montrent ses besoins (faim, énergie, hygiène…) : garde-les hautes pour qu'elle soit de bonne humeur.", &"left", ""],
	[&"ordre", "Donne un ordre", "%s un objet de la maison (le frigo, le canapé, le lit…) puis choisis une action dans le menu.", &"", "ordre"],
	[&"file", "La file d'actions", "Les actions prévues s'affichent ici, dans l'ordre. La croix en annule une. Quand la file est vide, l'autonomie choisit à sa place.", &"right", ""],
	[&"temps", "Le temps", "Pause, vitesse normale, rapide, très rapide. Le jeu se met en pause tout seul quand tu construis.", &"speed", ""],
	[&"construire", "Construire", "Passe en mode Construire avec l'onglet en haut.", &"tabs", "construire"],
	[&"piece", "Une pièce", "Choisis l'outil Pièce, puis glisse sur le terrain : les murs et le sol se posent d'un coup. « Annuler » défait la dernière opération.", &"build", "bati"],
	[&"acheter", "Acheter", "Passe en mode Acheter, choisis un objet dans le catalogue et pose-le dans la maison.", &"tabs", "achat"],
	[&"argent", "L'argent", "Voici ton argent. Une facture arrive tous les 3 jours : paie-la à temps, sinon l'électricité est coupée. Le travail, la boutique et le marché en rapportent.", &"funds", ""],
	[&"menu", "Le menu du jeu", "Le menu contient tes objectifs (avec des primes), la sauvegarde et le retour au quartier. Bonne partie !", &"menu", ""],
]

var _hud: Hud
var _step := -1
var _bubble := PanelContainer.new()
var _title := Label.new()
var _text := Label.new()
var _counter := Label.new()
var _next := Button.new()
var _time := 0.0


## Vrai si le joueur a déjà fini (ou passé) le tutoriel.
static func finished() -> bool:
	var config := ConfigFile.new()
	config.load(SETTINGS)
	return bool(config.get_value("tutoriel", "fini", false))


static func set_finished(value: bool) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS)
	config.set_value("tutoriel", "fini", value)
	config.save(SETTINGS)


func setup(hud: Hud) -> void:
	_hud = hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_bubble()
	EventBus.action_queued.connect(_on_action_queued)
	GameMode.mode_changed.connect(_on_mode_changed)
	EventBus.lot_changed.connect(_on_lot_changed)
	EventBus.item_bought.connect(_on_item_bought)


## Commence (ou recommence) le tutoriel.
func start() -> void:
	set_finished(false)
	_show_step(0)


func is_running() -> bool:
	return _step >= 0


func _build_bubble() -> void:
	_bubble.mouse_filter = Control.MOUSE_FILTER_STOP
	_bubble.add_theme_stylebox_override("panel", HudTheme.box(Palette.PAPIER, 16, Palette.ACCENT, 3, 14))
	_bubble.anchor_left = 0.5
	_bubble.anchor_right = 0.5
	_bubble.offset_left = -BUBBLE_WIDTH / 2
	_bubble.offset_right = BUBBLE_WIDTH / 2
	_bubble.offset_top = 84
	_bubble.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_bubble)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_bubble.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_title.add_theme_font_override("font", HudTheme.font(HudTheme.BALOO, 800))
	_title.add_theme_font_size_override("font_size", 20)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_counter.theme_type_variation = &"MutedLabel"
	head.add_child(_counter)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = BUBBLE_WIDTH - 40
	column.add_child(_text)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	var skip := Button.new()
	skip.text = "Passer le tutoriel"
	skip.theme_type_variation = &"QuietButton"
	skip.focus_mode = Control.FOCUS_NONE
	skip.pressed.connect(_finish)
	buttons.add_child(skip)
	_next.theme_type_variation = &"PrimaryButton"
	_next.focus_mode = Control.FOCUS_NONE
	_next.custom_minimum_size = Vector2(110, 40 if Device.mobile else 34)
	_next.pressed.connect(func() -> void: _show_step(_step + 1))
	buttons.add_child(_next)


func _show_step(index: int) -> void:
	if index >= STEPS.size():
		_finish()
		return
	_step = index
	var spec: Array = STEPS[index]
	_title.text = spec[1]
	var text: String = spec[2]
	_text.text = text % ("Touche" if Device.mobile else "Clique") if "%s" in text else text
	_counter.text = "%d / %d" % [index + 1, STEPS.size()]
	_next.visible = spec[4] == ""
	_next.text = "Terminer" if index == STEPS.size() - 1 else "Suivant"
	visible = true
	queue_redraw()


## Cache le tutoriel sans le marquer fini (la famille s'est éteinte : il reprendra avec la suivante).
func stop() -> void:
	_step = -1
	visible = false


func _finish() -> void:
	_step = -1
	visible = false
	set_finished(true)


## La partie de l'écran dont parle l'étape (null : rien à entourer).
func _target() -> Control:
	if _step < 0 or _hud == null:
		return null
	match STEPS[_step][3]:
		&"left":
			return _hud.left_column
		&"right":
			return _hud.right_panel
		&"speed":
			return _hud.speed_group
		&"tabs":
			return _hud.root.get_node("TopBar/Row/ModeTabs")
		&"build":
			return _hud.build_panel_area
		&"funds":
			return _hud.root.get_node("TopBar/Row/FundsDisplay")
		&"menu":
			return _hud.logo
	return null


# --- Étapes à faire ------------------------------------------------------------------------

func _done(task: String) -> void:
	if _step >= 0 and STEPS[_step][4] == task:
		_show_step(_step + 1)


func _on_action_queued(character: Node, action: RefCounted) -> void:
	var queued := action as QueuedAction
	if not queued.is_autonomous and not queued.is_move_only() and character is Character and not character.is_visitor():
		_done("ordre")


func _on_mode_changed(mode: int) -> void:
	if mode == GameMode.Mode.BUILD:
		_done("construire")
	queue_redraw()


func _on_lot_changed() -> void:
	if GameMode.mode == GameMode.Mode.BUILD:
		_done("bati")


func _on_item_bought(item: Resource, _price: int) -> void:
	if item is PlacedObject:
		_done("achat")


# --- Dessin : le cadre qui pulse autour de la cible ---------------------------------------

func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var target := _target()
	if target == null or not target.is_visible_in_tree():
		return
	var rect := Rect2(target.global_position - global_position, target.size).grow(6)
	var pulse := 0.55 + 0.45 * sin(_time * 4.0)
	draw_style_box(HudTheme.box(Color.TRANSPARENT, 16, Color(Palette.ACCENT, pulse), 4), rect)
