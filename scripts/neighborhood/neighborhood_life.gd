class_name NeighborhoodLife
extends RefCounted
## La vie du quartier, jour après jour, sur les données du quartier (voir Neighborhood).
## Deux sortes de familles (`household["mode"]`) :
##  - les **familles jouées** (`jouee`) : celles qu'on a créées ou prises en main. Rien ne leur arrive
##    sans le joueur : ni argent, ni déménagement. Elles se promènent quand même : on les croise en
##    visite et dans les lieux publics, et elles se font des amis (relations) ;
##  - les **habitants du quartier** (`quartier`) : ils vivent seuls. Ils touchent leur salaire, paient
##    leurs factures et leurs courses, ouvrent parfois une boutique, déménagent dans une plus grande
##    maison, ou quittent le quartier ; de nouvelles familles arrivent quand des maisons sont libres.
## `catch_up` rattrape les jours écoulés depuis `life_day` (appelé par le monde à chaque nouveau jour,
## et par l'écran du quartier). Ce qui se passe va dans le journal « Nouvelles du quartier ».
## Le réglage `life` (vrai par défaut) coupe tout cela : le quartier reste figé.

const PLAYED := "jouee"
const LOCALS := "quartier"
## Salaire d'un jour travaillé (lundi à vendredi), selon l'âge ; retraite des aînés.
const WAGES := {&"adulte": Vector2i(90, 260), &"aine": Vector2i(60, 90), &"ado": Vector2i(0, 25)}
const LIVING_COST := 15
const BILL_INTERVAL := 3
const BILL_BASE := 50
const BILL_RATE := 0.015
## Ouvrir une boutique : il faut cette somme, et c'est tenté avec cette chance par jour.
const SHOP_FUNDS := 6000
const SHOP_CHANCE := 0.04
const SHOP_KINDS := {"tableau": "une galerie de tableaux", "legumes": "un primeur", "gateau": "une pâtisserie"}
## Déménager dans une maison plus chère : il faut en garder MOVE_MARGIN après, chance par jour.
const MOVE_CHANCE := 0.03
const MOVE_MARGIN := 3000
## Quitter le quartier : quand l'argent manque, ou rarement sans raison.
const LEAVE_DEBT := -500
const LEAVE_CHANCE := 0.005
## Une nouvelle famille arrive quand une maison abordable est à vendre (chance par jour), tant qu'il
## y a moins de LOCALS_TARGET familles d'habitants.
const ARRIVAL_CHANCE := 0.25
const LOCALS_TARGET := 3
## Rencontres par jour entre Mouz de familles différentes (café, parc, rue), et ce que gagne leur relation.
const MEETINGS := 6
const MEETING_GAIN := Vector2(3.0, 8.0)
## Part des rencontres entre Mouz qui se connaissent déjà (on revoit ses amis).
const ACQUAINTANCE_SHARE := 0.6
const FRIEND_LEVEL := 50.0
const JOURNAL_SIZE := 40
## Au-delà, on ne rattrape pas jour par jour (partie restée longtemps fermée) : on ne simule que les derniers.
const MAX_DAYS := 14


## La sorte d'une famille (les anciennes parties : jouée si on l'a déjà jouée, sinon habitante).
static func mode_of(plot: Dictionary) -> String:
	var household: Dictionary = plot.get("household", {})
	if household.is_empty():
		return ""
	if not household.has("mode"):
		household["mode"] = PLAYED if household.has("characters") else LOCALS
	return household["mode"]


static func is_played(plot: Dictionary) -> bool:
	return mode_of(plot) == PLAYED


static func set_mode(plot: Dictionary, mode: String) -> void:
	if not plot.get("household", {}).is_empty():
		plot["household"]["mode"] = mode


static func enabled(data: Dictionary) -> bool:
	return bool(data.get("life", true))


static func set_enabled(data: Dictionary, value: bool) -> void:
	data["life"] = value
	# En la rallumant, on ne rattrape pas les jours où elle était coupée.
	data["life_day"] = GameClock.get_day()


## Les nouvelles, de la plus récente à la plus ancienne : [{ "day", "text" }].
static func journal(data: Dictionary) -> Array:
	var entries: Array = data.get("journal", []).duplicate()
	entries.reverse()
	return entries


