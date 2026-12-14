class_name Shop
extends Node
## La boutique de la maison (enfant du monde).
##  - On pose un comptoir et des présentoirs (catégorie « Boutique » du catalogue).
##  - La famille fabrique ce qu'elle vend : « Peindre pour la boutique » (chevalet), « Cueillir pour
##    la boutique » (potager mûr), « Faire des gâteaux à vendre » (cuisinière). Chaque produit entre
##    en stock avec une qualité : le niveau du Mouz dans la compétence de l'action. Il vaut
##    VALUES[produit] : une base, plus un montant par point de qualité.
##  - Le menu du comptoir ouvre ou ferme la boutique et fixe les prix (bas, normaux, élevés).
##  - Boutique ouverte, de OPEN_HOURS, des clients arrivent par la rue, d'autant plus qu'il y a de
##    présentoirs, que la réputation est bonne et que les prix sont bas (moins sous la pluie). Ils
##    regardent un présentoir, puis vont au comptoir : il faut qu'un Mouz y « Tienne la boutique »
##    pour encaisser. Plus il a de Charisme, plus les clients se laissent convaincre.
##  - Sans personne au comptoir pendant WAIT_MINUTES, le client repart déçu.
##  - La réputation (0 à 100) monte avec les ventes et baisse avec les clients déçus.
## Le stock, les prix, l'ouverture et la réputation sont sauvegardés ; les clients ne le sont pas.

## Le stock ou l'état de la boutique a changé.
signal changed

const COUNTER := &"comptoir"
const DISPLAY := &"presentoir"
const SELL_ACTION := preload("res://data/actions/tenir_boutique.tres")
## Produits : [nom au singulier, au pluriel, base, par point de qualité].
const PRODUCTS := {
	&"tableau": ["tableau", "tableaux", 40, 30],
	&"legumes": ["panier de légumes", "paniers de légumes", 12, 6],
	&"gateau": ["gâteau", "gâteaux", 9, 5],
}
const MAX_STOCK := 20
## Prix : multiplicateur du prix, de l'affluence et de la chance d'achat.
enum Prices { LOW, NORMAL, HIGH }
const PRICE_NAMES := ["bas", "normaux", "élevés"]
const PRICE_FACTOR := [0.8, 1.0, 1.3]
const PRICE_CROWD := [1.4, 1.0, 0.6]
const PRICE_BUY := [0.95, 0.85, 0.6]
const PRICE_REPUTATION := [3.0, 2.0, 1.0]
## Clients par heure (boutique bien tenue, réputation moyenne), au plus MAX_CUSTOMERS à la fois.
const CUSTOMERS_PER_HOUR := 2.0
const MAX_CUSTOMERS := 3
const OPEN_HOURS := Vector2i(9, 19)
const BROWSE_MINUTES := 10.0
const WAIT_MINUTES := 30.0
const PAY_MINUTES := 3.0
## Chaque niveau de Charisme du vendeur ajoute ça à la chance d'achat.
const CHARISMA_BUY := 0.03
const DISAPPOINTED := -3.0
const START_REPUTATION := 30.0
## Chaque boutique d'habitants du quartier retire cette part des clients (au plus RIVAL_MAX).
const RIVAL_SHARE := 0.15
const RIVAL_MAX := 0.45
## Au-delà, un client est reparti quoi qu'il arrive (minutes de jeu).
const CUSTOMER_MAX_MINUTES := 120.0

enum Step { COMING, BROWSING, TO_COUNTER, WAITING, PAYING, LEAVING }

var world: World
## Stock : un tableau de { "kind", "quality" }.
var stock: Array[Dictionary] = []
var open := false
var prices: Prices = Prices.NORMAL
var reputation := START_REPUTATION
## Ventes du jour : [jour, montant].
var sales_day := 0
var sales_today := 0
## Clients présents : client → { "step", "since", "move" (QueuedAction), "display" (SmartObject) }.
var _customers: Dictionary[Character, Dictionary] = {}
var _rng := RandomNumberGenerator.new()


func setup(p_world: World) -> void:
	world = p_world
	_rng.randomize()
	GameClock.minute_changed.connect(_on_minute_changed)
	EventBus.action_finished.connect(_on_action_finished)
	EventBus.action_cancelled.connect(_on_action_cancelled)
	EventBus.object_displaced.connect(_on_object_displaced)


# --- Stock et prix -------------------------------------------------------------------------

func counter() -> SmartObject:
	for smart_object in world.smart_objects:
		if smart_object.definition.id == COUNTER:
			return smart_object
	return null


