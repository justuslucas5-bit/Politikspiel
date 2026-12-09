class_name FinanceSystem
extends RefCounted
## Staatsfinanzierung über die Finanzmärkte: Bonität, Zinsaufschlag, Marktzugang, Krise und Staatspleite.
##
## Ein Staat bezahlt Defizite mit neuen Anleihen. Anleger verlangen dafür einen Aufschlag, der von der
## Bonität abhängt. Die Bonität (Punkte 0 bis 100, angezeigt als AAA bis D) folgt den Grunddaten:
## Schuldenstand, Defizit, Zinslast im Verhältnis zu den Einnahmen, Wachstum, Inflation und Vertrauen.
## Märkte schauen nach vorn: Herabstufungen passieren schnell, Heraufstufungen langsam.
##
## Fällt die Bonität sehr tief, leiht niemand dem Staat mehr Geld (Marktzugang verloren):
## - Euro-Länder können kein eigenes Geld drucken. Der Staat muss seine Ausgaben (Renten, Gehälter,
##   Sozialleistungen, Investitionen) zwangsweise kürzen, bis das Defizit gedeckt ist.
## - Länder mit eigener Währung lassen die Zentralbank Anleihen kaufen (Gelddrucken). Das hält den
##   Staat zahlungsfähig, treibt aber die Inflation, im Extremfall bis zur Hyperinflation.
## - Reicht das nicht, kommt es zur Staatspleite: ein Teil der Schulden wird gestrichen, der Staat ist
##   für Jahre von den Märkten ausgeschlossen, Vertrauen und Investitionen brechen ein.

const SCORE_TOP := 92.0
const CLOSE_SCORE := 12.0         ## darunter verliert der Staat den Marktzugang
const REOPEN_SCORE := 25.0
const MAX_CUT := 0.85             ## höchstens so viel der Ausgaben kann ein Staat kurzfristig streichen
const MAX_MONETIZE := 15.0        ## höchstens so viel % des BIP finanziert die Zentralbank pro Jahr
const EMERGENCY_DEFICIT := 1.0    ## Notfinanzierung ohne Marktzugang (kurzfristige Kredite, Zahlungsaufschub) in % des BIP
const DEFAULT_HAIRCUT := 0.5
const EXCLUSION_MONTHS := 24
const RESCUE_PCT := 6.0           ## Hilfsprogramm (IWF und Partner): so viel % des BIP pro Jahr zu Beginn ...
const RESCUE_MONTHS := 36         ## ... abnehmend über drei Jahre
const RESCUE_MAX_DEFICIT := 12.0  ## bei höherem strukturellen Defizit gibt niemand Hilfskredite

const RATINGS: Array = [
	[90.0, "AAA"], [85.0, "AA+"], [80.0, "AA"], [75.0, "AA-"], [70.0, "A+"], [65.0, "A"], [60.0, "A-"],
	[55.0, "BBB+"], [50.0, "BBB"], [45.0, "BBB-"], [40.0, "BB+"], [35.0, "BB"], [30.0, "BB-"],
	[25.0, "B+"], [20.0, "B"], [15.0, "B-"], [8.0, "CCC"], [2.0, "CC"], [-1000.0, "C"],
]


static func score_of(rating: String) -> float:
	for r in RATINGS:
		if r[1] == rating:
			return float(r[0]) + 2.0
	return 60.0


static func rating(c: CountryState) -> String:
	var f := c.finance
	if f.is_empty():
		return "–"
	if int(f.get("default_months", -1)) >= 0 and int(f["default_months"]) < 6:
		return "D"
	var s := float(f.get("score", 60.0))
	for r in RATINGS:
		if s >= float(r[0]):
			return r[1]
	return "C"


static func investment_grade(c: CountryState) -> bool:
	return float(c.finance.get("score", 60.0)) >= 45.0


## Risikoaufschlag in Prozentpunkten je nach Bonität
static func spread(score: float) -> float:
	return maxf(0.0, 0.15 * (exp((90.0 - score) / 18.0) - 1.0))


## Aufschlag für dieses Land. Ärmere Länder finanzieren sich zum Teil über günstige Kredite von
## IWF, Weltbank und Partnern: Ihr Aufschlag wird beim Start so gedämpft, dass der Marktzins höchstens
## 2 Prozentpunkte über dem echten Durchschnittszins ihrer Schulden liegt (calib["spread_scale"]).
static func country_spread(c: CountryState) -> float:
	return spread(float(c.finance.get("score", 60.0))) * float(c.calib.get("spread_scale", 1.0))


static func access_open(c: CountryState) -> bool:
	return String(c.finance.get("access", "open")) == "open"


