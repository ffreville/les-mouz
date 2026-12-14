class_name Neighborhood
extends RefCounted
## Le quartier d'une partie, sous forme de données de sauvegarde (JSON) :
##   { "name": String, "plots": [ emplacement… ] }
## Un emplacement :
##   { "id", "address", "house_name", "price" (prix d'achat), "lot" (LotSerializer),
##     "household" ({} si personne n'y vit) }
## Un foyer (« household ») :
##   { "family" (Family.to_dict), "funds", "moved_in_day",
##     et, une fois joué : "characters", "bills", "selected", "camera" (voir WorldSerializer) }
## Chaque famille a son argent ; l'heure est commune à tout le quartier.
## Les lieux publics (épicerie, café, parc) sont des emplacements avec "public" (leur sorte) : personne
## n'y habite, on y va en sortie (voir Outings). Ils sont ajoutés à tout quartier (`ensure_public`).

const DEFINITION := "res://data/quartier/quartier.tres"
const ECONOMY := "res://data/settings/economy_settings.tres"
## Prix d'une maison livrée : cette part de ce qu'ont coûté ses murs, sols, ouvertures et objets,
## arrondie à PRICE_STEP.
const PRICE_RATIO := 0.7
const PRICE_STEP := 500
## Compositions des familles tirées au hasard : âges, et lien de chaque membre avec le précédent.
const COMPOSITIONS := [
	[[&"adulte"]],
	[[&"adulte"], [&"adulte", &"couple"]],
	[[&"adulte"], [&"adulte", &"couple"], [&"enfant", &"enfant"]],
	[[&"adulte"], [&"adulte", &"couple"], [&"ado", &"enfant"], [&"enfant", &"fratrie"]],
	[[&"adulte"], [&"ado", &"enfant"]],
	[[&"aine"], [&"adulte", &"enfant"]],
	[[&"adulte"], [&"adulte", &"colocs"]],
	[[&"aine"], [&"aine", &"couple"]],
]


## Un nouveau quartier, d'après sa définition. Avec `families`, des familles tirées au hasard
## emménagent dans autant de maisons (voir NeighborhoodDefinition.starting_families).
static func create(rng: RandomNumberGenerator, families := true) -> Dictionary:
	var definition: NeighborhoodDefinition = load(DEFINITION)
	var plots: Array = []
	for plot_definition in definition.plots:
		var lot: Lot = plot_definition.lot if plot_definition.lot != null else definition.empty_lot
		plots.append({
			"id": String(plot_definition.id),
			"address": plot_definition.address,
			"house_name": plot_definition.house_name,
			"price": price_of(lot),
			"lot": LotSerializer.to_data(lot),
			"household": {},
		})
	var data := {"name": definition.display_name, "plots": plots}
	if families:
		var houses: Array = plots.filter(func(plot: Dictionary) -> bool: return plot["house_name"] != "")
		houses.shuffle()
		var taken_names: Array = []
		var taken_families: Array = []
		for i in mini(definition.starting_families, houses.size()):
			var family := random_family(rng, taken_names, taken_families)
			var plot: Dictionary = houses[i]
			# Une famille déjà installée a payé sa maison et garde de quoi voir venir.
			var funds := maxi(start_funds() - int(plot["price"]), 2000) + rng.randi_range(0, 20) * 100
			plot["household"] = {"family": family.to_dict(), "funds": funds, "moved_in_day": 0,
					"mode": NeighborhoodLife.LOCALS}
	# Les lieux publics, après les familles (personne n'y emménage).
	ensure_public(data)
	return data


