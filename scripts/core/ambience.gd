class_name Ambience
extends Node
## Les ambiances sonores en boucle (enfant du monde), en fondu selon ce qui se passe :
##  - la pluie (plus forte pendant un orage), avec un coup de tonnerre après chaque éclair ;
##  - le brouhaha du café, le marché du parc (de MARKET_HOURS), en sortie (voir Outings) ;
##  - le feu qui crépite, tant que quelque chose brûle (voir Mishaps).
## Les sons sont ceux de tools/generer_sons.py (`assets/sons/`) : on peut les remplacer par de vrais
## enregistrements du même nom. Ils se taisent avec les bruitages (Sfx.enabled).

const FOLDER := "res://assets/sons/%s.wav"
## Volume de chaque ambiance quand elle joue (dB), et en silence.
const LEVELS := {&"pluie": -14.0, &"cafe": -16.0, &"marche": -16.0, &"feu": -12.0}
const STORM_BOOST := 5.0
const SILENT_DB := -48.0
## Vitesse du fondu (dB par seconde).
const FADE_SPEED := 18.0
const MARKET_HOURS := Vector2i(8, 19)
## Délai entre l'éclair et le tonnerre (secondes réelles).
const THUNDER_DELAY := Vector2(0.4, 1.8)

var world: World
var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _rng := RandomNumberGenerator.new()


func setup(p_world: World) -> void:
	world = p_world
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in LEVELS:
		var path: String = FOLDER % id
		if not ResourceLoader.exists(path):
			continue
		var player := AudioStreamPlayer.new()
		player.stream = load(path)
		player.volume_db = SILENT_DB
		add_child(player)
		_players[id] = player


## Un coup de tonnerre, un peu après l'éclair (WeatherSky l'appelle à chaque éclat).
func thunder() -> void:
	if not Sfx.enabled:
		return
	get_tree().create_timer(_rng.randf_range(THUNDER_DELAY.x, THUNDER_DELAY.y)).timeout.connect(
			func() -> void: Sfx.play(&"tonnerre", -2.0))


## Volume voulu pour chaque ambiance en ce moment (absente : silence).
func wanted() -> Dictionary:
	var result := {}
	if world == null:
		return result
	var kind := world.weather.current()
	if kind in [&"pluie", &"orage"]:
		result[&"pluie"] = LEVELS[&"pluie"] + (STORM_BOOST if kind == &"orage" else 0.0)
	match world.outings.kind():
		&"cafe":
			result[&"cafe"] = LEVELS[&"cafe"]
		&"parc":
			var hour := GameClock.get_hour()
			if hour >= MARKET_HOURS.x and hour < MARKET_HOURS.y:
				result[&"marche"] = LEVELS[&"marche"]
	if not world.mishaps.burning().is_empty():
		result[&"feu"] = LEVELS[&"feu"]
	return result


func _process(delta: float) -> void:
	if world == null or not is_inside_tree():
		return
	var targets := wanted() if Sfx.enabled else {}
	for id in _players:
		var player := _players[id]
		var target: float = targets.get(id, SILENT_DB)
		player.volume_db = move_toward(player.volume_db, target, FADE_SPEED * delta)
		if player.volume_db > SILENT_DB + 0.5 and not player.playing:
			player.play()
		elif player.volume_db <= SILENT_DB + 0.5 and player.playing and not targets.has(id):
			player.stop()