# ---------------------------------------------------------------------------

func init_country(c: CountryState, start_rating: String) -> void:
	c.finance = {"score": score_of(start_rating), "offset": 0.0, "access": "open", "cut": 0.0,
		"monetized": 0.0, "closed_months": 0, "default_months": -1, "penalty": 0.0, "mods": {},
		"raw_deficit": c.deficit_pct()}
	c.finance["offset"] = float(c.finance["score"]) - _fundamentals(c, c.deficit_pct())


## Bonität aus den Grunddaten (ohne Länder-Ruf)
func _fundamentals(c: CountryState, raw_deficit_pct: float) -> float:
	var interest := float(c.spending.get("interest", 0.0))
	var burden := interest / maxf(1.0, c.total_revenue) * 100.0
	return SCORE_TOP \
		- 25.0 * maxf(0.0, c.debt_ratio() - 0.6) \
		- 4.0 * maxf(0.0, raw_deficit_pct - 1.5) \
		- 0.8 * maxf(0.0, burden - 4.0) \
		+ clampf(c.growth, -6.0, 4.0) \
		- 0.6 * maxf(0.0, c.inflation - 4.0) \
		- 12.0 * maxf(0.0, 1.0 - c.confidence) \
		- 4.0 * c.mod("risk")


func bond_yield(c: CountryState, term_premium: float) -> float:
	return c.policy_rate + term_premium + country_spread(c)


## Nach der Haushaltsrechnung: Bonität, Marktzugang, Zwangskürzungen, Gelddrucken, Pleite.
## cut_amount = in diesem Monat zwangsweise gestrichene Ausgaben (Mrd. €/Jahr).
## Strukturelles Defizit = Defizit bei normaler Auslastung (Konjunktur herausgerechnet). Darauf schauen
## Ratingagenturen und Geldgeber vor allem, damit eine Rezession nicht automatisch zur Kürzungsspirale wird.
func monthly(state: GameState, c: CountryState, cut_amount: float) -> void:
	if c.finance.is_empty():
		init_country(c, "A")
	var f := c.finance
	var old_rating := rating(c)
	var raw_deficit := (c.deficit + cut_amount) / c.gdp * 100.0
	var util := maxf(0.3, 1.0 + c.output_gap())
	var ypot_n := c.gdp / util
	var struct_deficit := (c.total_spending + cut_amount - c.total_revenue / util) / ypot_n * 100.0
	f["raw_deficit"] = raw_deficit
	f["struct_deficit"] = struct_deficit
	var judged := struct_deficit + 0.5 * (raw_deficit - struct_deficit)

	# 1) Bonität: schnell herab, langsam herauf
	f["penalty"] = float(f.get("penalty", 0.0)) * pow(0.5, 1.0 / 60.0)   # Pleite wirkt jahrelang nach
	var target := _fundamentals(c, judged) + float(f["offset"]) - float(f["penalty"])
	var score := float(f["score"])
	var speed := 0.25 if target < score else 0.04
	score += (target - score) * speed
	f["score"] = clampf(score, 0.0, 100.0)

	# 2) Marktzugang
	var dm := int(f.get("default_months", -1))
	if dm >= 0:
		dm += 1
		f["default_months"] = dm
	var excluded := dm >= 0 and dm < EXCLUSION_MONTHS
	if access_open(c) and float(f["score"]) < CLOSE_SCORE:
		f["access"] = "closed"
		f["closed_months"] = 0
		_event(state, c, "%s verliert den Zugang zu den Finanzmärkten: Niemand kauft mehr Staatsanleihen. %s" % [
			c.name, "Die Zentralbank druckt Geld, um den Staat zu finanzieren." if c.currency != "EUR"
			else "Der Staat muss seine Ausgaben drastisch kürzen."], 3)
	elif not access_open(c) and not excluded and float(f["score"]) > REOPEN_SCORE:
		f["access"] = "open"
		f["rescue"] = false
		f["rescue_pct"] = 0.0
		_event(state, c, "%s kann sich wieder an den Finanzmärkten Geld leihen." % c.name, 0)

	# 3) Ohne Marktzugang: Gelddrucken (eigene Währung) und Zwangskürzungen
	var cut_target := 0.0
	var monetized := 0.0
	if not access_open(c):
		f["closed_months"] = int(f["closed_months"]) + 1
		var allowed := 0.0 if excluded else EMERGENCY_DEFICIT
		# Hilfsprogramm: Kredite von IWF und Partnern, wenn das Land seine Lage realistisch in den Griff
		# bekommen kann. Die Hilfe sinkt über drei Jahre, das Defizit muss also abgebaut werden.
		var rescue := 0.0
		if not excluded and struct_deficit <= RESCUE_MAX_DEFICIT and int(f["closed_months"]) <= RESCUE_MONTHS:
			rescue = RESCUE_PCT * (1.0 - float(f["closed_months"]) / RESCUE_MONTHS)
			if not bool(f.get("rescue", false)):
				f["rescue"] = true
				_event(state, c, "Hilfsprogramm für %s: Internationale Geldgeber leihen dem Staat drei Jahre lang Geld. Bedingung: Das Defizit muss Jahr für Jahr sinken." % c.name, 2)
		f["rescue_pct"] = rescue
		allowed += rescue
		var gap := maxf(0.0, struct_deficit - allowed)
		if c.currency != "EUR":
			monetized = minf(gap, MAX_MONETIZE)
			gap -= monetized
		var noninterest := (c.total_spending - float(c.spending.get("interest", 0.0)) + cut_amount) / c.gdp * 100.0
		cut_target = clampf(gap / maxf(1.0, noninterest), 0.0, MAX_CUT)
		# Staatspleite: Wenn der Staat seine Schulden nicht mehr bedienen kann
		if dm < 0 and int(f["closed_months"]) >= 3 and (cut_target > 0.25 or float(c.spending.get("interest", 0.0)) > 0.35 * c.total_revenue):
			_default(state, c)
	var cut := float(f.get("cut", 0.0))
	cut += (cut_target - cut) * (0.4 if cut_target > cut else 0.1)
	f["cut"] = clampf(cut, 0.0, MAX_CUT)
	f["monetized"] = float(f.get("monetized", 0.0)) + (monetized - float(f.get("monetized", 0.0))) * 0.5

	# 4) Folgen für Wirtschaft und Gesellschaft
	var mods := {}
	var after_default := 0.0
	if dm >= 0:
		after_default = exp(-float(dm) / 24.0)
	mods["tfp"] = -1.5 * after_default
	mods["approval"] = -25.0 * float(f["cut"]) - 10.0 * after_default - (4.0 if float(f.get("rescue_pct", 0.0)) > 0.0 else 0.0)
	mods["strike"] = 0.012 * float(f["cut"])
	mods["confidence"] = -0.25 * after_default - 0.003 * maxf(0.0, 40.0 - float(f["score"]))
	f["mods"] = mods

	var new_rating := rating(c)
	if new_rating != old_rating and state.is_player(c.id):
		var down := _rank(new_rating) > _rank(old_rating)
		state.add_event(c.id, "Ratingagenturen stufen %s auf %s %s." % [c.name, new_rating, "herab" if down else "herauf"],
			2 if down and not investment_grade(c) else (1 if down else 0))
		if down and not investment_grade(c):
			News.finance(state, c, "Ramschstatus für %s" % c.name, "Schwarzer Tag an den Finanzmärkten. Die Ratingagenturen haben %s herabgestuft, auf %s. Im Klartext: Die Staatsanleihen gelten jetzt als Ramsch. Kredite werden für den Staat deutlich teurer, und die Opposition fordert ein Sparprogramm." % [c.name, new_rating])


