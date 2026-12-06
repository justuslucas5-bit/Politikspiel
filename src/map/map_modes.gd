class_name MapModes
extends RefCounted
## Kartenmodi: welche Farbe bekommt eine Provinz? Werte stammen aus dem Spielzustand.

const MODES: Array[Dictionary] = [
	{"id": "political", "name": "Politisch", "key": "Länder"},
	{"id": "military", "name": "Militär", "key": "Truppen und Fronten"},
	{"id": "gdp_pc", "name": "Wohlstand", "key": "BIP pro Kopf", "min": 15000.0, "max": 90000.0, "fmt": "€"},
	{"id": "growth", "name": "Wachstum", "key": "Wachstum", "min": -3.0, "max": 4.0, "fmt": "%"},
	{"id": "unemployment", "name": "Arbeitslosigkeit", "key": "Arbeitslosigkeit", "min": 2.0, "max": 14.0, "fmt": "%", "invert": true},
	{"id": "inflation", "name": "Inflation", "key": "Inflation", "min": 0.0, "max": 8.0, "fmt": "%", "invert": true},
	{"id": "approval", "name": "Zustimmung", "key": "Zustimmung zur Regierung", "min": 20.0, "max": 65.0, "fmt": "%"},
]

const FOREIGN := Color(0.24, 0.26, 0.29)
const LOW := Color(0.78, 0.30, 0.28)
const MID := Color(0.85, 0.75, 0.35)
const HIGH := Color(0.32, 0.66, 0.42)


static func mode_info(id: String) -> Dictionary:
	for m in MODES:
		if m["id"] == id:
			return m
	return MODES[0]


## Wert eines Landes im gewählten Modus (null im politischen Modus).
static func value(mode: String, c: CountryState) -> float:
	match mode:
		"gdp_pc":
			return c.gdp_per_capita() / c.price_level
		"growth":
			return c.growth
		"unemployment":
			return c.unemployment
		"inflation":
			return c.inflation
		"approval":
			return c.approval
	return 0.0


static func gradient(t: float) -> Color:
	t = clampf(t, 0.0, 1.0)
	if t < 0.5:
		return LOW.lerp(MID, t * 2.0)
	return MID.lerp(HIGH, (t - 0.5) * 2.0)


## Modi, in denen die Kontrolle (Besetzung) statt des Besitzes gezeigt wird
static func shows_control(mode: String) -> bool:
	return mode == "political" or mode == "military"


static func country_color(mode: String, c: CountryState) -> Color:
	if mode == "political":
		return c.color
	if mode == "military":
		# Klare Lager: wir (blau), unsere Kriegsgegner (rot), alle anderen gedämpft
		var st := Game.state
		if st != null and st.player_country != "":
			if c.id == st.player_country:
				return Color(0.2, 0.45, 0.72)
			if st.at_war(st.player_country, c.id):
				return Color(0.66, 0.24, 0.22)
		return c.color.lerp(Color(0.24, 0.26, 0.3), 0.7)
	var m := mode_info(mode)
	var t := (value(mode, c) - float(m["min"])) / (float(m["max"]) - float(m["min"]))
	if m.get("invert", false):
		t = 1.0 - t
	return gradient(t)


## Kleine Helligkeitsabweichung je Provinz, damit Provinzen im politischen Modus unterscheidbar sind.
static func province_shade(province_id: int) -> float:
	var h := (province_id * 2654435761) % 1000
	return 0.94 + float(h) / 1000.0 * 0.1


static func format_value(mode: String, v: float) -> String:
	var m := mode_info(mode)
	if m.get("fmt", "") == "€":
		return Fmt.number(v, 0) + " €"
	return Fmt.pct(v, 1)