func displays() -> Array[SmartObject]:
	var result: Array[SmartObject] = []
	for smart_object in world.smart_objects:
		if smart_object.definition.id == DISPLAY:
			result.append(smart_object)
	return result


## Valeur d'un produit de cette qualité, au prix normal.
static func value_of(kind: StringName, quality: int) -> int:
	var spec: Array = PRODUCTS[kind]
	return int(spec[2]) + int(spec[3]) * quality


## Prix de vente avec le réglage courant.
func price_of(item: Dictionary) -> int:
	return int(round(value_of(item["kind"], int(item["quality"])) * PRICE_FACTOR[prices] / 5.0)) * 5


func count(kind: StringName) -> int:
	return stock.filter(func(item: Dictionary) -> bool: return item["kind"] == kind).size()


## « 2 tableaux », « 1 gâteau ».
static func amount_text(kind: StringName, amount: int) -> String:
	var spec: Array = PRODUCTS[kind]
	return "%d %s" % [amount, spec[1] if amount > 1 else spec[0]]


## Pourquoi on ne peut pas fabriquer ce produit ("" si on peut).
func produce_problem(kind: StringName) -> String:
	if counter() == null:
		return "pas de comptoir"
	if count(kind) >= MAX_STOCK:
		return "stock plein"
	return ""


func set_open(value: bool) -> void:
	if value == open:
		return
	open = value
	EventBus.notice.emit("La boutique est ouverte : des clients vont passer entre %d h et %d h." % [OPEN_HOURS.x, OPEN_HOURS.y] \
			if open else "La boutique est fermée.")
	if not open:
		for customer in _customers.keys():
			_leave(customer)
	changed.emit()


func set_prices(value: Prices) -> void:
	prices = value
	EventBus.notice.emit("Prix %s à la boutique." % PRICE_NAMES[prices])
	changed.emit()


## Boutiques concurrentes : celles des habitants du quartier (voir NeighborhoodLife).
func rivals() -> int:
	return NeighborhoodLife.rival_shops(SaveManager.neighborhood, SaveManager.active_plot) if world.use_save else 0


## Le Mouz qui tient la caisse en ce moment, ou null.
func cashier() -> Character:
	var desk := counter()
	if desk == null:
		return null
	for character in world.characters:
		var action := character.queue.current()
		if action != null and action.definition == SELL_ACTION and action.target_object == desk \
				and action.state == QueuedAction.State.RUNNING:
			return character
	return null


## Lignes du menu du comptoir : état, stock, ouvrir ou fermer, prix.
func counter_options() -> Array:
	var options: Array = []
	options.append({"label": "Réputation %d / 100 · ventes du jour %s" % [int(reputation),
			Palette.format_mz(sales_today if sales_day == GameClock.get_day() else 0)], "disabled": true})
	var lines: Array[String] = []
	for kind in PRODUCTS:
		if count(kind) > 0:
			lines.append(amount_text(kind, count(kind)))
	options.append({"label": "Stock : " + (", ".join(lines) if not lines.is_empty() else "vide"), "disabled": true})
	if displays().is_empty():
		options.append({"label": "Posez un présentoir pour montrer les produits", "disabled": true})
	if rivals() > 0:
		options.append({"label": "Concurrence : %d boutique%s dans le quartier (−%d %% de clients)" % [rivals(),
				"s" if rivals() > 1 else "", int(minf(RIVAL_SHARE * rivals(), RIVAL_MAX) * 100)], "disabled": true})
	options.append({
		"label": "Fermer la boutique" if open else "Ouvrir la boutique",
		"icon": load("res://assets/icons/ink/boutique.svg"),
		"callback": set_open.bind(not open),
	})
	for level in Prices.values():
		if level != prices:
			options.append({
				"label": "Prix %s (×%s)" % [PRICE_NAMES[level], str(PRICE_FACTOR[level]).replace(".", ",")],
				"icon": load("res://assets/icons/ink/prix.svg"),
				"callback": set_prices.bind(level),
			})
	return options


# --- Clients -------------------------------------------------------------------------------

## Clients attendus par heure, en ce moment (0 si la boutique ne peut pas en recevoir).
func crowd() -> float:
	var desk := counter()
	var shelves := displays()
	if not open or desk == null or shelves.is_empty() or stock.is_empty() or world.outings.is_out():
		return 0.0
	var hour := GameClock.get_hour()
	if hour < OPEN_HOURS.x or hour >= OPEN_HOURS.y:
		return 0.0
	var rate: float = CUSTOMERS_PER_HOUR * (0.5 + 0.5 * minf(shelves.size(), 4) / 4.0) * (0.5 + reputation / 100.0) \
			* PRICE_CROWD[prices]
	if Weather.is_wet(world.weather.current()):
		rate *= 0.6
	# Les boutiques des habitants du quartier prennent une part des clients.
	rate *= 1.0 - minf(RIVAL_SHARE * rivals(), RIVAL_MAX)
	return rate


