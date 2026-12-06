class_name SimpleAI
extends RefCounted
## Einfache Regel-KI für Meilenstein 1: Computerländer reagieren auf Defizite und Krisen.
## Sie nutzt dieselben Befehle wie der Spieler. Ab Phase 5 wird sie durch eine
## Nutzen-KI mit Länderpersönlichkeiten ersetzt.

var defs: Definitions


func _init(p_defs: Definitions) -> void:
	defs = p_defs


## Liefert die Befehle, die die KI in diesem Monat geben will.
func monthly(state: GameState) -> Array[Command]:
	var cmds: Array[Command] = []
	# Nur jedes Quartal entscheiden, wie echte Regierungen
	if state.date.month % 3 != 1:
		return cmds
	for id in state.country_ids:
		if state.is_player(id):
			continue
		_decide(state.country(id), cmds)
	return cmds


func _decide(c: CountryState, cmds: Array[Command]) -> void:
	var deficit := c.deficit_pct()
	var recession := c.growth < -0.5
	var fiscal_room := deficit < 5.0 and c.debt_ratio() < 1.2
	if recession and fiscal_room:
		# Konjunkturprogramm: Infrastruktur rauf
		var infra: float = c.budget["infrastructure"]
		var max_infra := float(defs.budget_index["infrastructure"]["max_pct"])
		if infra < float(c.calib["base_budget"]["infrastructure"]) * 1.4:
			cmds.append(SetBudgetCommand.new(c.id, "infrastructure", minf(max_infra, infra + 0.2)))
	elif (deficit > 4.0 or (deficit > 2.5 and c.debt_ratio() > 1.0)) and c.growth > -1.5:
		# Sparen: abwechselnd Verwaltung kürzen und Einkommensteuer erhöhen
		if int(c.flags.get("ai_austerity", 0)) % 2 == 0:
			var adm: float = c.budget["administration"]
			cmds.append(SetBudgetCommand.new(c.id, "administration", maxf(adm * 0.97, adm - 0.15)))
		else:
			var t: float = c.taxes["income"]
			var limit: float = float(c.calib["base_taxes"]["income"]) + 0.05
			if t < limit:
				cmds.append(SetTaxCommand.new(c.id, "income", minf(limit, t + 0.005)))
			else:
				var pen: float = c.budget["pensions"]
				cmds.append(SetBudgetCommand.new(c.id, "pensions", pen - 0.1))
		c.flags["ai_austerity"] = int(c.flags.get("ai_austerity", 0)) + 1
	elif deficit < -0.5 or (deficit < 1.5 and c.debt_ratio() < 0.6):
		# Überschuss: Steuern senken oder Verwaltung wieder aufstocken
		var adm: float = c.budget["administration"]
		var adm0: float = c.calib["base_budget"]["administration"]
		if adm < adm0 - 0.05:
			cmds.append(SetBudgetCommand.new(c.id, "administration", minf(adm0, adm + 0.15)))
		else:
			var t: float = c.taxes["income"]
			cmds.append(SetTaxCommand.new(c.id, "income", maxf(0.05, t - 0.005)))
	elif deficit < 1.0 and c.unemployment > c.natural_unemployment + 1.0:
		var t: float = c.taxes["income"]
		cmds.append(SetTaxCommand.new(c.id, "income", maxf(0.05, t - 0.005)))
	else:
		# Konjunkturprogramm zurückfahren, wenn es wieder läuft
		var infra: float = c.budget["infrastructure"]
		var base: float = c.calib["base_budget"]["infrastructure"]
		if infra > base + 0.05 and c.growth > 1.0:
			cmds.append(SetBudgetCommand.new(c.id, "infrastructure", maxf(base, infra - 0.1)))
