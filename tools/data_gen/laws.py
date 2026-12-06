import json, sys, os
out = sys.argv[1]
G = lambda **kw: kw
laws = []
def law(id, name, cat, axis, levels, default, eff, desc, cost=10):
    n = len(levels)
    for k, v in eff.items():
        if k in ("groups", "issues"):
            for g, arr in v.items(): assert len(arr) == n, (id, k, g)
        else:
            assert len(v) == n, (id, k)
    lv = []
    for i, (lname, pos) in enumerate(levels):
        e = {}
        for k, v in eff.items():
            if k in ("groups", "issues"):
                sub = {g: arr[i] for g, arr in v.items() if arr[i] != 0}
                if sub: e[k] = sub
            elif v[i] != 0:
                e[k] = v[i]
        lv.append({"name": lname, "pos": pos, "effects": e})
    laws.append({"id": id, "name": name, "category": cat, "axis": axis, "cost": cost, "default": default,
                 "desc": desc, "levels": lv})

# ---------------- Arbeit ----------------
law("min_wage", "Mindestlohn", "Arbeit", "econ",
    [("Kein Mindestlohn", 0.8), ("Niedrig", 0.3), ("Mittel", -0.2), ("Hoch", -0.7)], 2,
    {"nat_unemp": [-0.3, 0, 0.4, 1.0], "consume": [-0.8, -0.3, 0, 0.8],
     "groups": {"low_income": [-12, -5, 0, 7], "workers": [-5, -2, 0, 3], "entrepreneurs": [5, 2, 0, -6], "unemployed": [2, 1, 0, -3]}},
    "Gesetzliche Lohnuntergrenze. Höher heißt mehr Kaufkraft für Geringverdiener, aber weniger Einstiegsjobs.")
law("work_hours", "Höchstarbeitszeit", "Arbeit", "econ",
    [("48 Stunden", 0.6), ("40 Stunden", 0.0), ("35 Stunden", -0.5), ("32 Stunden (4-Tage-Woche)", -0.8)], 1,
    {"labor": [2.5, 0, -3.5, -6], "tfp": [-0.03, 0, 0.03, 0.05],
     "groups": {"workers": [-8, 0, 5, 8], "entrepreneurs": [6, 0, -6, -10], "civil_servants": [-4, 0, 3, 5]}},
    "Gesetzliche Wochenarbeitszeit. Weniger Stunden machen Beschäftigte zufriedener, senken aber das Arbeitsangebot.")
law("dismissal", "Kündigungsschutz", "Arbeit", "econ",
    [("Schwach", 0.7), ("Mittel", 0.0), ("Stark", -0.6)], 1,
    {"nat_unemp": [-0.5, 0, 0.6], "invest": [2, 0, -2], "okun": [0.25, 0, -0.25],
     "groups": {"workers": [-7, 0, 5], "entrepreneurs": [6, 0, -5], "unemployed": [2, 0, -2]}},
    "Wie schwer Unternehmen Mitarbeitern kündigen können. Starker Schutz dämpft Entlassungen in Krisen, bremst aber Neueinstellungen.")
law("unions", "Gewerkschaftsrechte", "Arbeit", "econ",
    [("Eingeschränkt", 0.6), ("Normal", 0.0), ("Stark", -0.6)], 1,
    {"inflation": [-0.15, 0, 0.2], "strike": [-0.5, 0, 0.6], "invest": [1, 0, -1],
     "groups": {"workers": [-8, 0, 6], "civil_servants": [-5, 0, 4], "entrepreneurs": [5, 0, -5]}},
    "Streikrecht und Tarifbindung. Starke Gewerkschaften setzen höhere Löhne durch, Streiks werden häufiger.")
