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
		_decide(state, state.country(id), cmds)
	return cmds


func _decide(state: GameState, c: CountryState, cmds: Array[Command]) -> void:
	var deficit := c.deficit_pct()
	var recession := c.growth < -0.5
	var fiscal_room := deficit < 5.0 and c.debt_ratio() < 1.2
	if recession and fiscal_room:
		# Konjunkturprogramm: Infrastruktur rauf
		var infra: float = c.budget["infrastructure"]
		var max_infra := float(defs.budget_index["infrastructure"]["max_pct"])
		if infra < float(c.calib["base_budget"]["infrastructure"]) * 1.4:
			cmds.append(SetBudgetCommand.new(c.id, "infrastructure", minf(max_infra, infra + 0.2)))
	elif (deficit > 3.5 or (deficit > 2.5 and c.debt_ratio() > 0.9)) and c.growth > -1.5:
		# Sparen: der Reihe nach verschiedene Maßnahmen versuchen. Was die Koalition blockiert oder
		# gerade erst geändert wurde, wird übersprungen.
		var options: Array[Command] = []
		var adm: float = c.budget["administration"]
		options.append(SetBudgetCommand.new(c.id, "administration", maxf(adm * 0.97, adm - 0.15)))
		var t: float = c.taxes["income"]
		if t < float(c.calib["base_taxes"]["income"]) + 0.05:
			options.append(SetTaxCommand.new(c.id, "income", t + 0.005))
		var vat: float = c.taxes["vat"]
		if vat < float(c.calib["base_taxes"]["vat"]) + 0.03:
			options.append(SetTaxCommand.new(c.id, "vat", vat + 0.005))
		var prop: float = c.taxes.get("property", 0.0)
		if prop < float(c.calib["base_taxes"].get("property", 0.0)) + 0.002:
			options.append(SetTaxCommand.new(c.id, "property", prop + 0.0005))
		var infra_b: float = c.budget["infrastructure"]
		if infra_b > float(c.calib["base_budget"]["infrastructure"]) * 0.85:
			options.append(SetBudgetCommand.new(c.id, "infrastructure", infra_b - 0.05))
		var law: Dictionary = c.social.get("law", {})
		if not law.is_empty():
			# Rentenreform: Rentenalter schrittweise anheben, dann das Rentenniveau senken
			if float(law["retirement_age"]) < 68.0:
				options.append(SetSocialCommand.new(c.id, "retirement_age", float(law["retirement_age"]) + 0.5))
			if float(law["pension_level"]) > float(c.social["base"]["pension_level"]) - 8.0:
				options.append(SetSocialCommand.new(c.id, "pension_level", float(law["pension_level"]) - 1.0))
			if int(law["basic_rules"]) < 2:
				options.append(SetSocialCommand.new(c.id, "basic_rules", float(law["basic_rules"]) + 1.0))
		var def_b: float = c.budget["defense"]
		if def_b > 1.5 and state.enemies_of(c.id).is_empty():
			options.append(SetBudgetCommand.new(c.id, "defense", def_b - 0.1))
		var n := options.size()
		var start := int(c.flags.get("ai_austerity", 0))
		for i in n:
			var cmd: Command = options[(start + i) % n]
			if cmd.validate(state, defs) == "":
				cmds.append(cmd)
				break
		c.flags["ai_austerity"] = start + 1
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
