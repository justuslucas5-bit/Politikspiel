class_name CountryState
extends RefCounted
## Alle veränderlichen Daten eines Landes. Enthält keine Spiellogik:
## die Systeme in src/sim/ lesen und schreiben diese Werte.
## Geldwerte in Milliarden Euro pro Jahr (Jahresrate des aktuellen Monats),
## Raten in Prozent, Steuersätze als Anteil (0.19 = 19 %).

# --- Stammdaten ---
var id: String = ""
var name: String = ""
var color: Color = Color.GRAY
var currency: String = "EUR"

# --- Bevölkerung (Millionen) ---
var population: float = 0.0
var population_growth: float = 0.0

# --- Gesamtwirtschaft ---
var gdp: float = 0.0               ## nominales BIP
var gdp_real: float = 0.0          ## reales BIP in Preisen von 2025
var potential_real: float = 0.0    ## Produktionspotenzial (real)
var capital: float = 0.0           ## Kapitalstock (real)
var tfp: float = 1.0               ## Produktivität (totale Faktorproduktivität)
var price_level: float = 1.0       ## Preisniveau, 2025 = 1
var growth: float = 0.0            ## reales Wachstum zum Vorjahresmonat in %
var inflation: float = 0.0         ## Preisanstieg zum Vorjahresmonat in %
var underlying_inflation: float = 0.0
var expected_inflation: float = 2.0
var unemployment: float = 0.0
var natural_unemployment: float = 0.0
var confidence: float = 1.0        ## Wirtschaftsvertrauen, 1 = normal
var investment_share: float = 0.21 ## Investitionen als Anteil am BIP
var vat_shock_pending: float = 0.0 ## noch nicht in Preisen angekommene Mehrwertsteueränderung
var demand_adjustment: float = 0.0 ## langsame Selbstkorrektur von Löhnen und Preisen (Anteil am Potenzial)

# --- Zinsen und Schulden ---
var policy_rate: float = 0.0
var bond_yield: float = 0.0
var avg_debt_rate: float = 0.0
var debt: float = 0.0

# --- Nachfrage (nominal) ---
var consumption: float = 0.0
var investment: float = 0.0
var government: float = 0.0
var transfers: float = 0.0
var exports: float = 0.0
var imports: float = 0.0
var wages: float = 0.0
var profits: float = 0.0
var disposable_income: float = 0.0

# --- Staatshaushalt ---
var taxes: Dictionary = {}         ## Steuer-ID -> Satz
var allowances: Dictionary = {}    ## Freibetrag-ID -> Betrag in €
var budget: Dictionary = {}        ## Haushaltsposten-ID -> % des Potenzial-BIP (beschlossen)
var programs: Dictionary = {}      ## Ressort -> {Programm -> Anteil am Ressort}
var prog_mods: Dictionary = {}     ## Wirkungen der Programme (siehe ProgramSystem)
var budget_eff: Dictionary = {}    ## tatsächlich ausgegeben: folgt dem Beschluss über mehrere Monate
var revenue: Dictionary = {}       ## Einnahmequelle -> Mrd. €
var spending: Dictionary = {}      ## Ausgabeposten -> Mrd. €
var total_revenue: float = 0.0
var total_spending: float = 0.0
var deficit: float = 0.0
var stocks: Dictionary = {}        ## verzögerte Wirkung je Haushaltsposten, 1 = Ausgangsniveau
var social: Dictionary = {}        ## Sozialgesetze, Empfänger, Eichung (siehe SocialSystem)
var soc_mods: Dictionary = {}      ## Wirkungen der Sozialgesetze
var finance: Dictionary = {}       ## Bonität, Marktzugang, Zwangskürzungen, Staatspleite (siehe FinanceSystem)

# --- Sektoren und Gesellschaft ---
var sectors: Dictionary = {}       ## Branche -> {va, share, employment, exports, profits, ...} (siehe SectorSystem)
var prices: Dictionary = {}        ## Preisindizes Energie, Lebensmittel, Mieten, Verbraucherpreise (siehe IndicatorSystem)
var shocks: Dictionary = {}        ## Branchen-Schocks durch Ereignisse, Krieg, Sanktionen: Schlüssel -> Stärke (z. B. "automotive" -0.2)
var indicators: Dictionary = {}    ## Kennzahlen für das Dashboard (Arbeitsmarkt, Klima, Wettbewerbsfähigkeit ...)
var groups: Dictionary = {}        ## Gruppen-ID -> {share, satisfaction, income_index}
var approval: float = 50.0
var gini: float = 0.3

