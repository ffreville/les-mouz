class_name Goals
extends Node
## Les objectifs et succès de la famille jouée (enfant du monde).
## Chaque objectif atteint rapporte une prime (ajoutée à l'argent de la famille), s'annonce par un
## message et reste acquis (sauvegardé avec la famille). La liste est dans le menu du jeu.
##  - Les objectifs d'état (argent, maison, compétences, amis…) sont vérifiés toutes les CHECK_MINUTES.
##  - Les objectifs d'action (récolter, éteindre un feu, faire un bonhomme de neige…) le sont à la fin
##    de l'action, et la promotion à l'annonce du nouveau grade.
## Au premier passage d'une famille (nouvelle, ou d'une partie d'avant les objectifs), ce qui est déjà
## vrai (une maison achetée avec un étage, l'argent de départ…) est coché sans prime.

## Un objectif vient d'être atteint.
signal achieved(id: StringName)

const CHECK_MINUTES := 10
## [id, titre, description, prime en Mz, icône (assets/icons/ink/), thème].
const LIST := [
	[&"fortune_30k", "Bas de laine", "Avoir 30 000 Mz.", 300, "mz", "Argent"],
	[&"fortune_60k", "Belle fortune", "Avoir 60 000 Mz.", 800, "mz", "Argent"],
	[&"fortune_100k", "Riche à millions", "Avoir 100 000 Mz.", 2000, "mz", "Argent"],
	[&"boutique_ouverte", "C'est ouvert !", "Ouvrir sa boutique (menu du comptoir).", 200, "boutique", "Boutique"],
	[&"premiere_vente", "Premier client", "Vendre un produit dans sa boutique.", 150, "boutique", "Boutique"],
	[&"reputation_60", "Commerce réputé", "Porter la réputation de la boutique à 60.", 600, "boutique", "Boutique"],
	[&"marche", "Jour de marché", "Vendre ses produits au marché du parc.", 200, "boutique", "Boutique"],
	[&"etage", "Prendre de la hauteur", "Construire un étage.", 500, "etage_monter", "Maison"],
	[&"piscine", "Le grand bain", "Creuser une piscine.", 400, "piscine", "Maison"],
	[&"maison_40k", "Belle demeure", "Avoir une maison qui vaut 40 000 Mz.", 1000, "construire", "Maison"],
	[&"talent", "Un vrai talent", "Monter une compétence au niveau 5.", 300, "lire", "Talents"],
	[&"maitre", "Maître", "Monter une compétence au niveau 10.", 1500, "lire", "Talents"],
	[&"promotion", "Promu !", "Obtenir une promotion au travail.", 300, "valider", "Talents"],
	[&"bon_eleve", "Bon élève", "Rapporter un bulletin avec félicitations (16 / 20).", 400, "bon_eleve", "Talents"],
	[&"ami", "Un ami dans le quartier", "Devenir ami (relation de 50) avec un voisin.", 200, "relation", "Amis"],
	[&"cinq_amis", "Populaire", "Avoir 5 amis dans le quartier.", 800, "social", "Amis"],
	[&"recolte", "Premières récoltes", "Récolter le potager.", 150, "recolter", "Vie"],
	[&"courses", "Les bons comptes", "Faire les courses à l'épicerie.", 100, "acheter", "Vie"],
	[&"placards_pleins", "Placards pleins", "Remplir le garde-manger (30 portions).", 200, "acheter", "Vie"],
	[&"pompier", "Pompier du dimanche", "Éteindre un feu soi-même.", 300, "eteindre_feu", "Vie"],
	[&"alarme", "Bien protégé", "Faire fuir un cambrioleur grâce à l'alarme.", 300, "securite", "Vie"],
	[&"bonhomme", "Bonhomme de neige", "Faire un bonhomme de neige.", 150, "bonhomme_neige", "Vie"],
]
const FRIEND_LEVEL := 50.0

var world: World
## Objectifs atteints : id → jour.
var done: Dictionary = {}
## Vrai au premier passage d'une famille : ce qui est déjà atteint est coché sans prime.
var _silent_first_check := false


func setup(p_world: World, first_check_silent: bool) -> void:
	world = p_world
	_silent_first_check = first_check_silent
	GameClock.minute_changed.connect(_on_minute_changed)
	EventBus.action_finished.connect(_on_action_finished)
	EventBus.grade_changed.connect(_on_grade_changed)
	EventBus.report_card.connect(_on_report_card)
	_check_states.call_deferred()


func is_done(id: StringName) -> bool:
	return done.has(String(id))


func count_done() -> int:
	return done.size()


## Les objectifs, pour l'écran : [{ "id", "title", "description", "reward", "icon", "theme", "day" (-1 : à faire) }].
func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for spec in LIST:
		result.append({"id": spec[0], "title": spec[1], "description": spec[2], "reward": spec[3],
				"icon": spec[4], "theme": spec[5], "day": int(done.get(String(spec[0]), -1))})
	return result


