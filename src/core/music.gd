extends Node
## Hintergrundmusik mit Stimmungen (Autoload "Music"). Die Stücke sind gemeinfrei (CC0, FreePD),
## Quellen in assets/music/QUELLEN.md.
##
## Stimmung je Lage des eigenen Landes: Menü, Frieden, Krise (Rezession, hohe Arbeitslosigkeit,
## kein Zugang zu den Finanzmärkten) oder Krieg. Beim Wechsel wird weich übergeblendet.
## Taste M schaltet die Musik stumm, die Lautstärke steht im Spielmenü.

const DIR := "res://assets/music/"
const PLAYLISTS := {
	"menu": ["menu_rulers_of_our_lands"],
	"peace": ["peace_novus_initium", "peace_hopeful", "peace_think_about_it"],
	"crisis": ["crisis_driving_concern", "peace_think_about_it"],
	"war": ["war_beginning_of_conflict", "war_honor_bound"],
}
const FADE := 2.5

var mood := ""
var duck := false   ## leiser, solange die Nachrichtensprecherin spricht
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _index := {}
var _fade := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.volume_db = -80.0
		p.finished.connect(_next.bind(i))
		add_child(p)
		_players.append(p)
	EventBus.month_processed.connect(func(_d): update_mood())
	EventBus.game_started.connect(update_mood)
	EventBus.game_loaded.connect(update_mood)


## Lautstärke 0 bis 1 aus den Einstellungen
func volume() -> float:
	return 0.0 if Settings.music_muted else Settings.music_volume * (0.3 if duck else 1.0)


func set_mood(m: String) -> void:
	if m == mood or not PLAYLISTS.has(m):
		return
	mood = m
	_play_next_track()


## Stimmung aus der Lage des Spielerlandes
func update_mood() -> void:
	if Game.state == null or Game.state.player_country == "":
		set_mood("menu")
		return
	var c := Game.state.player()
	if not Game.state.enemies_of(c.id).is_empty():
		set_mood("war")
	elif c.growth < -1.0 or c.unemployment > c.natural_unemployment + 3.0 or not FinanceSystem.access_open(c):
		set_mood("crisis")
	else:
		set_mood("peace")


func _play_next_track() -> void:
	var list: Array = PLAYLISTS[mood]
	var i := (int(_index.get(mood, -1)) + 1) % list.size()
	_index[mood] = i
	var stream := load(DIR + String(list[i]) + ".ogg") as AudioStream
	if stream == null:
		return
	_active = 1 - _active
	var p := _players[_active]
	p.stream = stream
	p.volume_db = -60.0
	p.play()
	_fade = FADE


func _next(i: int) -> void:
	if i == _active:
		_play_next_track()


func _process(delta: float) -> void:
	var target := linear_to_db(maxf(0.0001, volume()))
	var cur := _players[_active]
	var old := _players[1 - _active]
	if _fade > 0.0:
		_fade -= delta
		var t := clampf(1.0 - _fade / FADE, 0.0, 1.0)
		cur.volume_db = lerpf(-60.0, target, t)
		old.volume_db = lerpf(target, -60.0, t)
		if _fade <= 0.0:
			old.stop()
	else:
		cur.volume_db = target


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_M:
		Settings.music_muted = not Settings.music_muted
		Settings.save()
