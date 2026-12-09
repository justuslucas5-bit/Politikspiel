class_name Simulation
extends RefCounted
## Der Simulationskern: hält Spielzustand und Systeme und rechnet Tag für Tag.
## Kennt keine Grafik und keine Autoloads, daher auch ohne Godot-Fenster testbar.

signal day_passed(date: GameDate)
signal month_passed(date: GameDate)
signal sim_event(country_id: String, text: String, level: int)
signal command_rejected(text: String)
signal command_applied(cmd: Command)
signal government_changed(country_id: String, text: String)
signal formation_open(country_id: String)

var defs: Definitions
var state: GameState
var economy: EconomySystem
var population: PopulationSystem
var ai: SimpleAI
var politics: PoliticsSystem
var military: MilitarySystem
var diplomacy: DiplomacySystem


func _init(p_defs: Definitions, p_state: GameState) -> void:
	defs = p_defs
	state = p_state
	economy = EconomySystem.new(defs)
	population = PopulationSystem.new(defs)
	ai = SimpleAI.new(defs)
	politics = PoliticsSystem.new(defs)
	politics.government_changed.connect(func(id: String, t: String): government_changed.emit(id, t))
	politics.formation_open.connect(func(id: String): formation_open.emit(id))
	military = MilitarySystem.new(defs)
	diplomacy = DiplomacySystem.new(defs)
	# Ältere Spielstände ohne Politik nachrüsten
	if not state.countries.is_empty():
		var missing := false
		for c in state.countries.values():
			if (c as CountryState).politics.is_empty():
				missing = true
		if missing:
			politics.initialize(state, int(state.world.get("rng_seed", 20250101)))
		for c in state.countries.values():
			PoliticsSystem.ensure_laws(defs, c as CountryState)
		if not state.world.get("military_ready", false):
			military.initialize(state)
		if not state.world.has("diplomacy"):
			diplomacy.initialize(state)


## Neues Spiel ab 1. Januar 2025 mit den Startwerten aus data/.
static func new_game(p_defs: Definitions, player_country: String = "", seed_value: int = 20250101) -> Simulation:
	var s := GameState.new()
	s.date = GameDate.new(2025, 1, 1)
	s.player_country = player_country
	s.country_ids = p_defs.country_ids()
	for id in s.country_ids:
		var src: Dictionary = p_defs.countries[id]
		var c := CountryState.new()
		c.id = id
		c.name = src["name"]
		c.color = Color.html(String(src["color"]))
		c.currency = src["currency"]
		s.countries[id] = c
	var owners := PackedStringArray()
	owners.resize(p_defs.province_count() + 1)
	for p in p_defs.map["provinces"]:
		owners[int(p["id"])] = String(p["country"])
	s.province_owner = owners
	var sim := Simulation.new(p_defs, s)
	sim.economy.initialize(s)
	sim.population.initialize(s)
	sim.politics.initialize(s, seed_value)
	sim.military.initialize(s)
	sim.diplomacy.initialize(s)
	if player_country != "":
		s.country(player_country).flags["formation_until"] = s.date.month_index() + 2
	return sim


## Befehl sofort ausführen (Spieler oder KI). Gibt true zurück, wenn er angenommen wurde.
func issue(cmd: Command) -> bool:
	var err := cmd.validate(state, defs)
	if err != "":
		# Abgelehnte KI-Befehle (z. B. von der Koalition blockiert) nicht als Meldung zeigen
		if state.is_player(cmd.country_id) or state.player_country == "":
			command_rejected.emit(err)
		return false
	cmd.execute(state, defs)
	state.log_command(cmd.describe(defs))
	command_applied.emit(cmd)
	return true


## Einen Tag weiterrechnen.
func advance_day() -> void:
	var flags := state.date.advance()
	military.daily(state)
	if flags & GameDate.NEW_MONTH:
		_monthly()
	day_passed.emit(state.date)
	if flags & GameDate.NEW_MONTH:
		month_passed.emit(state.date)
	_flush_events()


func advance_days(n: int) -> void:
	for i in n:
		advance_day()


## Feste Reihenfolge: Wirtschaft -> Bevölkerung -> Politik -> Militär -> Diplomatie -> KI
## (Bewegung und Kampf laufen täglich in military.daily)
func _monthly() -> void:
	for c in state.countries.values():
		(c as CountryState).explain.clear()
	economy.monthly(state)
	population.monthly(state)
	politics.monthly(state)
	military.monthly(state)
	diplomacy.monthly(state)
	for cmd in ai.monthly(state):
		issue(cmd)
	for cmd in politics.ai_commands(state):
		issue(cmd)
	for cmd in diplomacy.ai_commands(state):
		issue(cmd)


func _flush_events() -> void:
	if state.pending_events.is_empty():
		return
	var events := state.pending_events.duplicate()
	state.pending_events.clear()
	for e in events:
		sim_event.emit(e["country"], e["text"], e["level"])