## Rattrape les jours écoulés jusqu'à `today` (non compris) ; `active` : l'emplacement joué en ce moment
## (sa famille n'est pas touchée, même ses relations, qui vivent en direct). Renvoie les nouvelles.
static func catch_up(data: Dictionary, today: int, active := "") -> Array[String]:
	var news: Array[String] = []
	if data.is_empty():
		return news
	if not data.has("life_day"):
		data["life_day"] = today
		return news
	var day := maxi(int(data["life_day"]) + 1, today - MAX_DAYS)
	if not enabled(data):
		data["life_day"] = today
		return news
	while day <= today:
		news.append_array(_live_day(data, day, active))
		data["life_day"] = day
		day += 1
	return news


static func _live_day(data: Dictionary, day: int, active: String) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.get("name", ""), data.get("weather_seed", 0), "vie", day])
	var news: Array[String] = []
	var workday := posmod(day - 1, 7) < 5
	for plot in Neighborhood.homes(data):
		if plot["id"] == active or mode_of(plot) != LOCALS:
			continue
		var household: Dictionary = plot["household"]
		var family := Family.from_dict(household["family"])
		_economy(plot, household, family, day, workday, rng)
		var event := _decide(data, plot, family, day, rng)
		if event != "":
			news.append(event)
	news.append_array(_meetings(data, active, rng))
	news.append_array(_arrivals(data, day, active, rng))
	for text in news:
		_log(data, day, text)
	return news


## Salaires, courses, factures d'une famille d'habitants.
static func _economy(plot: Dictionary, household: Dictionary, family: Family, day: int, workday: bool,
		rng: RandomNumberGenerator) -> void:
	var funds := int(household.get("funds", 0))
	for member in family.members:
		var age: StringName = member["appearance"].age
		if WAGES.has(age) and (workday or age == &"aine"):
			var wage: Vector2i = WAGES[age]
			funds += rng.randi_range(wage.x, wage.y)
		funds -= LIVING_COST
	if day % BILL_INTERVAL == 0:
		if not household.has("value"):
			household["value"] = Neighborhood.lot_value(LotSerializer.from_data(plot["lot"]))
		funds -= BILL_BASE + int(round(int(household["value"]) * BILL_RATE))
	household["funds"] = funds


## Ce qu'une famille d'habitants décide aujourd'hui (au plus une chose) : partir, déménager, ouvrir
## une boutique. Renvoie la nouvelle ("" s'il ne se passe rien).
static func _decide(data: Dictionary, plot: Dictionary, family: Family, day: int, rng: RandomNumberGenerator) -> String:
	var household: Dictionary = plot["household"]
	var funds := int(household.get("funds", 0))
	var name := "famille " + family.family_name
	if funds < LEAVE_DEBT or rng.randf() < LEAVE_CHANCE:
		_leave(data, plot)
		return "La %s a quitté le quartier : %s est à vendre." % [name, plot["house_name"] if plot["house_name"] != "" else plot["address"]]
	if rng.randf() < MOVE_CHANCE:
		var best: Dictionary = {}
		for other in Neighborhood.homes(data):
			if Neighborhood.has_household(other) or int(other["price"]) <= int(plot["price"]):
				continue
			var quote := Neighborhood.move_quote(data, plot["id"], other["id"])
			if quote["problem"] == "" and int(quote["after"]) >= MOVE_MARGIN \
					and (best.is_empty() or int(other["price"]) > int(best["price"])):
				best = other
		if not best.is_empty() and Neighborhood.move(data, plot["id"], best["id"], day):
			best["household"].erase("value")
			return "La %s a déménagé au %s (%s)." % [name, best["address"], best["house_name"]]
	if not household.has("boutique") and funds >= SHOP_FUNDS and rng.randf() < SHOP_CHANCE:
		var kinds := SHOP_KINDS.keys()
		var kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
		household["boutique"] = kind
		household["funds"] = funds - 1500
		return "La %s a ouvert %s au %s." % [name, SHOP_KINDS[kind], plot["address"]]
	return ""


## La famille quitte le quartier : sa maison est remise en vente, ses relations sont oubliées.
static func _leave(data: Dictionary, plot: Dictionary) -> void:
	plot["household"] = {}
	plot["price"] = Neighborhood.price_of(LotSerializer.from_data(plot["lot"]))
	var relations: Dictionary = data.get("relationships", {})
	var prefix := String(plot["id"]) + "/"
	for key in relations.keys():
		if String(key).begins_with(prefix) or String(key).contains("|" + prefix):
			relations.erase(key)


