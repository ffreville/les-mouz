class_name SmartObjectDefinition
extends Resource
## Un type d'objet « intelligent » : son apparence (par collection) et les actions qu'il propose.

## Identifiant unique (sert à la sauvegarde et au catalogue). Ne pas le changer une fois publié.
@export var id: StringName = &"objet"
@export var display_name: String = "Objet"
## Image vue de dessus par collection (&"nature", &"retro", &"moderne"), face avant en haut,
## à la taille de l'objet (32 px par case).
@export var sprites: Dictionary[StringName, Texture2D] = {}
## Image « en marche » par collection (télé allumée, feu dans la cheminée…), facultative.
@export var active_sprites: Dictionary[StringName, Texture2D] = {}
## Couleur du rectangle dessiné si aucune image n'est fournie.
@export var color: Color = Color(0.6, 0.5, 0.4)
## Taille en cases.
@export var size: Vector2i = Vector2i.ONE
## Faux pour un objet au sol qu'on peut traverser (tapis…). On l'utilise en se tenant dessus.
@export var blocks_movement: bool = true
## Actions proposées. Un objet sans action est purement décoratif.
@export var actions: Array[ActionDefinition] = []
## Nombre de personnages pouvant l'utiliser en même temps.
@export var capacity: int = 1
## Prix d'achat en Mz.
@export var price: int = 100
## Catégorie du catalogue : cuisine, chambre, salon, salle_de_bain, loisirs, jardin ou deco.
@export var category: StringName = &"deco"
## Usure par heure d'utilisation (0 : ne s'use pas). À 100, l'objet tombe en panne (voir Upkeep).
@export var wear_per_hour: float = 0.0
## Plantation : pousse toute seule si on l'arrose (graines → pousses → mûr), fane sans eau. Voir Garden.
@export var grows: bool = false
## Escalier : relie son niveau au suivant (voir Levels et GridNavigation).
@export var is_stairs: bool = false
## Se construit (bonhomme de neige) : se dessine de bas en haut selon `growth` (0 à 100) de l'objet
## posé, pendant l'action `builds` qui le monte.
@export var built: bool = false
## Plongeoir : la rangée de devant (côté face avant) avance au-dessus de l'eau de la piscine.
@export var over_water: bool = false
## Objet dont on emprunte les vues et la vignette tant que les siennes ne sont pas dessinées
## (le bureau d'écolier prend celles du bureau en attendant Claude Design).
@export var stand_in: StringName = &""


## Les cases de l'emprise qui avancent au-dessus de l'eau (rangée de devant), pour un objet `over_water`.
## Rotation 0 : face avant vers le haut, puis sens horaire.
func water_cells(rect: Rect2i, rotation: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not over_water:
		return cells
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var front := false
			match posmod(rotation, 4):
				0: front = y == rect.position.y
				1: front = x == rect.end.x - 1
				2: front = y == rect.end.y - 1
				3: front = x == rect.position.x
			if front:
				cells.append(Vector2i(x, y))
	return cells


## Collections disponibles, dans l'ordre des sprites.
func collections() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(sprites.keys())
	return result


## Collection utilisée par défaut (la première disponible).
func default_collection() -> StringName:
	return sprites.keys()[0] if not sprites.is_empty() else &""


## Image à afficher pour une collection, en marche ou non (repli sur la collection par défaut).
func get_sprite(collection: StringName, active := false) -> Texture2D:
	if active and active_sprites.has(collection):
		return active_sprites[collection]
	if sprites.has(collection):
		return sprites[collection]
	return sprites.get(default_collection())


func has_active_sprite() -> bool:
	return not active_sprites.is_empty()


# --- Vue trois quarts ------------------------------------------------------------------

## Vue dessinée pour chaque rotation : 0 = face avant vers le haut, puis sens horaire.
const VIEWS: Array[StringName] = [&"haut", &"droite", &"bas", &"gauche"]
const VIEW_PATH := "res://assets/sprites/%s_%s_%s%s.svg"
const THUMBNAIL_PATH := "res://assets/vignettes/%s_%s.svg"

## Images en vue trois quarts déjà cherchées (chemin → texture ou null).
static var _view_cache: Dictionary = {}


## Image en vue trois quarts pour une rotation : [texture, retournée], ou [] si l'objet
## n'a pas encore ses vues (on garde alors l'image vue de dessus).
## La vue `droite` absente est la vue `gauche` retournée (objets symétriques).
func get_view(collection: StringName, rotation: int, active := false) -> Array:
	if collection == &"" or not sprites.has(collection):
		collection = default_collection()
	var view := VIEWS[posmod(rotation, 4)]
	for want_active in ([true, false] if active else [false]):
		var texture := _find_view(collection, view, want_active)
		if texture != null:
			return [texture, false]
		if view == &"droite":
			texture = _find_view(collection, &"gauche", want_active)
			if texture != null:
				return [texture, true]
		# Objet symétrique livré en deux vues (tapis) : de dos, il est comme de face.
		if view == &"haut":
			texture = _find_view(collection, &"bas", want_active)
			if texture != null:
				return [texture, false]
	return []


## Image du catalogue : la vignette dessinée pour lui (vue `bas` mise à l'échelle 104 × 72),
## sinon la face avant, sinon l'image vue de dessus.
func get_catalog_sprite(collection: StringName) -> Texture2D:
	if collection == &"" or not sprites.has(collection):
		collection = default_collection()
	var thumbnail := THUMBNAIL_PATH % [id, collection]
	if ResourceLoader.exists(thumbnail):
		return load(thumbnail)
	var borrowed := THUMBNAIL_PATH % [stand_in, collection]
	if stand_in != &"" and not _find_view(collection, &"bas", false, true) and ResourceLoader.exists(borrowed):
		return load(borrowed)
	var view := get_view(collection, 2)
	return view[0] if not view.is_empty() else get_sprite(collection)


func _find_view(collection: StringName, view: StringName, active: bool, own_only := false) -> Texture2D:
	var texture := _load_view(id, collection, view, active)
	if texture == null and stand_in != &"" and not own_only and _load_view(id, collection, &"bas", false) == null:
		texture = _load_view(stand_in, collection, view, active)
	return texture


func _load_view(object_id: StringName, collection: StringName, view: StringName, active: bool) -> Texture2D:
	var path := VIEW_PATH % [object_id, collection, view, "_actif" if active else ""]
	if not _view_cache.has(path):
		_view_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _view_cache[path]
