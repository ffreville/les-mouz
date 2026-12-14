class_name Mortality
extends Node
## Conséquences des besoins au plus bas (enfant du monde) :
##  - **Énergie à zéro** : le Mouz s'évanouit là où il est, allongé par terre pendant
##    `FAINT_MINUTES`, puis se relève avec un peu d'énergie. On ne peut rien lui demander entre-temps.
##  - **Faim à zéro** : il commence à mourir de faim. Après `WEAK_HOURS` heures sans manger, il est
##    très faible ; après `STARVE_HOURS` heures, il meurt. Manger (même un en-cas) arrête le compte.
## À sa mort, la famille est prévenue et en deuil (plaisir et social en baisse), une pierre tombale
## à son nom est posée dans le jardin et il quitte la famille. Quand il ne reste plus personne,
## la famille s'éteint (`EventBus.family_ended`) : la maison est remise en vente.
##  - **Noyade** : un Mouz qui tombe à zéro d'énergie en nageant se noie (après un avertissement
##    sous `TIRED_SWIM` d'énergie).
##  - **Incendie** : un Mouz dans une pièce où un objet brûle (dehors : à une case du feu) respire
##    la fumée ; endormi ou évanoui, deux fois plus vite. Au bout de `SMOKE_MINUTES`, il meurt.
##    Hors de la fumée, le compte redescend.
## Au travail ou à l'école, le compte de faim s'arrête (on y mange). Chaque mort se désactive
## dans le menu du jeu (« Mort des Mouz », réglages `jeu/mort_<cause>` de user://reglages.cfg) ;
## l'évanouissement reste.

const SETTINGS := "user://reglages.cfg"
## Heures passées la faim à zéro avant d'être « très faible », puis de mourir.
const WEAK_HOURS := 12.0
const STARVE_HOURS := 24.0
## Sous ce seuil, le besoin compte comme vide.
const EMPTY := 0.5
## Évanouissement : durée et énergie retrouvée au réveil.
const FAINT_MINUTES := 120.0
const WAKE_ENERGY := 25.0
## Deuil des autres membres de la famille.
const GRIEF := {&"plaisir": -45.0, &"social": -20.0}
const TOMB := preload("res://data/catalog/objects/tombe.tres")
## Heures pendant lesquelles la bulle des autres membres montre le deuil.
const MOURNING_HOURS := 6.0
const FAINTED_ICON := preload("res://assets/icons/ink/evanoui.svg")
const HUNGRY_ICON := preload("res://assets/icons/ink/affame.svg")
const MOURNING_ICON := preload("res://assets/icons/ink/deuil.svg")
const SMOKE_ICON := preload("res://assets/icons/ink/feu.svg")
## Causes de mort, dans l'ordre du menu : nom du réglage et explication.
const CAUSES := [
	[&"faim", "De faim", "Un jour entier sans manger."],
	[&"noyade", "Noyade", "À bout de forces dans la piscine."],
	[&"incendie", "Dans un incendie", "Trop longtemps dans la fumée d'un feu."],
]
## Énergie sous laquelle un nageur est prévenu qu'il risque de se noyer.
const TIRED_SWIM := 12.0
## Minutes de fumée avant de mourir (endormi ou évanoui, elles comptent double).
const SMOKE_MINUTES := 90.0
const SLEEP_ACTIONS: Array[StringName] = [&"dormir", &"sieste", &"sieste_hamac", &"lire_au_lit"]

## Causes de mort activées (réglages partagés par toutes les parties).
static var _allowed: Dictionary[StringName, bool] = {&"faim": true, &"noyade": true, &"incendie": true}

var world: World
## Minutes passées la faim à zéro, par Mouz (id de fiche).
var starving: Dictionary[String, float] = {}
## Minutes d'évanouissement restantes, par Mouz (id de fiche).
var fainted: Dictionary[String, float] = {}
## Minutes de deuil restantes (bulle), par Mouz (id de fiche).
var mourning: Dictionary[String, float] = {}
## Minutes de fumée respirée, par Mouz (id de fiche).
var smoke: Dictionary[String, float] = {}
## Nageurs déjà prévenus qu'ils sont à bout de forces.
var _warned_swimmers: Dictionary[String, bool] = {}


