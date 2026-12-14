class_name Accounts
extends Node
## Les comptes de la famille (enfant du monde) : chaque mouvement d'argent (EventBus.money_moved)
## est rangé par jour et par poste, en entrées et en sorties, sur les KEEP_DAYS derniers jours.
## La page « Comptes » du menu du jeu en fait le bilan (voir PauseMenu).
## Un poste peut avoir des entrées et des sorties : la maison (achats et reventes), par exemple.

## Postes, dans l'ordre d'affichage : [identifiant, nom, icône].
const CATEGORIES := [
	[&"salaires", "Salaires", "mz"],
	[&"boutique", "Boutique et marché", "boutique"],
	[&"travaux", "Travaux à la maison", "peindre"],
	[&"primes", "Primes et cadeaux", "valider"],
	[&"factures", "Factures", "alerte"],
	[&"courses", "Courses et sorties", "epicerie"],
	[&"maison", "Maison et meubles", "construire"],
	[&"reparations", "Réparations", "deco"],
	[&"divers", "Divers", "prix"],
]
const KEEP_DAYS := 14
## Période du bilan (jours, aujourd'hui compris).
const SUMMARY_DAYS := 7

## Jour (texte) → {poste: [entrées, sorties]} (sorties en positif).
var days: Dictionary = {}


func setup() -> void:
	EventBus.money_moved.connect(_on_money_moved)


static func category_name(id: StringName) -> String:
	for entry in CATEGORIES:
		if entry[0] == id:
			return entry[1]
	return String(id)


static func category_icon(id: StringName) -> Texture2D:
	for entry in CATEGORIES:
		if entry[0] == id:
			return load("res://assets/icons/ink/%s.svg" % entry[2])
	return null


func _on_money_moved(delta: int, category: StringName) -> void:
	if not is_inside_tree():
		return
	var key := str(GameClock.get_day())
	var day: Dictionary = days.get(key, {})
	var known := CATEGORIES.any(func(entry: Array) -> bool: return entry[0] == category)
	var id := String(category) if known else "divers"
	var pair: Array = day.get(id, [0, 0])
	if delta > 0:
		pair[0] += delta
	else:
		pair[1] -= delta
	day[id] = pair
	days[key] = day
	_forget_old()


func _forget_old() -> void:
	var oldest := GameClock.get_day() - KEEP_DAYS + 1
	for key in days.keys():
		if int(key) < oldest:
			days.erase(key)


## Entrées et sorties d'un jour : [entrées, sorties].
func day_totals(day: int) -> Array:
	var result := [0, 0]
	for pair in days.get(str(day), {}).values():
		result[0] += int(pair[0])
		result[1] += int(pair[1])
	return result


## Bilan des `count` derniers jours par poste : [[poste, entrées, sorties]], les plus gros d'abord.
func by_category(count := SUMMARY_DAYS) -> Array:
	var totals := {}
	var today := GameClock.get_day()
	for day in range(today - count + 1, today + 1):
		for id in days.get(str(day), {}):
			var pair: Array = days[str(day)][id]
			var total: Array = totals.get(id, [0, 0])
			total[0] += int(pair[0])
			total[1] += int(pair[1])
			totals[id] = total
	var result := []
	for entry in CATEGORIES:
		var id := String(entry[0])
		if totals.has(id):
			result.append([entry[0], totals[id][0], totals[id][1]])
	result.sort_custom(func(a: Array, b: Array) -> bool: return absi(a[1] - a[2]) > absi(b[1] - b[2]))
	return result


## Entrées et sorties des `count` derniers jours : [entrées, sorties].
func summary(count := SUMMARY_DAYS) -> Array:
	var result := [0, 0]
	var today := GameClock.get_day()
	for day in range(today - count + 1, today + 1):
		var totals := day_totals(day)
		result[0] += totals[0]
		result[1] += totals[1]
	return result


func to_dict() -> Dictionary:
	return days.duplicate(true)


func restore(data: Dictionary) -> void:
	days = {}
	for key in data:
		var day := {}
		for id in data[key]:
			var pair: Array = data[key][id]
			day[String(id)] = [int(pair[0]), int(pair[1])]
		days[String(key)] = day