law("retirement_age", "Renteneintrittsalter", "Arbeit", "econ",
    [("63 Jahre", -0.6), ("65 Jahre", -0.2), ("67 Jahre", 0.2), ("70 Jahre", 0.7)], 2,
    {"labor": [-4, -2, 0, 3.5], "spend": [1.4, 0.7, 0, -1.2],
     "groups": {"pensioners": [8, 4, 0, -12], "workers": [6, 3, 0, -10], "wealthy": [-2, -1, 0, 3]}},
    "Ab wann es die volle Rente gibt. Ein höheres Alter entlastet die Rentenkasse und erhöht das Arbeitsangebot, ist aber unbeliebt.", 18)
law("short_time", "Kurzarbeitergeld", "Arbeit", "econ",
    [("Nicht vorhanden", 0.5), ("Vorhanden", -0.2)], 1,
    {"okun": [0, -0.35], "spend": [0, 0.05], "groups": {"workers": [-4, 0], "entrepreneurs": [-2, 0]}},
    "Der Staat zahlt Löhne teilweise weiter, wenn Firmen in einer Krise die Arbeitszeit kürzen. Weniger Entlassungen bei Abschwung.")

# ---------------- Soziales ----------------
law("unemployment_benefit", "Arbeitslosengeld", "Soziales", "econ",
    [("Minimal", 0.7), ("Mittel", 0.0), ("Großzügig", -0.6)], 1,
    {"spend": [-0.5, 0, 0.6], "nat_unemp": [-0.5, 0, 0.6], "consume": [-0.4, 0, 0.4],
     "groups": {"unemployed": [-15, 0, 12], "low_income": [-5, 0, 4], "wealthy": [3, 0, -3], "entrepreneurs": [2, 0, -2]}},
    "Höhe und Dauer der Unterstützung bei Arbeitslosigkeit.")
law("basic_income", "Grundeinkommen", "Soziales", "econ",
    [("Nein", 0.3), ("Modellprojekte", -0.2), ("Bedingungslos für alle", -1.0)], 0,
    {"spend": [0, 0.15, 7.0], "labor": [0, 0, -3.5], "consume": [0, 0.1, 4.5],
     "groups": {"low_income": [0, 2, 18], "unemployed": [0, 3, 22], "students": [0, 3, 12], "wealthy": [0, -1, -15],
                "entrepreneurs": [0, -1, -10], "workers": [0, 0, 4]}},
    "Ein Einkommen für alle ohne Bedingungen. Sehr teuer, sehr beliebt bei Ärmeren.", 25)
law("child_benefit", "Kindergeld", "Soziales", "econ",
    [("Niedrig", 0.4), ("Mittel", 0.0), ("Hoch", -0.4)], 1,
    {"spend": [-0.3, 0, 0.4], "consume": [-0.3, 0, 0.4], "pop_growth": [-0.03, 0, 0.04],
     "groups": {"workers": [-3, 0, 3], "low_income": [-5, 0, 5], "farmers": [-2, 0, 2]}},
    "Monatliche Zahlung für Familien mit Kindern.")
law("housing", "Wohnungspolitik", "Soziales", "econ",
    [("Freier Markt", 0.7), ("Sozialer Wohnungsbau", -0.1), ("Mietendeckel", -0.7)], 1,
    {"spend": [-0.1, 0, 0.1], "invest": [1.5, 0, -2.5], "inflation": [0.05, 0, -0.1],
     "groups": {"low_income": [-6, 0, 5], "students": [-5, 0, 7], "wealthy": [4, 0, -7], "pensioners": [-1, 0, 2]}},
    "Wie der Staat in den Wohnungsmarkt eingreift. Ein Mietendeckel hilft Mietern sofort, schreckt aber Investoren ab.")
law("private_pension", "Private Altersvorsorge", "Soziales", "econ",
    [("Keine Förderung", -0.2), ("Staatlich gefördert", 0.3), ("Verpflichtend", 0.5)], 1,
    {"invest": [-1, 0, 2], "consume": [0.3, 0, -0.8], "spend": [-0.1, 0, -0.05],
     "groups": {"workers": [1, 0, -4], "wealthy": [-2, 0, 2], "pensioners": [-1, 0, 1]}},
    "Zusätzliche Vorsorge neben der staatlichen Rente. Pflicht-Sparen erhöht Investitionen, schmälert aber den Konsum.")