static func load_setting() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS) != OK:
		return
	# L'ancien réglage unique (« jeu/mort ») sert de valeur par défaut.
	var legacy := bool(config.get_value("jeu", "mort", true))
	for cause in _allowed:
		_allowed[cause] = bool(config.get_value("jeu", "mort_" + String(cause), legacy))


## Cette cause de mort est activée.
static func allows(cause: StringName) -> bool:
	return _allowed.get(cause, true)


static func set_allowed(cause: StringName, value: bool) -> void:
	_allowed[cause] = value
	var config := ConfigFile.new()
	config.load(SETTINGS)
	config.set_value("jeu", "mort_" + String(cause), value)
	config.save(SETTINGS)


## Nombre de causes de mort activées.
static func allowed_count() -> int:
	return _allowed.values().count(true)


func setup(p_world: World) -> void:
	world = p_world
	load_setting()
	GameClock.ticked.connect(_on_ticked)


func _on_ticked(game_minutes: float) -> void:
	if not is_inside_tree() or game_minutes <= 0.0:
		return
	for character in world.characters.duplicate():
		if not is_instance_valid(character):
			continue
		_update_faint(character, game_minutes)
		if is_instance_valid(character) and character in world.characters:
			_update_hunger(character, game_minutes)
		if is_instance_valid(character) and character in world.characters:
			_update_smoke(character, game_minutes)
		if is_instance_valid(character) and character in world.characters:
			_update_bubble(character, game_minutes)


## La bulle d'état : évanoui (temps restant), affamé (vers la mort), en deuil.
func _update_bubble(character: Character, game_minutes: float) -> void:
	var id := String(character.profile.id)
	if mourning.has(id):
		mourning[id] -= game_minutes
		if mourning[id] <= 0.0:
			mourning.erase(id)
	var bubble := character.bubble
	if smoke.has(id):
		bubble.status = SMOKE_ICON
		bubble.status_progress = smoke[id] / SMOKE_MINUTES if allows(&"incendie") else -1.0
	elif fainted.has(id):
		bubble.status = FAINTED_ICON
		bubble.status_progress = 1.0 - fainted[id] / FAINT_MINUTES
	elif starving.has(id):
		bubble.status = HUNGRY_ICON
		bubble.status_progress = starving[id] / (STARVE_HOURS * 60.0) if allows(&"faim") else -1.0
	elif mourning.has(id):
		bubble.status = MOURNING_ICON
		bubble.status_progress = -1.0
	else:
		bubble.status = null


# --- Évanouissement -------------------------------------------------------------------

func _update_faint(character: Character, game_minutes: float) -> void:
	var id := String(character.profile.id)
	if fainted.has(id):
		fainted[id] -= game_minutes
		if fainted[id] <= 0.0:
			wake(character)
		return
	if character.is_away():
		return
	var energy := character.needs.get_value(&"energie")
	if character.swimmer.active and energy < TIRED_SWIM and allows(&"noyade") and not _warned_swimmers.has(id):
		_warned_swimmers[id] = true
		Sfx.play(&"alerte", -2.0)
		EventBus.notice.emit("%s est à bout de forces dans la piscine : il faut sortir de l'eau !" \
				% character.get_display_name())
	if not character.swimmer.active:
		_warned_swimmers.erase(id)
	if energy > EMPTY:
		return
	if character.swimmer.active and allows(&"noyade"):
		die(character, &"noyade")
		return
	faint(character)


## Le Mouz s'évanouit là où il est (il lâche ce qu'il faisait).
func faint(character: Character, minutes := FAINT_MINUTES) -> void:
	var id := String(character.profile.id)
	fainted[id] = minutes
	_drop_everything(character)
	character.fainted = true
	Sfx.play(&"alerte", -2.0)
	EventBus.notice.emit("%s s'est %s d'épuisement ! Il faut dormir avant de tomber." \
			% [character.get_display_name(), _agree(character, "évanoui")])
	EventBus.character_fainted.emit(character, true)


func wake(character: Character) -> void:
	fainted.erase(String(character.profile.id))
	character.fainted = false
	character.needs.change(&"energie", WAKE_ENERGY)
	EventBus.notice.emit("%s reprend ses esprits." % character.get_display_name())
	EventBus.character_fainted.emit(character, false)


# --- Faim -----------------------------------------------------------------------------

