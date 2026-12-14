extends Node
## Autoload « Wallet » : l'argent du foyer (en Mz).
## Toute dépense ou recette passe par ici et émet EventBus.money_changed, puis EventBus.money_moved
## avec son poste (salaires, factures, maison…) pour les comptes de la famille (voir Accounts).

const SETTINGS_PATH := "res://data/settings/economy_settings.tres"

var settings: EconomySettings
var funds: int = 0


# Chargé dès la création pour être disponible avant tout autre _ready().
func _init() -> void:
	settings = load(SETTINGS_PATH)
	funds = settings.start_funds


func can_afford(amount: int) -> bool:
	return amount <= funds


## Paie `amount`. Renvoie false (sans rien payer) si l'argent manque.
func pay(amount: int, category: StringName = &"divers") -> bool:
	if amount > funds:
		return false
	_change(-amount, category)
	return true


func receive(amount: int, category: StringName = &"divers") -> void:
	_change(amount, category)


## Ajoute ou retire un montant sans condition (annulation d'une action de l'éditeur).
func adjust(delta: int, category: StringName = &"maison") -> void:
	_change(delta, category)


## Remplace le solde (chargement d'une sauvegarde) : n'apparaît pas dans les comptes.
func set_funds(value: int) -> void:
	_change(value - funds, &"")


## Note le prix payé et le jour d'achat d'un élément posé.
func stamp(item: Purchase, price: int) -> void:
	item.price = price
	item.bought_day = GameClock.get_day()


## Ce que rapporte la revente d'un élément : prix plein le jour même, une part ensuite.
func resale_value(item: Purchase) -> int:
	var ratio := settings.refund_same_day if item.bought_day == GameClock.get_day() else settings.refund_later
	# Un objet en panne se revend moitié moins cher.
	if item is PlacedObject and item.is_broken():
		ratio /= 2.0
	return roundi(item.price * ratio)


func _change(delta: int, category: StringName) -> void:
	if delta == 0:
		return
	funds += delta
	EventBus.money_changed.emit(funds, delta)
	if category != &"":
		EventBus.money_moved.emit(delta, category)