## Marque un objectif atteint : prime, message, son (ou rien de tout ça avec `silent`).
func achieve(id: StringName, silent := false) -> void:
	if is_done(id):
		return
	var spec: Array = []
	for entry in LIST:
		if entry[0] == id:
			spec = entry
	if spec.is_empty():
		return
	done[String(id)] = GameClock.get_day()
	if not silent:
		Wallet.receive(int(spec[3]), &"primes")
		Sfx.play(&"promotion")
		EventBus.notice.emit("Objectif atteint : %s (+%s)" % [spec[1], Palette.format_mz(int(spec[3]))])
	achieved.emit(id)


# --- Vérifications ------------------------------------------------------------------------

func _on_minute_changed(_day: int, _hour: int, minute: int) -> void:
	if not is_inside_tree() or minute % CHECK_MINUTES != 0:
		return
	_check_states()


## Les objectifs d'état : argent, boutique, maison, compétences, amis, garde-manger, alarme.
func _check_states() -> void:
	if world == null or not is_inside_tree():
		return
	var silent := _silent_first_check
	_silent_first_check = false
	var funds := Wallet.funds
	for entry in [[&"fortune_30k", 30000], [&"fortune_60k", 60000], [&"fortune_100k", 100000]]:
		if funds >= entry[1]:
			achieve(entry[0], silent)
	var shop := world.shop
	if shop.open:
		achieve(&"boutique_ouverte", silent)
	if shop.sales_today > 0:
		achieve(&"premiere_vente", silent)
	if shop.reputation >= 60.0:
		achieve(&"reputation_60", silent)
	# La maison ne se voit pas d'un lieu public : on la vérifiera au retour.
	if not world.outings.is_out():
		if world.lot.used_levels() >= 2:
			achieve(&"etage", silent)
		if not world.lot.pool.is_empty():
			achieve(&"piscine", silent)
	if world.bills.house_value() >= 40000:
		achieve(&"maison_40k", silent)
	var best := 0
	for character in world.characters:
		for spec in Skills.LIST:
			best = maxi(best, character.skills.level(spec[0]))
	if best >= 5:
		achieve(&"talent", silent)
	if best >= Skills.MAX_LEVEL:
		achieve(&"maitre", silent)
	var friends := friend_count()
	if friends >= 1:
		achieve(&"ami", silent)
	if friends >= 5:
		achieve(&"cinq_amis", silent)
	if world.outings.pantry >= Outings.PANTRY_MAX:
		achieve(&"placards_pleins", silent)
	if world.mishaps.alarm_until > 0.0:
		achieve(&"alarme", silent)


## Nombre de voisins (d'autres familles) avec qui un Mouz de la famille est ami : relations gardées
## dans le quartier, et celles des voisins présents en ce moment.
func friend_count() -> int:
	var friends := {}
	var prefix := String(SaveManager.active_plot) + "/"
	for key in world.visits._relations():
		var pair := String(key).split("|")
		if pair.size() != 2 or float(world.visits._relations()[key]) < FRIEND_LEVEL:
			continue
		var ours := pair[0].begins_with(prefix)
		if ours != pair[1].begins_with(prefix):
			friends[pair[1] if ours else pair[0]] = true
	for visitor in world.visitors:
		for character in world.characters:
			if character.relationships.get_value(visitor) >= FRIEND_LEVEL:
				friends[world.visits.ref_of(visitor)] = true
	return friends.size()


func _on_action_finished(character: Node, action: RefCounted) -> void:
	var queued := action as QueuedAction
	if queued.definition == null or not character in world.characters:
		return
	var definition := queued.definition
	if definition.harvests:
		achieve(&"recolte")
	match definition.id:
		&"faire_courses":
			achieve(&"courses")
		&"vendre_marche":
			achieve(&"marche")
		&"eteindre_feu":
			if queued.target_object != null and is_instance_valid(queued.target_object) \
					and not queued.target_object.placed.is_burning():
				achieve(&"pompier")
		&"faire_bonhomme_neige":
			if queued.target_object != null and is_instance_valid(queued.target_object) \
					and queued.target_object.placed.growth >= 100.0:
				achieve(&"bonhomme")


func _on_report_card(_character: Node, _average: float, mention: String) -> void:
	if mention == MouzSchool.REWARDS[0][1]:
		achieve(&"bon_eleve")


func _on_grade_changed(character: Node, _grade: int, up: bool) -> void:
	if up and character in world.characters:
		achieve(&"promotion")


func to_dict() -> Dictionary:
	return done.duplicate()


func restore(data: Dictionary) -> void:
	done = data.duplicate()