# ---------------- Gesundheit ----------------
law("health_system", "Gesundheitssystem", "Gesundheit", "econ",
    [("Überwiegend privat", 0.8), ("Gemischt", 0.1), ("Staatlich für alle", -0.6)], 1,
    {"spend": [-1.5, 0, 1.5], "issues": {"health": [-0.25, 0, 0.15]},
     "groups": {"low_income": [-12, 0, 7], "unemployed": [-8, 0, 5], "wealthy": [5, 0, -4], "pensioners": [-6, 0, 4]}},
    "Wer Behandlungen bezahlt. Ein staatliches System kostet mehr, versorgt aber alle.", 20)
law("care_insurance", "Pflegeversicherung", "Gesundheit", "econ",
    [("Minimal", 0.5), ("Standard", 0.0), ("Ausgebaut", -0.5)], 1,
    {"spend": [-0.4, 0, 0.5], "issues": {"health": [-0.1, 0, 0.1]},
     "groups": {"pensioners": [-9, 0, 7], "workers": [1, 0, -1]}},
    "Absicherung bei Pflegebedürftigkeit im Alter.")
law("cannabis", "Cannabis", "Gesundheit", "social",
    [("Verboten", 0.7), ("Entkriminalisiert", -0.1), ("Legal mit Fachgeschäften", -0.7)], 0,
    {"revenue": [0, 0, 0.05], "spend": [0.02, 0, 0],
     "groups": {"students": [-5, 0, 7], "pensioners": [3, 0, -5], "farmers": [2, 0, -3]}},
    "Umgang mit Cannabis. Legalisierung bringt Steuereinnahmen und spart Polizeiarbeit.")
law("smoking", "Rauchverbot", "Gesundheit", "social",
    [("Keines", 0.5), ("In Gaststätten", 0.0), ("Umfassend", -0.3)], 1,
    {"revenue": [0.02, 0, -0.02], "issues": {"health": [-0.05, 0, 0.05]},
     "groups": {"workers": [2, 0, -2], "farmers": [2, 0, -2], "students": [-1, 0, 1]}},
    "Rauchverbote in öffentlichen Räumen.")

# ---------------- Bildung ----------------
law("tuition", "Studiengebühren", "Bildung", "econ",
    [("Keine", -0.5), ("Moderat", 0.3), ("Hoch", 0.8)], 0,
    {"revenue": [0, 0.08, 0.2], "tfp": [0, -0.02, -0.05],
     "groups": {"students": [0, -10, -20], "wealthy": [0, 1, 2], "low_income": [0, -2, -4]}},
    "Gebühren für das Studium an Hochschulen.")
law("school_system", "Schulsystem", "Bildung", "social",
    [("Gegliedert", 0.5), ("Gemischt", 0.0), ("Gemeinschaftsschule", -0.5)], 1,
    {"tfp": [-0.01, 0, 0.01], "groups": {"wealthy": [3, 0, -3], "low_income": [-2, 0, 3], "students": [-2, 0, 2]}},
    "Ob Kinder früh nach Leistung getrennt werden oder lange gemeinsam lernen.")
law("digital_schools", "Digitale Schulen", "Bildung", "econ",
    [("Wenig Mittel", 0.3), ("Standard", 0.0), ("Digitaloffensive", -0.2)], 1,
    {"spend": [-0.1, 0, 0.3], "tfp": [-0.03, 0, 0.06], "groups": {"students": [-3, 0, 5], "workers": [0, 0, 1]}},
    "Geräte, Netz und Fortbildung für Schulen. Wirkt langfristig auf die Produktivität.")
law("research_credit", "Forschungsförderung", "Bildung", "econ",
    [("Keine", 0.2), ("Standard", 0.0), ("Stark", 0.1)], 1,
    {"revenue": [0.1, 0, -0.25], "tfp": [-0.04, 0, 0.07], "invest": [-1, 0, 2], "groups": {"entrepreneurs": [-3, 0, 5], "students": [-1, 0, 2]}},
    "Steuerliche Förderung von Forschung in Unternehmen.")