## Un client arrive par la rue (aussi appelé par les tests). Renvoie le client, ou null.
func spawn_customer() -> Character:
	var shelves := displays()
	if shelves.is_empty() or _customers.size() >= MAX_CUSTOMERS:
		return null
	var profile := CharacterProfile.new()
	profile.id = &"client"
	profile.display_name = "Client"
	profile.autonomy_enabled = false
	if not world.characters.is_empty():
		profile.needs = world.characters[0].profile.needs
	var look := MouzAppearance.new()
	look.randomize_look(_rng)
	if look.age == &"enfant":
		look.age = &"adulte"
	# Le cabas du client, s'il est dessiné pour son âge (brief n° 10).
	look.accessory = &"client"
	profile.appearance = look
	var customer: Character = world.character_scene.instantiate()
	world.characters_root.add_child(customer)
	customer.setup(world, profile, world.street_cell())
	var shelf := shelves[_rng.randi_range(0, shelves.size() - 1)]
	_customers[customer] = {"step": Step.COMING, "since": GameClock.total_minutes, "move": null, "display": shelf,
			"start": GameClock.total_minutes}
	if not _walk(customer, shelf):
		_remove(customer)
		return null
	return customer


func customers() -> Array[Character]:
	var result: Array[Character] = []
	result.assign(_customers.keys())
	return result


## Envoie le client à côté d'un objet. Faux si c'est impossible.
func _walk(customer: Character, target: SmartObject) -> bool:
	var navigation := world.navigation
	# Au comptoir, le client se présente devant (côté face avant), le vendeur étant derrière.
	var spots: Array[Vector2i] = []
	if target.definition.id == COUNTER:
		spots = target.side_spots(navigation, true)
	if spots.is_empty():
		spots = target.get_spots(navigation)
	var taken := cashier()
	if taken != null:
		spots.erase(taken.get_cell())
	var destination := navigation.closest_reachable(spots, customer.get_cell())
	if destination == GridNavigation.NO_CELL:
		return false
	var move := QueuedAction.move_to(destination)
	_customers[customer]["move"] = move
	customer.queue.enqueue(move)
	return true


func _set_step(customer: Character, step: Step) -> void:
	_customers[customer]["step"] = step
	_customers[customer]["since"] = GameClock.total_minutes


func _on_action_finished(character: Node, action: RefCounted) -> void:
	var customer := character as Character
	if customer != null and _customers.has(customer) and _customers[customer]["move"] == action:
		match _customers[customer]["step"]:
			Step.COMING:
				_set_step(customer, Step.BROWSING)
			Step.TO_COUNTER:
				_set_step(customer, Step.WAITING)
				if cashier() == null:
					EventBus.notice.emit("Un client attend au comptoir : envoyez un Mouz « Tenir la boutique ».")
			Step.LEAVING:
				_remove(customer)
		return
	var queued := action as QueuedAction
	if queued.definition != null and queued.definition.produces != &"" and character in world.characters:
		_produce(character, queued.definition)


func _on_action_cancelled(character: Node, action: RefCounted) -> void:
	var customer := character as Character
	if customer != null and _customers.has(customer) and _customers[customer]["move"] == action:
		if _customers[customer]["step"] == Step.LEAVING:
			_remove(customer)
		else:
			_leave(customer)


## Un produit fini entre en stock, avec la qualité du Mouz qui l'a fait.
func _produce(character: Character, definition: ActionDefinition) -> void:
	var quality := character.skills.level(definition.skill)
	var made := mini(definition.produces_count, MAX_STOCK - count(definition.produces))
	for i in made:
		stock.append({"kind": definition.produces, "quality": quality})
	if made > 0:
		EventBus.notice.emit("%s : +%s en stock (qualité %d, %s pièce)." % [character.get_display_name(),
				amount_text(definition.produces, made), quality,
				Palette.format_mz(price_of({"kind": definition.produces, "quality": quality}))])
		changed.emit()


