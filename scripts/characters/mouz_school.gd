class_name MouzSchool
extends Node
## L'école des enfants et des ados (enfant du Mouz), sur le modèle du travail (MouzJob) :
##  - du lundi au vendredi, à 8 h, il laisse tomber ce qu'il faisait et part par la rue (le car
##    scolaire) ; il revient à la fin des cours (HOURS selon l'âge) ;
##  - chaque jour d'école donne une note sur 20, selon son humeur au départ, sa fatigue et ses
##    devoirs de la veille (faits au bureau, à la table ou, mieux, au bureau d'écolier) ;
##  - sa moyenne bouge doucement vers ces notes ; le vendredi, il rapporte son bulletin.
##    Une bonne moyenne vaut une prime des grands-parents (REWARDS).
## Un ado qui a un métier va quand même en cours ; il ne part au travail que hors de l'école.

signal changed

## Heures de cours selon l'âge.
const HOURS := {&"enfant": Vector2i(8, 15), &"ado": Vector2i(8, 16)}
const SCHOOL_NAMES := {&"enfant": "École", &"ado": "Collège"}
## Jours d'école (0 = lundi) et jour du bulletin.
const SCHOOL_DAYS := [0, 1, 2, 3, 4]
const REPORT_DAY := 4
## Moyenne de départ, et poids de la note du jour dans la moyenne.
const START_AVERAGE := 12.0
const DAY_WEIGHT := 0.25
## Note du jour : base, humeur au départ ([humeur minimale, points], du meilleur au pire), fatigue.
const BASE_MARK := 11.0
const MOOD_MARKS := [[65.0, 3.0], [40.0, 1.0], [0.0, -2.0]]
const TIRED_ENERGY := 20.0
const TIRED_PENALTY := 2.0
## Devoirs faits la veille (au bureau d'écolier : HOMEWORK_DESK_BONUS en plus), ou pas faits.
const HOMEWORK_BONUS := 4.0
const HOMEWORK_DESK_BONUS := 1.5
const NO_HOMEWORK_PENALTY := 3.0
const HOMEWORK_ACTION := &"faire_devoirs"
const SCHOOL_DESK := &"bureau_ecolier"
## Bulletin : [moyenne minimale, appréciation, prime des grands-parents].
const REWARDS := [
	[16.0, "Félicitations", 300],
	[14.0, "Compliments", 150],
	[12.0, "Encouragements", 50],
	[10.0, "Passable", 0],
	[0.0, "Avertissement", 0],
]
const MIN_STAY_MINUTES := 30
const MAX_WALK_MINUTES := 20

## Vrai pendant les cours, une fois sorti du terrain.
var away := false
var average := START_AVERAGE
## Dernière note du jour (-1 : pas encore de note).
var last_mark := -1.0
## Dernier jour d'école où il est parti, et dernier bulletin (jour de jeu).
var school_day := 0
var report_day := 0
## Devoirs faits depuis le dernier jour d'école : 0 (non), 1 (oui), 2 (au bureau d'écolier).
var homework := 0
## Dernière appréciation du bulletin ("" avant le premier).
var last_report := ""

var _character: Character
var _leaving: QueuedAction
var _leave_started := 0.0


func setup(character: Character) -> void:
	_character = character
	GameClock.minute_changed.connect(_on_minute_changed)
	EventBus.action_finished.connect(_on_action_finished)
	EventBus.action_cancelled.connect(_on_action_cancelled)


## Va à l'école : enfants et ados de la famille jouée.
func enrolled() -> bool:
	return _character != null and not _character.is_visitor() and HOURS.has(_age())


func is_leaving() -> bool:
	return _leaving != null


## En cours ou en route.
func is_busy() -> bool:
	return away or _leaving != null


func hours() -> Vector2i:
	return HOURS.get(_age(), Vector2i(8, 15))


## « École · 8 h – 15 h · 13,5 / 20 », « À l'école jusqu'à 15 h », « Part à l'école ».
func status_text() -> String:
	if not enrolled():
		return ""
	var name: String = SCHOOL_NAMES[_age()]
	if away:
		return "%s jusqu'à %d h" % ["À l'école" if _age() == &"enfant" else "Au collège", hours().y]
	if _leaving != null:
		return "Part %s" % ("à l'école" if _age() == &"enfant" else "au collège")
	return "%s · %d h – %d h · %s / 20" % [name, hours().x, hours().y, format_mark(average)]


## « Devoirs faits », « Devoirs à faire » (pour le panneau).
func homework_text() -> String:
	return "Devoirs faits" if homework > 0 else "Devoirs à faire"


## Pourquoi il ne peut pas faire ses devoirs ("" s'il peut).
func homework_problem() -> String:
	if not enrolled():
		return "pas d'école"
	if homework > 0:
		return "déjà faits"
	return ""


## Appréciation et prime pour cette moyenne.
static func report_for(value: float) -> Array:
	for step in REWARDS:
		if value >= step[0]:
			return step
	return REWARDS[-1]


