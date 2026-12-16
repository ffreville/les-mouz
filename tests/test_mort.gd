extends "res://tests/test_case.gd"
## Les besoins au plus bas : évanouissement, mort de faim (tombe, deuil), réglage par cause de mort,
## fin de la famille. Les réglages de mort du joueur sont remis comme avant.

var _saved: Dictionary = {}


func run() -> void:
	for cause in Mortality.CAUSES:
		_saved[cause[0]] = Mortality.allows(cause[0])
	await new_game()
	var world := await open_plot("lilas_3")
	check(world != null, "la maison s'ouvre")
	if world == null:
		return
	var mortality := world.mortality
	var first: Character = world.characters[0]

	# Épuisement : il s'évanouit, puis se relève fatigué.
	first.needs.change(&"energie", -200.0)
	mortality._on_ticked(1.0)
	check(first.fainted, "à bout d'énergie, le Mouz s'évanouit")
	mortality._on_ticked(Mortality.FAINT_MINUTES + 1.0)
	check(not first.fainted, "il se relève au bout de deux heures")
	check(first.needs.get_value(&"energie") >= Mortality.WAKE_ENERGY - 1.0, "il se relève avec un peu d'énergie")

	# Mort de faim désactivée : il ne meurt pas.
	Mortality.set_allowed(&"faim", false)
	first.needs.change(&"faim", -200.0)
	for hour in Mortality.STARVE_HOURS + 2:
		mortality._on_ticked(60.0)
	check(first in world.characters, "sans la mort de faim, le Mouz survit")
	mortality.starving.clear()

	# Mort de faim permise : il meurt au bout d'un jour, une tombe apparaît, la famille est en deuil.
	Mortality.set_allowed(&"faim", true)
	var others: Array[Character] = []
	var pleasure: Dictionary = {}
	for character in world.characters:
		if character != first:
			others.append(character)
			pleasure[character] = character.needs.get_value(&"plaisir")
	var name := first.get_display_name()
	first.needs.change(&"faim", -200.0)
	for hour in Mortality.STARVE_HOURS + 2:
		mortality._on_ticked(60.0)
	check(first not in world.characters, "au bout d'un jour sans manger, le Mouz meurt")
	var tomb: PlacedObject = null
	for level in world.lot.levels:
		for placed in level.objects:
			if placed.definition.id == &"tombe":
				tomb = placed
	check(tomb != null, "une pierre tombale apparaît")
	if tomb != null:
		check(name in tomb.label and "de faim" in tomb.label, "la tombe porte son nom et la cause (%s)" % tomb.label)
	for character in others:
		check(character.needs.get_value(&"plaisir") < pleasure[character], "%s est en deuil" % character.get_display_name())

	# Fin de la famille quand il ne reste personne.
	var ended := [false]
	var on_end := func() -> void: ended[0] = true
	node("EventBus").family_ended.connect(on_end)
	for character in world.characters.duplicate():
		mortality.die(character, &"incendie")
	await frames(5)
	node("EventBus").family_ended.disconnect(on_end)
	check(world.characters.is_empty(), "plus personne dans la famille")
	check(ended[0], "la fin de la famille est annoncée")


func cleanup() -> void:
	for cause in _saved:
		Mortality.set_allowed(cause, _saved[cause])
	await super()
