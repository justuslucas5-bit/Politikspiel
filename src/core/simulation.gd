class_name Simulation
extends RefCounted
## Der Simulationskern: hält Spielzustand und Systeme und rechnet Tag für Tag.
## Kennt keine Grafik und keine Autoloads, daher auch ohne Godot-Fenster testbar.

signal day_passed(date: GameDate)
signal month_passed(date: GameDate)
signal sim_event(country_id: String, text: String, level: int)
signal command_rejected(text: String)
signal command_applied(cmd: Command)

var defs: Definitions
var state: GameState
var economy: EconomySystem
var population: PopulationSystem
var ai: SimpleAI


func _init(p_defs: Definitions, p_state: GameState) -> void:
	defs = p_defs
	state = p_state
	economy = EconomySystem.new(defs)
	population = PopulationSystem.new(defs)
	ai = SimpleAI.new(defs)


## Neues Spiel ab 1. Januar 2025 mit den Startwerten aus data/.
static func new_game(p_defs: Definitions, player_country: String = "") -> Simulation:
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
	return sim


## Befehl sofort ausführen (Spieler oder KI). Gibt true zurück, wenn er angenommen wurde.
func issue(cmd: Command) -> bool:
	var err := cmd.validate(state, defs)
	if err != "":
		command_rejected.emit(err)
		return false
	cmd.execute(state, defs)
	state.log_command(cmd.describe(defs))
	command_applied.emit(cmd)
	return true


## Einen Tag weiterrechnen.
func advance_day() -> void:
	var flags := state.date.advance()
	if flags & GameDate.NEW_MONTH:
		_monthly()
	day_passed.emit(state.date)
	if flags & GameDate.NEW_MONTH:
		month_passed.emit(state.date)
	_flush_events()


func advance_days(n: int) -> void:
	for i in n:
		advance_day()


## Feste Reihenfolge: Wirtschaft -> Bevölkerung -> KI
func _monthly() -> void:
	for c in state.countries.values():
		(c as CountryState).explain.clear()
	economy.monthly(state)
	population.monthly(state)
	for cmd in ai.monthly(state):
		issue(cmd)


func _flush_events() -> void:
	if state.pending_events.is_empty():
		return
	var events := state.pending_events.duplicate()
	state.pending_events.clear()
	for e in events:
		sim_event.emit(e["country"], e["text"], e["level"])