func _on_minute_changed(day: int, _hour: int, _minute: int) -> void:
	# Monde en train d'être quitté (changement de scène) : l'horloge tourne encore une image.
	if not is_inside_tree():
		return
	if sales_day != day:
		sales_day = day
		sales_today = 0
	if _rng.randf() < crowd() / 60.0:
		spawn_customer()
	var now := GameClock.total_minutes
	for customer in _customers.keys():
		var visit: Dictionary = _customers[customer]
		var waited: float = now - visit["since"]
		if now - visit["start"] > CUSTOMER_MAX_MINUTES:
			_remove(customer)
			continue
		match visit["step"]:
			Step.BROWSING:
				if waited >= BROWSE_MINUTES:
					var desk := counter()
					if desk == null or stock.is_empty():
						_leave(customer)
					else:
						_set_step(customer, Step.TO_COUNTER)
						if not _walk(customer, desk):
							_leave(customer)
			Step.WAITING:
				if cashier() != null:
					_set_step(customer, Step.PAYING)
				elif waited >= WAIT_MINUTES:
					_change_reputation(DISAPPOINTED)
					EventBus.notice.emit("Un client est reparti sans rien : personne ne tenait la caisse.")
					_leave(customer)
			Step.PAYING:
				if waited >= PAY_MINUTES:
					_sell(customer)


## Le client choisit un produit en stock et l'achète (ou pas, selon le prix et le vendeur).
func _sell(customer: Character) -> void:
	var seller := cashier()
	if stock.is_empty() or seller == null:
		_leave(customer)
		return
	var item: Dictionary = stock[_rng.randi_range(0, stock.size() - 1)]
	var chance: float = PRICE_BUY[prices] + CHARISMA_BUY * seller.skills.level(&"charisme")
	if _rng.randf() >= chance:
		_change_reputation(-1.0)
		EventBus.notice.emit("Un client a hésité devant le prix d'un %s, puis est reparti." % PRODUCTS[item["kind"]][0])
		_leave(customer)
		return
	stock.erase(item)
	var amount := price_of(item)
	Wallet.receive(amount, &"boutique")
	sales_today += amount
	_change_reputation(PRICE_REPUTATION[prices])
	EventBus.home_income.emit(seller, amount)
	EventBus.notice.emit("%s vend un %s : +%s" % [seller.get_display_name(), PRODUCTS[item["kind"]][0], Palette.format_mz(amount)])
	changed.emit()
	_leave(customer)


func _change_reputation(delta: float) -> void:
	reputation = clampf(reputation + delta, 0.0, 100.0)
	changed.emit()


func _leave(customer: Character) -> void:
	if not _customers.has(customer) or _customers[customer]["step"] == Step.LEAVING:
		return
	_set_step(customer, Step.LEAVING)
	for action in customer.queue.items.duplicate():
		customer.queue.cancel(action)
	var move := QueuedAction.move_to(world.street_cell())
	_customers[customer]["move"] = move
	customer.queue.enqueue(move)


func _remove(customer: Character) -> void:
	_customers.erase(customer)
	if is_instance_valid(customer):
		for action in customer.queue.items.duplicate():
			customer.queue.cancel(action)
		customer.queue_free()


## Un présentoir ou le comptoir revendu : les clients qui comptaient dessus repartent.
func _on_object_displaced(placed: Resource) -> void:
	for customer in _customers.keys():
		var shelf: SmartObject = _customers[customer]["display"]
		if (is_instance_valid(shelf) and shelf.placed == placed) or (placed is PlacedObject and placed.definition.id == COUNTER):
			_leave(customer)


# --- Dessin des produits sur les présentoirs ------------------------------------------------

## Les produits montrés sur un présentoir, au plus `slots` (un par étagère ; le dessin est dans
## SmartObject._draw_products).
func shown_on(shelf: SmartObject, slots := 3) -> Array[StringName]:
	var kinds: Array[StringName] = []
	if stock.is_empty():
		return kinds
	var index := displays().find(shelf)
	var available: Array[StringName] = []
	for kind in PRODUCTS:
		if count(kind) > 0:
			available.append(kind)
	for i in slots:
		kinds.append(available[(index + i) % available.size()])
	return kinds


# --- Sauvegarde ----------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"stock": stock.duplicate(true), "open": open, "prices": prices, "reputation": snappedf(reputation, 0.1),
			"sales_day": sales_day, "sales_today": sales_today}


func restore(data: Dictionary) -> void:
	stock.clear()
	for item in data.get("stock", []):
		if PRODUCTS.has(StringName(item.get("kind", ""))):
			stock.append({"kind": StringName(item["kind"]), "quality": int(item.get("quality", 0))})
	open = bool(data.get("open", false))
	prices = clampi(int(data.get("prices", Prices.NORMAL)), 0, 2) as Prices
	reputation = float(data.get("reputation", START_REPUTATION))
	sales_day = int(data.get("sales_day", 0))
	sales_today = int(data.get("sales_today", 0))
	changed.emit()