# ---------------- Migration ----------------
law("immigration", "Arbeitsmigration", "Migration", "social",
    [("Geschlossen", 0.9), ("Begrenzt", 0.4), ("Gesteuert", -0.1), ("Offen", -0.8)], 2,
    {"labor": [-2.5, -1.2, 0, 2.5], "pop_growth": [-0.3, -0.15, 0, 0.35],
     "groups": {"workers": [3, 1, 0, -4], "entrepreneurs": [-7, -3, 0, 5], "pensioners": [5, 2, 0, -6],
                "students": [-6, -2, 0, 4], "farmers": [-2, 0, 0, 1], "low_income": [3, 1, 0, -3]}},
    "Wie viele ausländische Arbeitskräfte kommen dürfen. Mehr Zuwanderung lindert den Fachkräftemangel.", 15)
law("asylum", "Asylrecht", "Migration", "social",
    [("Restriktiv", 0.8), ("Standard", 0.0), ("Großzügig", -0.7)], 1,
    {"spend": [-0.1, 0, 0.2], "issues": {"security": [0.05, 0, -0.05]},
     "groups": {"pensioners": [5, 0, -5], "workers": [2, 0, -3], "students": [-6, 0, 5], "low_income": [2, 0, -3]}},
    "Aufnahme von Geflüchteten.", 15)
law("citizenship", "Einbürgerung", "Migration", "social",
    [("Nach 10 Jahren", 0.6), ("Nach 8 Jahren", 0.1), ("Nach 5 Jahren", -0.5)], 1,
    {"labor": [-0.3, 0, 0.3], "groups": {"pensioners": [2, 0, -3], "students": [-2, 0, 3]}},
    "Wie schnell Zugewanderte Staatsbürger werden können.")
law("integration", "Integrationskurse", "Migration", "social",
    [("Keine", 0.5), ("Standard", 0.0), ("Umfassend", -0.3)], 1,
    {"spend": [-0.05, 0, 0.12], "labor": [-0.3, 0, 0.3], "nat_unemp": [0.15, 0, -0.15], "issues": {"security": [-0.03, 0, 0.03]}},
    "Sprach- und Berufskurse für Zugewanderte.")

# ---------------- Umwelt und Energie ----------------
law("co2_price", "CO2-Preis", "Umwelt", "econ",
    [("Keiner", 0.6), ("45 € je Tonne", 0.0), ("100 € je Tonne", -0.4), ("200 € je Tonne", -0.8)], 1,
    {"revenue": [-0.4, 0, 0.5, 1.2], "price_level": [-0.4, 0, 0.5, 1.4], "tfp": [0.01, 0, -0.02, -0.05],
     "groups": {"farmers": [5, 0, -5, -12], "low_income": [3, 0, -3, -8], "workers": [2, 0, -2, -5], "students": [-6, 0, 4, 7]}},
    "Preis für den Ausstoß von Treibhausgasen. Bringt Einnahmen und Klimaschutz, verteuert aber Energie.", 15)
law("coal_exit", "Kohleausstieg", "Umwelt", "econ",
    [("Kein Ausstieg", 0.6), ("Bis 2038", 0.0), ("Bis 2030", -0.5)], 1,
    {"spend": [0, 0, 0.2], "price_level": [-0.2, 0, 0.5], "groups": {"workers": [3, 0, -4], "students": [-6, 0, 5]}},
    "Wann die letzten Kohlekraftwerke abgeschaltet werden.")
law("nuclear", "Atomkraft", "Umwelt", "social",
    [("Ausstieg", -0.4), ("Bestand erhalten", 0.1), ("Neue Kraftwerke", 0.5)], 1,
    {"spend": [0, 0, 0.3], "price_level": [0.3, 0, -0.3], "invest": [0, 0, 1],
     "groups": {"students": [4, 0, -6], "entrepreneurs": [-3, 0, 4], "farmers": [1, 0, -2]}},
    "Zukunft der Kernenergie.", 15)