func _default(state: GameState, c: CountryState) -> void:
	var f := c.finance
	c.debt *= 1.0 - DEFAULT_HAIRCUT
	# Umgeschuldete Anleihen bekommen lange Laufzeiten und niedrige Zinsen
	c.avg_debt_rate = minf(c.avg_debt_rate, 3.0)
	f["default_months"] = 0
	f["score"] = 0.0
	f["penalty"] = 30.0
	c.confidence = maxf(0.5, c.confidence - 0.25)
	c.investment_share *= 0.8
	state.add_event(c.id, "STAATSPLEITE: %s kann seine Schulden nicht mehr bedienen. Die Hälfte der Staatsschulden wird gestrichen, Banken und Sparer verlieren Geld. Für zwei Jahre leiht niemand dem Staat Geld." % c.name, 3)
	News.finance(state, c, "Staatspleite in %s" % c.name, "Wir unterbrechen unser Programm für eine Eilmeldung. %s ist pleite. Die Hälfte der Staatsschulden wird gestrichen, Banken und Sparer verlieren viel Geld. Vor den Filialen bilden sich lange Schlangen. Und: Zwei Jahre lang wird dem Staat niemand mehr Geld leihen." % c.name)


func _event(state: GameState, c: CountryState, text: String, level: int) -> void:
	state.add_event(c.id, text, level)


static func _rank(r: String) -> int:
	if r == "D":
		return 100
	for i in RATINGS.size():
		if RATINGS[i][1] == r:
			return i
	return 50
