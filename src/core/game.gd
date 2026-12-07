extends Node
## Verbindet den Simulationskern mit der Oberfläche. (Autoload "Game")
## Hier läuft die Zeitsteuerung: Pause und fünf Geschwindigkeiten, unabhängig von der Bildrate.

## Spieltage pro echter Sekunde je Geschwindigkeitsstufe (Index 0 wird nicht benutzt).
## Stufe 1: ein Monat in 30 Sekunden (Krieg, Krisen), Stufe 2: ein Monat in 12 Sekunden (normal),
## Stufe 5: ein Jahr in etwa 18 Sekunden. Vier Jahre dauern auf der schnellsten Stufe gut eine Minute.
const DAYS_PER_SECOND: PackedFloat32Array = [0.0, 0.5, 1.5, 3.0, 6.0, 12.0]  # Lucas 07.12.: etwas langsamer
const MAX_DAYS_PER_FRAME := 6

var defs: Definitions
var sim: Simulation
var speed: int = 2
var paused: bool = true
var _accumulator: float = 0.0


func _ready() -> void:
	defs = Definitions.load_all()
	process_mode = Node.PROCESS_MODE_ALWAYS


func has_game() -> bool:
	return sim != null


var state: GameState:
	get:
		return sim.state if sim else null


func new_game() -> void:
	_set_sim(Simulation.new_game(defs, "", randi_range(1, 1 << 30)))
	paused = true
	EventBus.game_started.emit()


func load_game(slot_name: String) -> bool:
	var st := SaveSystem.load_state(slot_name)
	if st == null:
		return false
	_set_sim(Simulation.new(defs, st))
	paused = true
	EventBus.game_loaded.emit()
	return true


func save_game(slot_name: String) -> bool:
	return sim != null and SaveSystem.save(sim.state, slot_name) == OK


func set_player_country(id: String) -> void:
	sim.state.player_country = id
	# Zu Spielbeginn stellt der Spieler seine Regierung selbst zusammen
	sim.state.country(id).flags["formation_until"] = sim.state.date.month_index() + 2
	EventBus.state_changed.emit()


func issue(cmd: Command) -> bool:
	var ok := sim.issue(cmd)
	if ok:
		EventBus.state_changed.emit()
	return ok


# --- Zeitsteuerung ---

func set_speed(s: int) -> void:
	speed = clampi(s, 1, DAYS_PER_SECOND.size() - 1)
	EventBus.speed_changed.emit(speed, paused)


func set_paused(p: bool) -> void:
	paused = p
	_accumulator = 0.0
	EventBus.speed_changed.emit(speed, paused)


func toggle_pause() -> void:
	set_paused(not paused)


func _process(delta: float) -> void:
	if sim == null or paused or sim.state.player_country == "" or sim.state.world.has("toppled"):
		return
	_accumulator += delta * DAYS_PER_SECOND[speed]
	var days := 0
	while _accumulator >= 1.0 and days < MAX_DAYS_PER_FRAME and not paused and not sim.state.world.has("toppled"):
		_accumulator -= 1.0
		days += 1
		sim.advance_day()
	if _accumulator > MAX_DAYS_PER_FRAME:
		_accumulator = 0.0  # Rechner kommt nicht hinterher: nicht aufstauen


func _set_sim(s: Simulation) -> void:
	sim = s
	sim.day_passed.connect(func(d: GameDate): EventBus.day_passed.emit(d))
	sim.month_passed.connect(_on_month)
	sim.sim_event.connect(_on_sim_event)
	sim.command_rejected.connect(func(t: String): EventBus.notification.emit("", t, 1))
	sim.formation_open.connect(func(id: String):
		set_paused(true)
		EventBus.formation_open.emit(id))
	sim.government_changed.connect(func(id: String, t: String):
		set_paused(true)
		EventBus.government_changed.emit(id, t))


func _on_month(d: GameDate) -> void:
	EventBus.month_processed.emit(d)
	if Settings.autosave_enabled and sim.state.player_country != "" and not sim.state.world.has("toppled"):
		SaveSystem.autosave(sim.state)


func _on_sim_event(country_id: String, text: String, level: int) -> void:
	var is_player := sim.state.is_player(country_id)
	# Andere Länder nur bei Warnungen melden, sonst wird es zu viel
	if not is_player and level < 2:
		return
	# Bei fast 200 Ländern: Warnungen nur aus wichtigen Ländern (große Volkswirtschaften, Europa) und von Kriegsgegnern
	if not is_player and not EconomySystem.is_detail(sim.state, country_id) and not sim.state.at_war(sim.state.player_country, country_id):
		return
	EventBus.notification.emit(country_id, text, level)
	if is_player and level >= 2 and Settings.pause_on_warnings:
		set_paused(true)