law("renewables", "Ausbau Erneuerbare", "Umwelt", "econ",
    [("Gering", 0.4), ("Mittel", 0.0), ("Stark gefördert", -0.3)], 1,
    {"spend": [-0.2, 0, 0.4], "invest": [-1, 0, 1.5], "tfp": [0, 0, 0.02], "groups": {"students": [-4, 0, 5], "farmers": [0, 0, 2]}},
    "Förderung von Wind- und Solarenergie.")
law("combustion_ban", "Verbrennerverbot", "Umwelt", "social",
    [("Kein Verbot", 0.5), ("Ab 2035", -0.1), ("Ab 2030", -0.6)], 1,
    {"consume": [0.2, 0, -0.6], "groups": {"workers": [3, 0, -5], "students": [-4, 0, 5], "entrepreneurs": [2, 0, -4], "farmers": [2, 0, -4]}},
    "Ab wann keine neuen Benzin- und Dieselautos mehr verkauft werden dürfen.")
law("speed_limit", "Tempolimit", "Umwelt", "social",
    [("Keines", 0.5), ("130 km/h", -0.1), ("120 km/h", -0.4)], 1,
    {"groups": {"students": [-2, 0, 2], "workers": [1, 0, -2], "wealthy": [2, 0, -2]}},
    "Höchstgeschwindigkeit auf Autobahnen.", 6)

# ---------------- Wirtschaft ----------------
law("state_companies", "Staatsunternehmen", "Wirtschaft", "econ",
    [("Weitgehend privatisiert", 0.8), ("Gemischt", 0.0), ("Verstaatlicht", -0.9)], 1,
    {"tfp": [0.05, 0, -0.08], "revenue": [-0.2, 0, 0.4], "spend": [0, 0, 0.3], "invest": [3, 0, -5],
     "groups": {"entrepreneurs": [6, 0, -12], "wealthy": [4, 0, -10], "workers": [-3, 0, 4], "civil_servants": [-6, 0, 6]}},
    "Ob Bahn, Energie und Post in Staatshand sind.", 25)
law("bureaucracy", "Bürokratie", "Wirtschaft", "econ",
    [("Stark reguliert", -0.5), ("Normal", 0.0), ("Dereguliert", 0.6)], 1,
    {"tfp": [-0.05, 0, 0.06], "invest": [-2, 0, 2], "groups": {"civil_servants": [3, 0, -7], "entrepreneurs": [-5, 0, 7], "students": [1, 0, -1]}},
    "Menge an Vorschriften und Genehmigungen für Unternehmen.")
law("subsidies", "Industriesubventionen", "Wirtschaft", "econ",
    [("Keine", 0.6), ("Gezielt", 0.0), ("Umfangreich", -0.3)], 1,
    {"spend": [-0.3, 0, 0.8], "invest": [-1, 0, 2], "tfp": [0.02, 0, -0.02], "groups": {"entrepreneurs": [-4, 0, 5], "workers": [-2, 0, 3]}},
    "Staatliche Zuschüsse an Industrie und Mittelstand.")
law("trade", "Handelspolitik", "Wirtschaft", "econ",
    [("Schutzzölle", -0.2), ("Normal", 0.2), ("Freihandel", 0.7)], 1,
    {"trade": [-5, 0, 3], "price_level": [0.6, 0, -0.2], "tfp": [-0.05, 0, 0.03],
     "groups": {"farmers": [6, 0, -6], "workers": [3, 0, -2], "entrepreneurs": [-5, 0, 4], "wealthy": [-2, 0, 2]}},
    "Zölle und Handelsabkommen. Freihandel steigert Exporte, setzt aber Landwirte unter Druck.", 15)
law("banking", "Bankenregulierung", "Wirtschaft", "econ",
    [("Locker", 0.7), ("Normal", 0.0), ("Streng", -0.5)], 1,
    {"invest": [2, 0, -1.5], "risk": [0.15, 0, -0.1], "groups": {"wealthy": [3, 0, -3], "low_income": [-1, 0, 1]}},
    "Eigenkapitalregeln und Aufsicht über Banken. Locker heißt mehr Kredite, aber höheres Krisenrisiko.")