# --- Kalibrierung, Verlauf, Warnzustände ---
var calib: Dictionary = {}
var history: Dictionary = {}       ## Kennzahl -> Array von Monatswerten
var recent_real_gdp: Array = []    ## letzte 13 Monate reales BIP
var recent_prices: Array = []      ## letzte 13 Monate Preisniveau
var flags: Dictionary = {}

# --- Politik ---
var politics: Dictionary = {}      ## Parteien, Regierung, Gesetze, Kabinett, Kapital (siehe PoliticsSystem)
var mods: Dictionary = {}          ## Wirkungen von Gesetzen, Ministern und Unruhe auf Wirtschaft und Gruppen

# --- Militär ---
var diplomacy: Dictionary = {}     ## Außenpolitik: Wirkungen ("mods"), Flüchtlinge, Kriegsschäden (DiplomacySystem)
var projects: Dictionary = {}      ## Bauprojekte: Baustellen, fertige Anlagen, Wirkungen (siehe ProjectSystem)
var military: Dictionary = {}      ## Vorlagen, Lager, Produktion, Armeen, Mobilisierung (siehe MilitarySystem)

## Erklärungen für Tooltips: Kennzahl -> Array von [Ursache, Beitrag]. Wird nicht gespeichert.
var explain: Dictionary = {}

const SAVE_FIELDS: PackedStringArray = [
	"id", "name", "currency", "population", "population_growth",
	"gdp", "gdp_real", "potential_real", "capital", "tfp", "price_level", "growth", "inflation",
	"underlying_inflation", "expected_inflation", "unemployment", "natural_unemployment",
	"confidence", "investment_share", "vat_shock_pending", "demand_adjustment",
	"policy_rate", "bond_yield", "avg_debt_rate", "debt",
	"consumption", "investment", "government", "transfers", "exports", "imports", "wages",
	"profits", "disposable_income",
	"taxes", "allowances", "budget", "budget_eff", "programs", "prog_mods", "revenue", "spending", "total_revenue", "total_spending", "deficit", "stocks", "social", "soc_mods", "finance",
	"sectors", "prices", "shocks", "indicators", "groups", "approval", "gini", "calib", "history", "recent_real_gdp", "recent_prices",
	"flags", "politics", "mods", "military", "diplomacy", "projects",
]


func debt_ratio() -> float:
	return debt / gdp if gdp > 0.0 else 0.0


func deficit_pct() -> float:
	return deficit / gdp * 100.0 if gdp > 0.0 else 0.0


func gdp_per_capita() -> float:
	## in Euro pro Kopf
	return gdp / population * 1000.0 if population > 0.0 else 0.0


func output_gap() -> float:
	return gdp_real / potential_real - 1.0 if potential_real > 0.0 else 0.0


## Wirkung aus Politik und Militär (0, wenn nicht gesetzt)
func mod(key: String) -> float:
	return float(mods.get(key, 0.0)) + float(military.get("mods", {}).get(key, 0.0)) + float(prog_mods.get(key, 0.0)) \
		+ float(soc_mods.get(key, 0.0)) + float(finance.get("mods", {}).get(key, 0.0)) \
		+ float(diplomacy.get("mods", {}).get(key, 0.0)) + float(politics.get("fx", {}).get(key, 0.0)) \
		+ float(projects.get("mods", {}).get(key, 0.0))


func push_history(key: String, value: float, max_len: int = 1200) -> void:
	if not history.has(key):
		history[key] = []
	var arr: Array = history[key]
	arr.append(value)
	if arr.size() > max_len:
		arr.pop_front()


func to_dict() -> Dictionary:
	var d := {}
	for field in SAVE_FIELDS:
		var v: Variant = get(field)
		d[field] = v.duplicate(true) if (v is Dictionary or v is Array) else v
	d["color"] = color.to_html(false)
	return d


static func from_dict(d: Dictionary) -> CountryState:
	var c := CountryState.new()
	for field in SAVE_FIELDS:
		if d.has(field):
			var v: Variant = d[field]
			c.set(field, v.duplicate(true) if (v is Dictionary or v is Array) else v)
	c.color = Color.html(String(d.get("color", "808080")))
	return c
