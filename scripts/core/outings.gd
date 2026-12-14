class_name Outings
extends Node
## Les sorties dans les lieux publics, et ce qu'on y fait (enfant du monde).
##  - Le téléphone d'un Mouz propose « Sortir… » : toute la famille part pour l'épicerie, le café ou le
##    parc, et y arrive TRAVEL_MINUTES plus tard. Là-bas, « Rentrer à la maison ». Pendant une sortie,
##    la maison attend (rien n'y bouge), on ne construit ni n'achète, et la sortie est sauvegardée.
##  - L'épicerie : « Faire les courses » (rayon, 40 Mz) remplit le garde-manger de GROCERY_PORTIONS
##    portions. À la maison, chaque repas qui coûte de l'argent prend une portion à la place : manger
##    revient bien moins cher quand on fait ses courses.
##  - Le parc a un marché : « Vendre au marché » (étal, 1 h) écoule une partie du stock de la boutique
##    (voir Shop) au prix normal moins MARKET_DISCOUNT, sans attendre les clients.
##  - Le café et le parc : des activités (café, musique, jeux, balançoire…) et des voisins à croiser
##    (voir Visits, qui en fait venir souvent dans un lieu public).
##  - Horaires (OPENING_HOURS) : on n'y va pas fermé ; à la fermeture, on est invité à rentrer.

const KIND_NAMES := {&"epicerie": "Épicerie", &"cafe": "Café", &"parc": "Parc et marché"}
const DESCRIPTIONS := {
	&"epicerie": "On y fait les courses : le garde-manger se remplit et les repas à la maison coûtent bien moins cher.",
	&"cafe": "Un café, de la musique et des jeux de société ; les voisins s'y retrouvent.",
	&"parc": "Des allées, des jeux et des fleurs, et un marché où vendre les produits de sa boutique.",
}
## Icônes des lieux dans le menu « Sortir » (assets/icons/ink/) : celles du brief n° 11 si elles sont
## là (`epicerie`, `cafe`, `parc`), sinon des icônes déjà existantes.
const ICONS := {&"epicerie": ["epicerie", "acheter"], &"cafe": ["cafe"], &"parc": ["parc", "jardin"]}


static func icon(kind_id: StringName) -> Texture2D:
	for name in ICONS.get(kind_id, []):
		var path := "res://assets/icons/ink/%s.svg" % name
		if ResourceLoader.exists(path):
			return load(path)
	return load("res://assets/icons/ink/quitter.svg")
## Heures d'ouverture [ouverture, fermeture] ; le parc ne ferme pas.
const OPENING_HOURS := {&"epicerie": Vector2i(8, 20), &"cafe": Vector2i(7, 23)}
const TRAVEL_MINUTES := 15.0
const GROCERIES := &"faire_courses"
const MARKET := &"vendre_marche"
const GROCERY_PORTIONS := 10
const PANTRY_MAX := 30
## Au marché : nombre de produits vendus par séance (plus un par MARKET_CHARISMA niveaux de Charisme)
## et remise sur le prix normal.
const MARKET_ITEMS := 2
const MARKET_CHARISMA := 3
const MARKET_DISCOUNT := 0.1

var world: World
## Lieu public où se trouve la famille ("" : à la maison).
var place := ""
## Portions du garde-manger.
var pantry := 0
var _warned_closing := -1


func setup(p_world: World, p_place: String) -> void:
	world = p_world
	place = p_place
	EventBus.action_finished.connect(_on_action_finished)
	GameClock.minute_changed.connect(_on_minute_changed)


func is_out() -> bool:
	return place != ""


## La sorte du lieu où l'on est (`epicerie`, `cafe`, `parc`), ou &"".
func kind() -> StringName:
	if place == "":
		return &""
	return StringName(Neighborhood.plot(SaveManager.neighborhood, place).get("public", ""))


static func is_open(kind_id: StringName, hour: int) -> bool:
	if not OPENING_HOURS.has(kind_id):
		return true
	var hours: Vector2i = OPENING_HOURS[kind_id]
	return hour >= hours.x and hour < hours.y


