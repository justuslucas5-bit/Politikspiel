class_name GameDate
extends RefCounted
## Spieldatum mit Tag, Monat und Jahr. Der kleinste Simulationsschritt ist ein Tag.

const NEW_MONTH := 1
const NEW_YEAR := 2

const MONTH_NAMES: PackedStringArray = [
	"Januar", "Februar", "März", "April", "Mai", "Juni",
	"Juli", "August", "September", "Oktober", "November", "Dezember",
]
const MONTH_SHORT: PackedStringArray = [
	"Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez",
]

var year: int = 2025
var month: int = 1
var day: int = 1


func _init(y: int = 2025, m: int = 1, d: int = 1) -> void:
	year = y
	month = m
	day = d


static func is_leap_year(y: int) -> bool:
	return (y % 4 == 0 and y % 100 != 0) or y % 400 == 0


static func days_in_month(y: int, m: int) -> int:
	match m:
		2:
			return 29 if is_leap_year(y) else 28
		4, 6, 9, 11:
			return 30
		_:
			return 31


## Rückt einen Tag weiter. Gibt NEW_MONTH und/oder NEW_YEAR als Bit-Flags zurück.
func advance() -> int:
	var flags := 0
	day += 1
	if day > days_in_month(year, month):
		day = 1
		month += 1
		flags |= NEW_MONTH
		if month > 12:
			month = 1
			year += 1
			flags |= NEW_YEAR
	return flags


## Laufende Monatsnummer, praktisch für Vergleiche und Diagrammachsen.
func month_index() -> int:
	return year * 12 + (month - 1)


func format_long() -> String:
	return "%d. %s %d" % [day, MONTH_NAMES[month - 1], year]


func format_month() -> String:
	return "%s %d" % [MONTH_SHORT[month - 1], year]


func copy() -> GameDate:
	return GameDate.new(year, month, day)


func to_dict() -> Dictionary:
	return {"year": year, "month": month, "day": day}


static func from_dict(d: Dictionary) -> GameDate:
	return GameDate.new(int(d["year"]), int(d["month"]), int(d["day"]))