static func format_mark(value: float) -> String:
	var rounded := snappedf(value, 0.5)
	return (str(int(rounded)) if is_equal_approx(rounded, floorf(rounded)) else "%d,5" % int(rounded))


func _age() -> StringName:
	if _character == null or _character.profile == null or _character.profile.appearance == null:
		return &"adulte"
	return _character.profile.appearance.age


func _on_minute_changed(day: int, hour: int, minute: int) -> void:
	if not enrolled() or not is_inside_tree():
		return
	var now := hour * 60 + minute
	var start := hours().x * 60
	var end := hours().y * 60
	if away:
		if now >= end or now < start:
			_return_home()
		return
	if _leaving != null and GameClock.total_minutes - _leave_started > MAX_WALK_MINUTES:
		_character.queue.cancel(_leaving)
		return
	if _leaving != null or school_day == day or not JobBoard.weekday(day) in SCHOOL_DAYS:
		return
	if _character.job.away or _character.job.is_leaving():
		return
	if now >= start and now <= end - MIN_STAY_MINUTES:
		school_day = day
		_leave()


func _leave() -> void:
	for action in _character.queue.items.duplicate():
		_character.queue.cancel(action)
	_leaving = QueuedAction.move_to(_character.world.street_cell())
	_leave_started = GameClock.total_minutes
	_character.queue.enqueue(_leaving)
	changed.emit()


func _on_action_cancelled(character: Node, action: RefCounted) -> void:
	if character == _character and action == _leaving:
		_leaving = null
		_go_away()


func _on_action_finished(character: Node, action: RefCounted) -> void:
	if character != _character:
		return
	if action == _leaving:
		_leaving = null
		_go_away()
		return
	var queued := action as QueuedAction
	if queued.definition != null and queued.definition.id == HOMEWORK_ACTION and queued.state == QueuedAction.State.DONE \
			and queued.elapsed_minutes >= queued.definition.duration_minutes and enrolled():
		var at_desk: bool = queued.target_object != null and queued.target_object.definition.id == SCHOOL_DESK
		homework = 2 if at_desk else 1
		EventBus.homework_done.emit(_character)
		changed.emit()


func _go_away() -> void:
	for action in _character.queue.items.duplicate():
		_character.queue.cancel(action)
	away = true
	_character.visible = false
	last_mark = _mark_of_the_day()
	average = clampf(lerpf(average, last_mark, DAY_WEIGHT), 0.0, 20.0)
	homework = 0
	changed.emit()


## Note du jour selon la forme au départ et les devoirs.
func _mark_of_the_day() -> float:
	var mark := BASE_MARK
	var mood := _character.needs.get_mood()
	for step in MOOD_MARKS:
		if mood >= step[0]:
			mark += step[1]
			break
	if _character.needs.has_need(&"energie") and _character.needs.get_value(&"energie") < TIRED_ENERGY:
		mark -= TIRED_PENALTY
	match homework:
		2:
			mark += HOMEWORK_BONUS + HOMEWORK_DESK_BONUS
		1:
			mark += HOMEWORK_BONUS
		_:
			mark -= NO_HOMEWORK_PENALTY
	return clampf(mark, 0.0, 20.0)


func _return_home() -> void:
	away = false
	_character.position = _character.world.navigation.cell_to_world(_character.world.street_cell())
	_character.visible = true
	var name := _character.get_display_name()
	var friday := JobBoard.weekday(GameClock.get_day()) == REPORT_DAY
	EventBus.notice.emit("%s rentre %s : %s / 20 aujourd'hui. %s" % [
			name, "de l'école" if _age() == &"enfant" else "du collège", format_mark(last_mark),
			"Des devoirs pour lundi !" if friday else "Il y a des devoirs !"])
	if JobBoard.weekday(GameClock.get_day()) == REPORT_DAY and report_day != GameClock.get_day():
		_report()
	changed.emit()


## Le bulletin de la semaine : appréciation, prime des grands-parents.
func _report() -> void:
	report_day = GameClock.get_day()
	var step := report_for(average)
	last_report = step[1]
	var text := "Bulletin de %s : %s / 20, %s." % [_character.get_display_name(), format_mark(average), step[1].to_lower()]
	if step[2] > 0:
		Wallet.receive(step[2], &"primes")
		text += " Les grands-parents envoient %s !" % Palette.format_mz(step[2])
	EventBus.report_card.emit(_character, average, step[1])
	EventBus.notice.emit(text)


func to_dict() -> Dictionary:
	return {"away": away, "average": average, "last_mark": last_mark, "school_day": school_day,
			"report_day": report_day, "homework": homework, "last_report": last_report}


func restore(data: Dictionary) -> void:
	average = float(data.get("average", START_AVERAGE))
	last_mark = float(data.get("last_mark", -1.0))
	school_day = int(data.get("school_day", 0))
	report_day = int(data.get("report_day", 0))
	homework = int(data.get("homework", 0))
	last_report = String(data.get("last_report", ""))
	away = bool(data.get("away", false)) and enrolled()
	if away:
		_character.visible = false
	changed.emit()