func _update_hunger(character: Character, game_minutes: float) -> void:
	var id := String(character.profile.id)
	if character.needs.get_value(&"faim") > EMPTY:
		if starving.has(id):
			starving.erase(id)
		return
	if character.is_away():
		return
	var before: float = starving.get(id, 0.0)
	var now := before + game_minutes
	starving[id] = now
	var name := character.get_display_name()
	if before == 0.0:
		Sfx.play(&"alerte", -2.0)
		EventBus.notice.emit("%s meurt de faim ! Vite, à manger (frigo, en-cas, café du quartier)." % name)
	elif before < WEAK_HOURS * 60.0 and now >= WEAK_HOURS * 60.0:
		Sfx.play(&"alerte")
		EventBus.notice.emit("%s est très %s : sans manger, %s ne tiendra plus longtemps." \
				% [name, _agree(character, "faible", "faible"), _pronoun(character)])
	if allows(&"faim") and now >= STARVE_HOURS * 60.0:
		die(character, &"faim")


## Heures restantes avant de mourir de faim (-1 s'il ne meurt pas de faim).
func hours_left(character: Character) -> float:
	var id := String(character.profile.id)
	if not allows(&"faim") or not starving.has(id):
		return -1.0
	return maxf(0.0, STARVE_HOURS - starving[id] / 60.0)


# --- Fumée ---------------------------------------------------------------------------

func _update_smoke(character: Character, game_minutes: float) -> void:
	var id := String(character.profile.id)
	if character.is_away() or not _in_smoke(character):
		if smoke.has(id):
			smoke[id] -= game_minutes
			if smoke[id] <= 0.0:
				smoke.erase(id)
		return
	var asleep := character.fainted or (character.queue.current() != null \
			and character.queue.current().definition != null \
			and character.queue.current().definition.id in SLEEP_ACTIONS)
	if not smoke.has(id):
		smoke[id] = 0.0
		Sfx.play(&"alerte", -2.0)
		EventBus.notice.emit("%s respire la fumée : il faut sortir de la pièce !" % character.get_display_name())
	smoke[id] += game_minutes * (2.0 if asleep else 1.0)
	if allows(&"incendie") and smoke[id] >= SMOKE_MINUTES:
		die(character, &"incendie")


## Dans une pièce où quelque chose brûle (dehors : à une case du feu).
func _in_smoke(character: Character) -> bool:
	var fires := world.mishaps.burning()
	if fires.is_empty():
		return false
	var nav_cell := character.get_cell()
	var cell := Levels.flat(nav_cell)
	var room := world.beauty.room_cells_at(cell, character.level)
	for fire in fires:
		if fire.level != character.level:
			continue
		var rect: Rect2i = fire.placed.footprint()
		if room.is_empty():
			if rect.grow(1).has_point(cell):
				return true
			continue
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				if room.has(Vector2i(x, y)):
					return true
	return false


# --- Décès ----------------------------------------------------------------------------

## Le Mouz meurt : deuil, pierre tombale, il quitte la famille (et le monde).
func die(character: Character, cause: StringName) -> void:
	if character not in world.characters:
		return
	var id := String(character.profile.id)
	var name := character.get_display_name()
	var level := character.level
	var cell := Levels.flat(character.get_cell())
	starving.erase(id)
	fainted.erase(id)
	smoke.erase(id)
	_drop_everything(character)
	for other in world.people:
		if other == character:
			continue
		for action in other.queue.items.duplicate():
			if action.target_character == character:
				other.queue.cancel(action)
	# Deuil : d'autant plus dur que la relation était forte.
	for other in world.characters:
		if other == character:
			continue
		var closeness := clampf(other.relationships.get_value(character) / 100.0, 0.0, 1.0)
		for need_id in GRIEF:
			other.needs.change(need_id, GRIEF[need_id] * (0.5 + closeness))
		mourning[String(other.profile.id)] = MOURNING_HOURS * 60.0
	_place_tomb(cell, level, "Ici repose %s, %s le jour %d" % [name, cause_text(character, cause), GameClock.get_day()])
	Sfx.play(&"alerte")
	EventBus.notice.emit("%s %s %s. La famille est en deuil." \
			% [name, "s'est" if cause == &"noyade" else "est", cause_text(character, cause)])
	EventBus.character_died.emit(character, cause)
	for other in world.people:
		if other != character:
			other.relationships.forget(character)
	world.characters.erase(character)
	world.people.erase(character)
	var member := world.family.find(id)
	if not member.is_empty():
		world.family.remove_member(member)
	if world.selection.selected == character:
		world.selection.selected = null
		if not world.characters.is_empty():
			world.selection.select(world.characters[0])
	character.queue_free()
	if world.characters.is_empty():
		EventBus.family_ended.emit()