## Les lieux publics du quartier : [{ "id", "name", "kind", "problem" }].
func places() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for plot in Neighborhood.public_places(SaveManager.neighborhood):
		var kind_id := StringName(plot["public"])
		var problem := ""
		if not is_open(kind_id, GameClock.get_hour()):
			var hours: Vector2i = OPENING_HOURS[kind_id]
			problem = "fermé, ouvre à %d h" % hours.x
		result.append({"id": plot["id"], "name": plot["house_name"], "kind": kind_id, "problem": problem})
	return result


## Toute la famille part pour ce lieu public.
func go_out(place_id: String) -> void:
	if not world.use_save:
		return
	SaveManager.go_out(world, place_id, TRAVEL_MINUTES)


func go_home() -> void:
	if not world.use_save:
		return
	SaveManager.go_home(world, TRAVEL_MINUTES)


# --- Garde-manger --------------------------------------------------------------------------

## Vrai si ce repas se prend sur le garde-manger (à la maison, avec des portions).
func covers(action: ActionDefinition) -> bool:
	return action.cost > 0 and pantry > 0 and not is_out() and float(action.need_gains.get(&"faim", 0.0)) > 0.0


## Prend une portion pour ce repas. Renvoie false s'il faut payer.
func use_pantry(action: ActionDefinition) -> bool:
	if not covers(action):
		return false
	pantry -= 1
	if pantry == 0:
		EventBus.notice.emit("Le garde-manger est vide : les repas se paient au prix fort. Faites les courses à l'épicerie.")
	return true


# --- Actions des lieux publics ------------------------------------------------------------

## Pourquoi cette action d'un lieu public n'est pas possible ("" si elle l'est).
func problem_for(action: ActionDefinition) -> String:
	if is_out() and not is_open(kind(), GameClock.get_hour()):
		return "fermé"
	if action.id == GROCERIES and pantry >= PANTRY_MAX:
		return "garde-manger plein"
	if action.id == MARKET and world.shop.stock.is_empty():
		return "rien à vendre (stock de la boutique vide)"
	return ""


func _on_action_finished(character: Node, action: RefCounted) -> void:
	var queued := action as QueuedAction
	if queued.definition == null or not character in world.characters:
		return
	match queued.definition.id:
		GROCERIES:
			var added := mini(GROCERY_PORTIONS, PANTRY_MAX - pantry)
			pantry += added
			EventBus.notice.emit("%s a fait les courses : %d portions au garde-manger (%d en tout)." % [
					character.get_display_name(), added, pantry])
		MARKET:
			_sell_at_market(character)


## Vend au marché quelques produits du stock de la boutique.
func _sell_at_market(seller: Character) -> void:
	var shop := world.shop
	var count := MARKET_ITEMS + seller.skills.level(&"charisme") / MARKET_CHARISMA
	var total := 0
	var sold := 0
	for i in count:
		if shop.stock.is_empty():
			break
		var item: Dictionary = shop.stock.pop_front()
		total += int(round(Shop.value_of(item["kind"], int(item["quality"])) * (1.0 - MARKET_DISCOUNT)))
		sold += 1
	if sold == 0:
		return
	Wallet.receive(total, &"boutique")
	EventBus.home_income.emit(seller, total)
	EventBus.notice.emit("%s a vendu %d produit%s au marché : +%s" % [seller.get_display_name(), sold,
			"s" if sold > 1 else "", Palette.format_mz(total)])
	shop.changed.emit()


func _on_minute_changed(day: int, hour: int, _minute: int) -> void:
	# Monde en train d'être quitté (changement de scène) : l'horloge tourne encore une image.
	if not is_inside_tree():
		return
	if not is_out() or is_open(kind(), hour) or _warned_closing == day:
		return
	_warned_closing = day
	EventBus.notice.emit("%s ferme : il est temps de rentrer à la maison (téléphone d'un Mouz)." \
			% Neighborhood.plot(SaveManager.neighborhood, place).get("house_name", "Le lieu"))


func to_dict() -> Dictionary:
	return {"pantry": pantry}


func restore(data: Dictionary) -> void:
	pantry = int(data.get("pantry", 0))