## Ajoute au quartier les lieux publics qui lui manquent (anciennes parties), et remet leur terrain à
## jour d'après le jeu (on ne les modifie pas en jouant).
static func ensure_public(data: Dictionary) -> void:
	var definition: NeighborhoodDefinition = load(DEFINITION)
	for place in definition.public_places:
		var entry := plot(data, String(place.id))
		if entry.is_empty():
			entry = {"id": String(place.id), "household": {}}
			data["plots"].append(entry)
		entry["address"] = place.address
		entry["house_name"] = place.house_name
		entry["public"] = String(place.public)
		entry["price"] = 0
		entry["lot"] = LotSerializer.to_data(place.lot)


static func is_public(plot_data: Dictionary) -> bool:
	return plot_data.get("public", "") != ""


## Les emplacements où l'on peut habiter (sans les lieux publics).
static func homes(data: Dictionary) -> Array:
	return data.get("plots", []).filter(func(p: Dictionary) -> bool: return not is_public(p))


## Les lieux publics du quartier.
static func public_places(data: Dictionary) -> Array:
	return data.get("plots", []).filter(func(p: Dictionary) -> bool: return is_public(p))


## Budget d'une famille qui arrive dans le quartier.
static func start_funds() -> int:
	return (load(ECONOMY) as EconomySettings).start_funds


## L'emplacement `id` du quartier ({} s'il n'existe pas).
static func plot(data: Dictionary, id: String) -> Dictionary:
	for entry in data.get("plots", []):
		if entry["id"] == id:
			return entry
	return {}


static func has_household(plot_data: Dictionary) -> bool:
	return not plot_data.get("household", {}).is_empty()


## Nombre de familles installées.
static func household_count(data: Dictionary) -> int:
	return data.get("plots", []).filter(has_household).size()


# --- Déménager -----------------------------------------------------------------------

## Ce que rapporte la vente d'une maison, meubles compris (au prix d'une maison à vendre).
static func sale_value(plot_data: Dictionary) -> int:
	return price_of(LotSerializer.from_data(plot_data["lot"]))


## Devis d'un déménagement de l'emplacement `from_id` vers `to_id` :
## { "sale", "price", "funds", "after", "problem" ("" s'il est possible) }.
static func move_quote(data: Dictionary, from_id: String, to_id: String) -> Dictionary:
	var from := plot(data, from_id)
	var to := plot(data, to_id)
	var quote := {"sale": 0, "price": 0, "funds": 0, "after": 0, "problem": ""}
	if not has_household(from) or to.is_empty() or from_id == to_id:
		quote["problem"] = "Choisis un autre emplacement."
		return quote
	if has_household(to):
		quote["problem"] = "Une famille vit déjà ici."
		return quote
	if is_public(to):
		quote["problem"] = "C'est un lieu public : on ne peut pas y habiter."
		return quote
	quote["sale"] = sale_value(from)
	quote["price"] = int(to["price"])
	quote["funds"] = int(from["household"].get("funds", 0))
	quote["after"] = quote["funds"] + quote["sale"] - quote["price"]
	if quote["after"] < 0:
		quote["problem"] = "Il manque %s." % Palette.format_mz(-quote["after"])
	return quote


## Déménage la famille de `from_id` vers `to_id` : elle vend sa maison (qui est remise en vente),
## paie la nouvelle et y emporte tout ce qu'elle est (Mouz, métiers, compétences, relations).
static func move(data: Dictionary, from_id: String, to_id: String, day: int) -> bool:
	var quote := move_quote(data, from_id, to_id)
	if quote["problem"] != "":
		return false
	var from := plot(data, from_id)
	var to := plot(data, to_id)
	var household: Dictionary = from["household"]
	household["funds"] = quote["after"]
	household["moved_in_day"] = day
	# Dans la nouvelle maison, on repart des cases d'arrivée et d'une caméra neuve.
	for entry in household.get("characters", []):
		entry.erase("position")
	household.erase("camera")
	to["household"] = household
	vacate(data, from_id, Family.from_dict(household["family"]).family_name)
	# Les relations avec les voisins suivent la famille (elles sont rangées par emplacement).
	var relations: Dictionary = data.get("relationships", {})
	for key in relations.keys():
		var parts: PackedStringArray = key.split("|")
		var changed := false
		for i in parts.size():
			if parts[i].get_slice("/", 0) == from_id:
				parts[i] = to_id + "/" + parts[i].get_slice("/", 1)
				changed = true
		if changed:
			var value = relations[key]
			relations.erase(key)
			parts.sort()
			relations["|".join(parts)] = value
	return true