## Des Mouz de familles différentes se croisent (café, parc, rue) : leur relation monte. Toutes les
## familles se promènent, jouées comprises ; seule la famille jouée en ce moment vit en direct.
static func _meetings(data: Dictionary, active: String, rng: RandomNumberGenerator) -> Array[String]:
	var news: Array[String] = []
	var people: Array[Dictionary] = []
	for plot in Neighborhood.homes(data):
		if plot["id"] == active or not Neighborhood.has_household(plot):
			continue
		var family := Family.from_dict(plot["household"]["family"])
		for member in family.members:
			people.append({"ref": "%s/%s" % [plot["id"], member["id"]], "plot": plot["id"],
					"name": member["first_name"], "family": family.family_name})
	if people.size() < 2:
		return news
	if not data.has("relationships"):
		data["relationships"] = {}
	var relations: Dictionary = data["relationships"]
	var by_ref := {}
	for person in people:
		by_ref[person["ref"]] = person
	for i in MEETINGS:
		var a: Dictionary = people[rng.randi_range(0, people.size() - 1)]
		var b: Dictionary = people[rng.randi_range(0, people.size() - 1)]
		# Souvent, on revoit quelqu'un qu'on connaît déjà.
		var known: Array = relations.keys().filter(func(k: String) -> bool:
			return float(relations[k]) > 0.0 and by_ref.has(k.get_slice("|", 0)) and by_ref.has(k.get_slice("|", 1)))
		if not known.is_empty() and rng.randf() < ACQUAINTANCE_SHARE:
			var pair: String = known[rng.randi_range(0, known.size() - 1)]
			a = by_ref[pair.get_slice("|", 0)]
			b = by_ref[pair.get_slice("|", 1)]
		if a["plot"] == b["plot"]:
			continue
		var key := "%s|%s" % [a["ref"], b["ref"]] if a["ref"] < b["ref"] else "%s|%s" % [b["ref"], a["ref"]]
		var before := float(relations.get(key, 0.0))
		var after := minf(before + rng.randf_range(MEETING_GAIN.x, MEETING_GAIN.y), 100.0)
		relations[key] = snappedf(after, 0.01)
		if before < FRIEND_LEVEL and after >= FRIEND_LEVEL:
			news.append("%s %s et %s %s sont devenus amis." % [a["name"], a["family"], b["name"], b["family"]])
	return news


## Une nouvelle famille d'habitants emménage dans une maison abordable, s'il en manque.
static func _arrivals(data: Dictionary, day: int, active: String, rng: RandomNumberGenerator) -> Array[String]:
	var news: Array[String] = []
	var locals := Neighborhood.homes(data).filter(func(p: Dictionary) -> bool: return mode_of(p) == LOCALS)
	if locals.size() >= LOCALS_TARGET or rng.randf() >= ARRIVAL_CHANCE:
		return news
	var budget := Neighborhood.start_funds()
	var free := Neighborhood.homes(data).filter(func(p: Dictionary) -> bool:
		return not Neighborhood.has_household(p) and p["house_name"] != "" and int(p["price"]) <= budget \
				and p["id"] != active)
	if free.is_empty():
		return news
	var plot: Dictionary = free[rng.randi_range(0, free.size() - 1)]
	var taken_names: Array = []
	var taken_families: Array = []
	for other in Neighborhood.homes(data):
		if Neighborhood.has_household(other):
			var other_family := Family.from_dict(other["household"]["family"])
			taken_families.append(other_family.family_name)
			for member in other_family.members:
				taken_names.append(member["first_name"])
	var family := Neighborhood.random_family(rng, taken_names, taken_families)
	plot["household"] = {"family": family.to_dict(), "funds": maxi(budget - int(plot["price"]), 2000),
			"moved_in_day": day, "mode": LOCALS}
	news.append("La famille %s a emménagé au %s (%s)." % [family.family_name, plot["address"], plot["house_name"]])
	return news


static func _log(data: Dictionary, day: int, text: String) -> void:
	if not data.has("journal"):
		data["journal"] = []
	var entries: Array = data["journal"]
	entries.append({"day": day, "text": text})
	while entries.size() > JOURNAL_SIZE:
		entries.pop_front()


## Les boutiques des habitants du quartier (concurrence pour celle de la famille jouée).
static func rival_shops(data: Dictionary, active := "") -> int:
	var count := 0
	for plot in Neighborhood.homes(data):
		if plot["id"] != active and plot.get("household", {}).has("boutique"):
			count += 1
	return count