law("wealth_tax", "Vermögensteuer", "Wirtschaft", "econ",
    [("Keine", 0.5), ("1 % ab 2 Mio. €", -0.4), ("2 % ab 1 Mio. €", -0.8)], 0,
    {"revenue": [0, 0.5, 0.9], "invest": [0, -1.5, -3.5],
     "groups": {"wealthy": [0, -14, -24], "entrepreneurs": [0, -5, -9], "low_income": [0, 4, 6], "workers": [0, 2, 3], "unemployed": [0, 2, 3]}},
    "Jährliche Steuer auf große Vermögen.", 20)
law("inheritance_tax", "Erbschaftsteuer", "Wirtschaft", "econ",
    [("Niedrig", 0.5), ("Mittel", 0.0), ("Hoch", -0.6)], 1,
    {"revenue": [-0.15, 0, 0.25], "invest": [0.3, 0, -0.4], "groups": {"wealthy": [6, 0, -9], "farmers": [3, 0, -4], "low_income": [-1, 0, 2]}},
    "Steuer auf Erbschaften und Schenkungen.")
law("transaction_tax", "Finanztransaktionssteuer", "Wirtschaft", "econ",
    [("Nein", 0.3), ("Ja", -0.5)], 0,
    {"revenue": [0, 0.12], "invest": [0, -0.6], "groups": {"wealthy": [0, -5], "students": [0, 2]}},
    "Kleine Steuer auf jeden Aktien- und Devisenhandel.")
law("debt_brake", "Schuldenbremse", "Wirtschaft", "econ",
    [("Keine", -0.6), ("Locker", 0.0), ("Streng", 0.6)], 1,
    {"risk": [0.35, 0, -0.25], "confidence": [-0.01, 0, 0.01], "groups": {"wealthy": [-3, 0, 3], "entrepreneurs": [-2, 0, 2], "students": [1, 0, -2]}},
    "Gesetzliche Grenze für neue Schulden. Anleger vertrauen einem Land mit strenger Regel mehr.", 20)

# ---------------- Sicherheit ----------------
law("surveillance", "Videoüberwachung", "Sicherheit", "social",
    [("Gering", -0.5), ("Mittel", 0.1), ("Umfassend", 0.7)], 1,
    {"spend": [0, 0, 0.05], "issues": {"security": [-0.1, 0, 0.12]},
     "groups": {"students": [4, 0, -7], "pensioners": [-3, 0, 4], "wealthy": [-1, 0, 1]}},
    "Kameras an öffentlichen Plätzen.")
law("police_powers", "Polizeibefugnisse", "Sicherheit", "social",
    [("Eingeschränkt", -0.6), ("Normal", 0.0), ("Erweitert", 0.7)], 1,
    {"issues": {"security": [-0.15, 0, 0.12]}, "unrest": [3, 0, -3],
     "groups": {"students": [5, 0, -7], "pensioners": [-4, 0, 4], "civil_servants": [-2, 0, 2]}},
    "Was die Polizei darf, zum Beispiel bei Durchsuchungen und Versammlungen.")
law("conscription", "Wehrpflicht", "Sicherheit", "social",
    [("Keine", -0.3), ("Freiwilliger Dienst", 0.0), ("Allgemeine Wehrpflicht", 0.6)], 1,
    {"spend": [-0.05, 0, 0.3], "labor": [0, 0, -0.5], "issues": {"security": [-0.03, 0, 0.05]},
     "groups": {"students": [3, 0, -12], "pensioners": [-2, 0, 4], "workers": [0, 0, -2]}},
    "Ob junge Menschen Wehrdienst leisten müssen.", 15)
law("gun_law", "Waffenrecht", "Sicherheit", "social",
    [("Streng", -0.3), ("Normal", 0.1), ("Locker", 0.7)], 0,
    {"issues": {"security": [0.05, 0, -0.12]}, "groups": {"farmers": [-3, 0, 4], "students": [2, 0, -4], "pensioners": [1, 0, -3]}},
    "Wer Schusswaffen besitzen darf.")