## Plus personne n'habite l'emplacement : la maison est à vendre ; une maison bâtie sur un terrain
## libre prend le nom de la famille partie.
static func vacate(data: Dictionary, plot_id: String, family_name: String) -> void:
	var from := plot(data, plot_id)
	if from.is_empty():
		return
	from["household"] = {}
	var lot := LotSerializer.from_data(from["lot"])
	from["price"] = price_of(lot)
	if from["house_name"] == "" and (not lot.walls.is_empty() or not lot.objects.is_empty()):
		from["house_name"] = "La maison des %s" % family_name
	elif lot.walls.is_empty() and lot.objects.is_empty():
		from["house_name"] = ""


## Ce qu'ont coûté les murs, sols, ouvertures et objets d'un terrain.
static func lot_value(lot: Lot) -> int:
	var total := 0
	for fence in lot.fences.values():
		total += fence.price
	if lot.roof != null:
		total += lot.roof.price
	for water in lot.pool.values():
		total += water.price
	for level in lot.levels:
		for wall in level.walls.values():
			total += wall.price
		for floor_piece in level.floors.values():
			total += floor_piece.price
		for opening in level.openings:
			total += opening.price
		for paper in level.wallpapers.values():
			total += paper.price
		for placed in level.objects:
			total += placed.price
	return total


## Prix d'achat d'un terrain (0 pour un terrain nu).
static func price_of(lot: Lot) -> int:
	return int(round(lot_value(lot) * PRICE_RATIO * RoomBeauty.price_factor(lot) / PRICE_STEP)) * PRICE_STEP


## Une famille tirée au hasard, avec un nom et des prénoms pas encore pris dans le quartier.
static func random_family(rng: RandomNumberGenerator, taken_names: Array = [], taken_families: Array = []) -> Family:
	var family := Family.new()
	var names: Array = NameIdeas.FAMILY_NAMES.filter(func(n: String) -> bool: return not n in taken_families)
	family.family_name = names[rng.randi_range(0, names.size() - 1)] if not names.is_empty() else NameIdeas.family_name(rng)
	taken_families.append(family.family_name)
	var composition: Array = COMPOSITIONS[rng.randi_range(0, COMPOSITIONS.size() - 1)]
	var previous := {}
	for entry in composition:
		var look := MouzAppearance.new()
		look.age = entry[0]
		look.sex = &"femme" if rng.randf() < 0.5 else &"homme"
		# Un couple est mixte une fois sur deux… et pas toujours.
		if entry.size() > 1 and entry[1] == &"couple" and rng.randf() < 0.8:
			look.sex = &"homme" if previous["appearance"].sex == &"femme" else &"femme"
		look.randomize_look(rng)
		var first_name := NameIdeas.first_name(look.sex, rng, taken_names)
		taken_names.append(first_name)
		var member := family.add_member(first_name, look)
		if entry.size() > 1 and not previous.is_empty():
			# Le lien se lit « le précédent est … du nouveau » : un parent puis son enfant.
			family.set_link(previous["id"], member["id"], _link_from_previous(entry[1]))
		previous = member
	return family


## Dans COMPOSITIONS, le lien dit ce qu'est le nouveau membre pour le précédent (« enfant ») ;
## Family.set_link(a, b, kind) dit ce qu'est `a` pour `b`.
static func _link_from_previous(kind: StringName) -> StringName:
	match kind:
		&"enfant":
			return &"parent"
		&"parent":
			return &"enfant"
	return kind
