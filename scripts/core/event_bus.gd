extends Node
## Autoload « EventBus » : signaux globaux du jeu.
##
## Le cœur du jeu émet ces signaux sans savoir qui les écoute. Pour brancher
## une nouvelle mécanique (souvenirs, rumeurs…), il suffit de s'y connecter,
## par exemple : `EventBus.action_finished.connect(_on_action_finished)`.
##
## Les paramètres `character` sont des `Character`, `action` des `QueuedAction`.

# --- Actions -----------------------------------------------------------------

## Une action vient d'être ajoutée à la file d'un personnage.
@warning_ignore("unused_signal")
signal action_queued(character: Node, action: RefCounted)
## Le personnage commence réellement l'action (il est arrivé sur place).
@warning_ignore("unused_signal")
signal action_started(character: Node, action: RefCounted)
## L'action est allée jusqu'au bout.
@warning_ignore("unused_signal")
signal action_finished(character: Node, action: RefCounted)
## L'action a été annulée (par le joueur, ou parce qu'elle était impossible).
@warning_ignore("unused_signal")
signal action_cancelled(character: Node, action: RefCounted)

# --- Besoins -----------------------------------------------------------------

## La valeur d'un besoin a changé.
@warning_ignore("unused_signal")
signal need_changed(character: Node, need_id: StringName, value: float)
## Un besoin vient de passer sous son seuil critique.
@warning_ignore("unused_signal")
signal need_critical(character: Node, need_id: StringName, value: float)
## L'humeur générale d'un personnage a changé.
@warning_ignore("unused_signal")
signal mood_changed(character: Node, mood: float)

# --- Relations ---------------------------------------------------------------

## La relation entre deux personnages a changé (valeur entre -100 et 100).
@warning_ignore("unused_signal")
signal relationship_changed(a: Node, b: Node, value: float, delta: float)

# --- Terrain et argent -------------------------------------------------------

## Le terrain a été modifié (murs, sols, ouvertures ou objets).
@warning_ignore("unused_signal")
signal lot_changed
## Le solde a changé de `delta` (négatif pour une dépense).
@warning_ignore("unused_signal")
signal money_changed(funds: int, delta: int)
## Le même mouvement, avec son poste (voir Accounts) ; pas émis au chargement d'une partie.
signal money_moved(delta: int, category: StringName)
## Un élément du catalogue a été acheté (`item` : PlacedWall, PlacedFloor, PlacedOpening ou PlacedObject).
@warning_ignore("unused_signal")
signal item_bought(item: Resource, price: int)
## Un élément a été revendu ou démoli, pour `refund` Mz.
@warning_ignore("unused_signal")
signal item_sold(item: Resource, refund: int)

# --- Éditeur ------------------------------------------------------------------

## Un objet posé va être revendu ou déplacé : les actions qui le visent doivent s'arrêter.
@warning_ignore("unused_signal")
signal object_displaced(placed: Resource)
## Le joueur a choisi un objet dans le catalogue (mode Acheter), dans une collection.
@warning_ignore("unused_signal")
signal catalog_item_selected(definition: Resource, collection: StringName)
## Le placement en cours est terminé ou annulé (le catalogue désélectionne sa vignette).
@warning_ignore("unused_signal")
signal placement_ended
## L'interface a choisi un outil de construction (`option` : couleur de mur, sol, porte…).
@warning_ignore("unused_signal")
signal build_tool_selected(tool: StringName, option: Resource)
## Aperçu du coût près du pointeur (`cost` négatif = remboursement ; texte vide = masquer).
@warning_ignore("unused_signal")
signal cost_preview_changed(text: String, cost: int)

# --- Sélection et interface --------------------------------------------------

## Le joueur a sélectionné un autre personnage.
@warning_ignore("unused_signal")
signal character_selected(character: Node)
## Demande d'ouverture d'un menu contextuel.
## `options` : tableau de dictionnaires { "label": String, "callback": Callable }.
@warning_ignore("unused_signal")
signal context_menu_requested(title: String, options: Array, screen_position: Vector2)
## Petit message en bas de l'écran (« Pépin rentre du travail : +210 Mz »).
@warning_ignore("unused_signal")
signal notice(text: String)


# --- Travail ------------------------------------------------------------------

## Ouvrir les petites annonces pour ce Mouz ; `source` : &"telephone" ou &"ordinateur".
@warning_ignore("unused_signal")
signal job_board_requested(character: Node, source: StringName)
## Un Mouz rentre du travail et touche son salaire.
@warning_ignore("unused_signal")
signal salary_paid(character: Node, amount: int)
## Le niveau regardé change ; un Mouz change de niveau (escalier).
@warning_ignore("unused_signal")
signal view_level_changed(level: int)
@warning_ignore("unused_signal")
signal character_level_changed(character: Node, level: int)
## Un objet tombe en panne / est réparé.
@warning_ignore("unused_signal")
signal object_broke(smart_object: Node)
@warning_ignore("unused_signal")
signal object_repaired(smart_object: Node)
## Un voisin arrive en visite / repart chez lui.
@warning_ignore("unused_signal")
signal visitor_arrived(visitor: Node)
@warning_ignore("unused_signal")
signal visitor_left(visitor: Node)
## Un Mouz a gagné de l'argent à la maison (tableau vendu, mission rendue…).
@warning_ignore("unused_signal")
signal home_income(character: Node, amount: int)
## Un Mouz gagne un niveau dans une compétence.
@warning_ignore("unused_signal")
signal skill_level_up(character: Node, skill: StringName, level: int)
## Un Mouz change de grade dans son métier (`up` : promotion, sinon rétrogradation).
@warning_ignore("unused_signal")
## Un enfant ou un ado a fini ses devoirs (voir MouzSchool).
signal homework_done(character: Node)
## Le bulletin du vendredi : moyenne sur 20 et appréciation (« Félicitations »…).
signal report_card(character: Node, average: float, mention: String)
signal grade_changed(character: Node, grade: int, up: bool)


# --- Factures -----------------------------------------------------------------

## Une facture arrive.
@warning_ignore("unused_signal")
signal bill_received(amount: int)
## L'électricité est coupée (`cut`) ou rétablie.
@warning_ignore("unused_signal")
signal power_cut_changed(cut: bool)

## Un Mouz de la famille s'est évanoui (énergie à zéro), ou s'est relevé.
@warning_ignore("unused_signal")
signal character_fainted(character: Node, fainted: bool)
## Un Mouz de la famille est mort (`cause` : &"faim"). Émis juste avant qu'il quitte le monde.
@warning_ignore("unused_signal")
signal character_died(character: Node, cause: StringName)
## Un visiteur a jugé la maison (note de beauté, voir Visits.judge).
@warning_ignore("unused_signal")
signal house_judged(visitor: Node, score: float)
## Le dernier Mouz de la famille est mort.
@warning_ignore("unused_signal")
signal family_ended()