# ---------------- Staat und Gesellschaft ----------------
law("referendums", "Volksabstimmungen", "Staat", "social",
    [("Keine", 0.2), ("Kommunal", 0.0), ("Landesweit", -0.1)], 1,
    {"approval": [-1.5, 0, 2], "capital": [0.15, 0, -0.25]},
    "Ob die Bürger direkt über Gesetze abstimmen. Macht das Regieren schwerer, aber die Regierung beliebter.")
law("press_freedom", "Medienaufsicht", "Staat", "social",
    [("Staatlich gelenkt", 0.9), ("Unabhängig", 0.0), ("Stark geschützt", -0.3)], 1,
    {"capital": [0.3, 0, -0.05], "scandal": [-0.5, 0, 0.15], "unrest": [6, 0, -1],
     "groups": {"students": [-12, 0, 3], "wealthy": [-3, 0, 1], "workers": [-3, 0, 0], "civil_servants": [-3, 0, 1]}},
    "Wie frei Presse und Rundfunk berichten. Gelenkte Medien verdecken Skandale, empören aber viele.", 25)
law("civil_service", "Beamtentum", "Staat", "econ",
    [("Abgeschafft", 0.6), ("Begrenzt", 0.1), ("Umfassend", -0.3)], 2,
    {"spend": [-0.5, -0.2, 0], "tfp": [0.02, 0.01, 0], "groups": {"civil_servants": [-18, -6, 0], "entrepreneurs": [2, 1, 0]}},
    "Ob Staatsbedienstete verbeamtet sind (Unkündbarkeit, Pensionen).", 18)
law("same_sex_marriage", "Gleichgeschlechtliche Ehe", "Staat", "social",
    [("Nicht erlaubt", 0.8), ("Eingetragene Partnerschaft", 0.2), ("Ehe für alle", -0.6)], 2,
    {"groups": {"students": [-6, -2, 3], "pensioners": [3, 1, -2], "farmers": [2, 1, -2]}},
    "Ob gleichgeschlechtliche Paare heiraten dürfen.")
law("abortion", "Schwangerschaftsabbruch", "Staat", "social",
    [("Verboten", 0.9), ("Eingeschränkt", 0.2), ("Liberal", -0.6)], 1,
    {"groups": {"students": [-8, 0, 4], "pensioners": [3, 0, -2], "farmers": [3, 0, -2]}},
    "Rechtliche Regeln zum Schwangerschaftsabbruch.", 15)
law("federalism", "Föderalismus", "Staat", "social",
    [("Zentralstaat", 0.3), ("Gemischt", 0.0), ("Stark föderal", -0.1)], 1,
    {"spend": [-0.2, 0, 0.3], "tfp": [0.01, 0, -0.01], "approval": [-0.5, 0, 0.5]},
    "Wie viel die Regionen selbst entscheiden.")

json.dump({"_info": "Gesetze. Jede Stufe hat eine Position (pos) auf der Achse econ oder social und Wirkungen. "
  "Wirkungen zählen immer relativ zur Startstufe des Landes, damit der Spielstart den echten Zahlen entspricht. "
  "Schlüssel: nat_unemp (Prozentpunkte strukturelle Arbeitslosigkeit), tfp (Prozentpunkte Produktivitätswachstum pro Jahr), "
  "invest/consume/labor/trade (% Änderung), inflation (Prozentpunkte), price_level (% einmalig), spend/revenue (% des BIP), "
  "risk (Prozentpunkte Anleihezins), confidence, okun (Anteil), pop_growth (Prozentpunkte), strike/unrest/scandal/capital (Faktoren), "
  "approval (Punkte), groups (Zufriedenheitspunkte je Gruppe), issues (Themenbewertung).",
  "laws": laws}, open(os.path.join(out, "laws.json"), "w"), ensure_ascii=False, indent=1)
print(len(laws), "Gesetze")