## Pierre tombale : dans le jardin près de l'endroit du décès, sinon sur une case libre de son étage.
func _place_tomb(cell: Vector2i, level: int, text: String) -> void:
	var spot := _tomb_cell(cell, level)
	if spot.is_empty():
		return
	var placed := PlacedObject.new()
	placed.definition = TOMB
	placed.cell = spot["cell"]
	placed.rotation = 2
	placed.collection = TOMB.default_collection()
	placed.label = text
	Wallet.stamp(placed, 0)
	world.lot.level(spot["level"]).objects.append(placed)
	EventBus.lot_changed.emit()


## { "cell", "level" } de la meilleure case pour la tombe ({} s'il n'y en a pas).
func _tomb_cell(from: Vector2i, level: int) -> Dictionary:
	var lot := world.lot
	var best := {}
	var best_score := INF
	for floor_level in ([0, level] if level != 0 else [0]):
		for y in range(1, lot.size.y - 1):
			for x in range(1, lot.size.x - 1):
				var cell := Vector2i(x, y)
				var nav_cell := Levels.nav(cell, floor_level)
				if not world.navigation.is_walkable(nav_cell) or lot.blocking_object_at(cell, floor_level) != null:
					continue
				if floor_level == 0 and lot.pool.has(cell):
					continue
				var outdoor: bool = floor_level == 0 and world.weather.is_outdoor_cell(cell) and not lot.floors.has(cell)
				# Le jardin d'abord, puis le plus près ; une case qui garde un passage autour.
				var score := Vector2(cell - from).length() + (0.0 if outdoor else 500.0) \
						+ (0.0 if _walkable_around(nav_cell) >= 3 else 200.0)
				if score < best_score:
					best_score = score
					best = {"cell": cell, "level": floor_level}
	return best


func _walkable_around(nav_cell: Vector2i) -> int:
	var count := 0
	for step in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if world.navigation.is_walkable(nav_cell + step):
			count += 1
	return count


func _drop_everything(character: Character) -> void:
	for action in character.queue.items.duplicate():
		character.queue.cancel(action)
	character.mover.stop()
	character.leave_stairs()
	character.stand_up()
	if character.swimmer.active:
		character.swimmer.stop()


# --- Sauvegarde -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"starving": starving.duplicate(), "fainted": fainted.duplicate(), "mourning": mourning.duplicate(),
			"smoke": smoke.duplicate()}


func restore(data: Dictionary) -> void:
	starving.clear()
	fainted.clear()
	var ids := {}
	for character in world.characters:
		ids[String(character.profile.id)] = character
	for id in data.get("starving", {}):
		if ids.has(id):
			starving[id] = float(data["starving"][id])
	smoke.clear()
	for id in data.get("smoke", {}):
		if ids.has(id):
			smoke[id] = float(data["smoke"][id])
	mourning.clear()
	for id in data.get("mourning", {}):
		if ids.has(id):
			mourning[id] = float(data["mourning"][id])
	for id in data.get("fainted", {}):
		if ids.has(id):
			fainted[id] = float(data["fainted"][id])
			ids[id].fainted = true


# --- Texte ----------------------------------------------------------------------------

## « morte de faim », « noyé », « mort dans l'incendie ».
static func cause_text(character: Character, cause: StringName) -> String:
	match cause:
		&"noyade":
			return _agree(character, "noyé")
		&"incendie":
			return _agree(character, "mort") + " dans l'incendie"
	return _agree(character, "mort") + " de faim"


static func _agree(character: Character, masculine: String, feminine := "") -> String:
	var female := character.profile.appearance != null and character.profile.appearance.sex == &"femme"
	if not female:
		return masculine
	return feminine if feminine != "" else masculine + "e"


static func _pronoun(character: Character) -> String:
	return "elle" if _agree(character, "il", "elle") == "elle" else "il"

