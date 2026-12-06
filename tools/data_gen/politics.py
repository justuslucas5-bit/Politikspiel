import json, os, sys
out = sys.argv[1]

families = {
 "left":        {"name": "Linke",              "econ": -0.8,  "social": -0.5, "color": "b5123b"},
 "left_pop":    {"name": "Linkskonservative",  "econ": -0.55, "social": 0.4,  "color": "8e44ad"},
 "green":       {"name": "Grüne",              "econ": -0.45, "social": -0.8, "color": "3fa34d"},
 "socdem":      {"name": "Sozialdemokraten",   "econ": -0.45, "social": -0.2, "color": "e3342f"},
 "centre":      {"name": "Zentrum",            "econ": 0.15,  "social": -0.1, "color": "f08c00"},
 "liberal":     {"name": "Liberale",           "econ": 0.6,   "social": -0.35,"color": "f5d000"},
 "christdem":   {"name": "Christdemokraten",   "econ": 0.3,   "social": 0.35, "color": "8ea3b8"},
 "conservative":{"name": "Konservative",       "econ": 0.5,   "social": 0.5,  "color": "2f6fd6"},
 "right_pop":   {"name": "Rechtspopulisten",   "econ": 0.15,  "social": 0.85, "color": "3bb3e0"},
 "agrarian":    {"name": "Bauernpartei",       "econ": 0.2,   "social": 0.55, "color": "2e8b57"},
 "regional":    {"name": "Regionalparteien",   "econ": -0.1,  "social": 0.0,  "color": "c0a060"},
}

govtypes = {
 "parliamentary": {"name": "Parlamentarische Demokratie", "capital_rate": 1.0, "decree": False, "early_election": True,
   "desc": "Die Regierung braucht eine Mehrheit im Parlament. Koalitionen sind die Regel."},
 "semi_presidential": {"name": "Semipräsidentielles System", "capital_rate": 1.1, "decree": True, "early_election": True,
   "desc": "Ein starker Präsident ernennt die Regierung. Gesetze können notfalls ohne Abstimmung durchgesetzt werden, das kostet aber Zustimmung."},
 "westminster": {"name": "Westminster-System", "capital_rate": 1.2, "decree": False, "early_election": True,
   "desc": "Mehrheitswahlrecht: Die stärkste Partei bekommt meist eine klare Mehrheit und regiert allein."},
 "konkordanz": {"name": "Konkordanzdemokratie", "capital_rate": 0.8, "decree": False, "early_election": False,
   "desc": "Alle großen Parteien regieren gemeinsam. Wahlen ändern die Regierung kaum, Reformen brauchen Geduld."},
}

# Länder: Regierungsform, Wahlsystem, Laufzeit, nächste Wahl, Parteien
# Partei: id, Familie, Name (optional), Sitze, Umfrage Jan. 2025 (%), optional econ/social
C = {}
C["DEU"] = dict(gov_type="parliamentary", system="proportional", threshold=5.0, term=4, next_election=[2025, 2],
  lang="de", seats_total=736, parties=[
   ["SD","socdem",None,206,16],["CD","christdem","Christliche Union",197,31],["GR","green",None,118,13],
   ["LIB","liberal",None,92,4],["RP","right_pop",None,83,20],["LI","left",None,39,4],["LK","left_pop",None,0,5],
   ["REG","regional","Regionale Minderheit",1,1]],
  government=["SD","GR"], pm="SD", isolated=["RP"])
C["FRA"] = dict(gov_type="semi_presidential", system="majoritarian", seat_power=1.6, term=5, next_election=[2029, 6],
  lang="fr", seats_total=577, parties=[
   ["LI","left","Unbeugsame Linke",72,11],["SD","socdem",None,66,9],["GR","green",None,38,6],
   ["Z","centre","Republikanische Mitte",163,19],["KON","conservative","Republikaner",47,10],
   ["RP","right_pop","Nationale Sammlung",142,33],["REG","regional","Sonstige",49,12]],
  government=["Z","KON"], pm="Z", isolated=["RP"])
C["GBR"] = dict(gov_type="westminster", system="majoritarian", seat_power=2.2, term=5, next_election=[2029, 7],
  lang="en", seats_total=650, parties=[
   ["SD","socdem","Arbeiterpartei",411,27],["KON","conservative",None,121,23],["LIB","liberal","Liberaldemokraten",72,13,-0.1,-0.4],
   ["RP","right_pop","Reformpartei",5,24],["GR","green",None,4,9],["REG","regional","Schottische Nationalisten",19,4,-0.3,-0.2],
   ["NI","regional","Nordirische Parteien",18,1.5]],
  government=["SD"], pm="SD", isolated=[])
C["ITA"] = dict(gov_type="parliamentary", system="proportional", threshold=3.0, term=5, next_election=[2027, 9],
  lang="it", seats_total=400, parties=[
   ["NK","right_pop","Nationalkonservative",119,30,0.3,0.75],["SD","socdem","Demokratische Partei",69,23],
   ["BEW","left_pop","Bürgerbewegung",52,11.5,-0.3,0.0],["RP","right_pop","Nordliga",66,8.5],
   ["KON","christdem","Forza-Liberalkonservative",45,9,0.55,0.3],["Z","centre","Dritter Pol",21,5],
   ["GR","green","Grün-Linke Allianz",12,6.5,-0.6,-0.7],["REG","regional",None,16,2]],
  government=["NK","RP","KON"], pm="NK", isolated=[])
C["ESP"] = dict(gov_type="parliamentary", system="proportional", threshold=3.0, term=4, next_election=[2027, 7],
  lang="es", seats_total=350, parties=[
   ["KON","conservative","Volkspartei",137,34],["SD","socdem",None,121,29],["RP","right_pop",None,33,14],
   ["LI","left","Linksbündnis",31,11],["REG","regional","Regionalparteien",28,7]],
  government=["SD","LI"], pm="SD", support=["REG"], isolated=[])
C["POL"] = dict(gov_type="parliamentary", system="proportional", threshold=5.0, term=4, next_election=[2027, 10],
  lang="pl", seats_total=460, parties=[
   ["NK","right_pop","Recht und Gerechtigkeit",194,29,-0.2,0.8],["BK","liberal","Bürgerkoalition",157,31,0.35,-0.2],
   ["DW","christdem","Dritter Weg",65,10],["SD","socdem","Linke",26,7],["RP","right_pop","Konföderation",18,14,0.7,0.8],
   ["LI","left","Gemeinsam",0,3]],
  government=["BK","DW","SD"], pm="BK", isolated=[])
C["NLD"] = dict(gov_type="parliamentary", system="proportional", threshold=0.67, term=4, next_election=[2028, 3],
  lang="nl", seats_total=150, parties=[
   ["RP","right_pop","Freiheitspartei",37,24],["GL","socdem","Grün-Links",25,16,-0.5,-0.6],["LIB","liberal","Volkspartei für Freiheit",24,15],
   ["NSC","christdem","Neuer Sozialvertrag",20,4],["D","liberal","Demokraten",9,6,0.2,-0.7],["BB","agrarian","Bürger-Bauern-Bewegung",7,4],
   ["CD","christdem",None,5,11],["LI","left","Sozialisten",5,5],["SO","regional","Sonstige",18,15]],
  government=["RP","LIB","NSC","BB"], pm="RP", isolated=[])
C["BEL"] = dict(gov_type="parliamentary", system="proportional", threshold=5.0, term=5, next_election=[2029, 6],
  lang="nl", seats_total=150, parties=[
   ["FN","conservative","Flämische Nationalisten",24,17,0.55,0.45],["VI","right_pop","Flämischer Block",20,14],
   ["MR","liberal","Reformbewegung",20,10],["PS","socdem","Sozialisten (frz.)",16,8],["AP","left","Arbeiterpartei",15,10],
   ["EN","centre","Die Engagierten",14,7],["VO","socdem","Sozialdemokraten (fläm.)",13,8],["CD","christdem",None,11,8],
   ["VL","liberal","Liberale (fläm.)",7,5],["GR","green",None,9,7],["SO","regional","Sonstige",1,6]],
  government=["FN","MR","EN","VO","CD"], pm="FN", isolated=["VI"])
C["CHE"] = dict(gov_type="konkordanz", system="proportional", threshold=0.0, term=4, next_election=[2027, 10],
  lang="de", seats_total=200, parties=[
   ["VP","right_pop","Volkspartei",62,29,0.5,0.75],["SD","socdem",None,41,18],["LIB","liberal","Freisinnige",28,14],
   ["MI","christdem","Die Mitte",29,14],["GR","green",None,23,9],["GLP","liberal","Grünliberale",10,7,0.3,-0.6],["SO","regional","Sonstige",7,9]],
  government=["VP","SD","LIB","MI"], pm="VP", isolated=[])
C["AUT"] = dict(gov_type="parliamentary", system="proportional", threshold=4.0, term=5, next_election=[2029, 9],
  lang="de", seats_total=183, parties=[
   ["RP","right_pop","Freiheitliche",57,35],["VP","christdem","Volkspartei",51,21],["SD","socdem",None,41,19],
   ["NEO","liberal","Neue Liberale",18,9],["GR","green",None,16,9],["SO","regional","Sonstige",0,7]],
  government=["VP","SD","NEO"], pm="VP", isolated=["RP"])
C["CZE"] = dict(gov_type="parliamentary", system="proportional", threshold=5.0, term=4, next_election=[2025, 10],
  lang="cs", seats_total=200, parties=[
   ["ANO","centre","Bewegung der Unzufriedenen",72,34,0.0,0.45],["KON","conservative","Bürgerbündnis",71,20],
   ["BM","centre","Bürgermeister",33,10],["PI","liberal","Piraten",4,8,-0.1,-0.6],["RP","right_pop","Freiheit und direkte Demokratie",20,7],
   ["LI","left_pop","Genug!",0,5],["MO","right_pop","Autofahrer",0,4,0.6,0.5],["SO","regional","Sonstige",0,12]],
  government=["KON","BM"], pm="KON", isolated=[])
C["DNK"] = dict(gov_type="parliamentary", system="proportional", threshold=2.0, term=4, next_election=[2026, 10],
  lang="da", seats_total=179, parties=[
   ["SD","socdem",None,50,20],["LIB","liberal","Venstre",23,10,0.5,0.15],["MO","centre","Moderate",16,6],
   ["SF","green","Sozialistische Volkspartei",15,15,-0.55,-0.6],["DD","right_pop","Dänemarkdemokraten",14,9],
   ["LA","liberal","Liberale Allianz",14,11,0.85,-0.2],["KON","conservative",None,10,6],["LI","left","Einheitsliste",9,7],
   ["DF","right_pop","Volkspartei",5,6],["RV","liberal","Radikale",7,5,0.2,-0.7],["SO","regional","Sonstige",16,5]],
  government=["SD","LIB","MO"], pm="SD", isolated=[])

names = {
 "de": (["Anna","Thomas","Julia","Michael","Katrin","Stefan","Sabine","Markus","Claudia","Jan","Lena","Tobias"],
        ["Becker","Hofmann","Wagner","Schulz","Krüger","Lehmann","Brandt","Vogel","Keller","Roth","Seidel","Arnold"]),
 "fr": (["Claire","Julien","Sophie","Nicolas","Camille","Antoine","Élise","Mathieu","Hélène","Olivier","Léa","Pierre"],
        ["Lefèvre","Moreau","Girard","Roux","Fournier","Mercier","Blanchard","Faure","Chevalier","Garnier","Rousseau","Perrin"]),
 "en": (["Emma","James","Sarah","Daniel","Helen","Richard","Laura","Oliver","Grace","Thomas","Amelia","Edward"],
        ["Clarke","Turner","Hughes","Wright","Morgan","Bennett","Fletcher","Harris","Lawson","Pearce","Ellis","Gardner"]),
 "it": (["Giulia","Marco","Francesca","Luca","Chiara","Andrea","Elena","Matteo","Sara","Paolo","Valentina","Davide"],
        ["Ricci","Marino","Greco","Bruno","Galli","Conti","Mancini","Lombardi","Moretti","Fontana","Barbieri","Rinaldi"]),
 "es": (["Lucía","Javier","Carmen","Pablo","Marta","Alejandro","Elena","Diego","Laura","Sergio","Isabel","Raúl"],
        ["García","Navarro","Torres","Romero","Ortega","Delgado","Castro","Vargas","Molina","Herrera","Iglesias","Medina"]),
 "pl": (["Anna","Piotr","Katarzyna","Tomasz","Magdalena","Paweł","Agnieszka","Marcin","Joanna","Krzysztof","Ewa","Michał"],
        ["Nowak","Wiśniewski","Kowalczyk","Kamiński","Zieliński","Szymański","Woźniak","Dąbrowski","Kozłowski","Jankowski","Mazur","Krawczyk"]),
 "nl": (["Sanne","Pieter","Femke","Joost","Marieke","Bram","Lotte","Ruben","Eva","Thijs","Iris","Daan"],
        ["de Vries","Jansen","Bakker","Visser","Smit","Meijer","Mulder","de Graaf","Bos","Vos","Peeters","Maes"]),
 "cs": (["Petra","Jan","Lucie","Tomáš","Eva","Martin","Tereza","Jakub","Hana","Ondřej","Klára","Pavel"],
        ["Novák","Svoboda","Dvořák","Černý","Procházka","Kučera","Veselý","Horák","Němec","Marek","Pokorný","Král"]),
 "da": (["Mette","Lars","Sofie","Anders","Camilla","Mads","Ida","Rasmus","Line","Henrik","Freja","Jesper"],
        ["Nielsen","Jensen","Hansen","Pedersen","Andersen","Christensen","Larsen","Sørensen","Rasmussen","Jørgensen","Madsen","Kristensen"]),
}

for cid, c in C.items():
  ps = []
  for p in c["parties"]:
    fam = families[p[1]]
    d = {"id": p[0], "family": p[1], "name": p[2] or fam["name"], "seats": p[3], "poll": p[4],
         "econ": p[5] if len(p) > 5 else fam["econ"], "social": p[6] if len(p) > 6 else fam["social"],
         "color": fam["color"], "fragmented": (p[2] == "Sonstige")}
    ps.append(d)
  # Farben gleicher Familie leicht abwandeln
  seen = {}
  for d in ps:
    n = seen.get(d["family"], 0)
    if n:
      r, g, b = (int(d["color"][i:i+2], 16) for i in (0, 2, 4))
      f = 0.72 if n == 1 else 1.25
      d["color"] = "%02x%02x%02x" % tuple(max(0, min(255, int(v * f))) for v in (r, g, b))
    seen[d["family"]] = n + 1
  assert sum(d["seats"] for d in ps) == c["seats_total"], (cid, sum(d["seats"] for d in ps))
  doc = {"id": cid, "government_type": c["gov_type"], "electoral_system": c["system"], "threshold": c.get("threshold", 0.0),
         "seat_power": c.get("seat_power", 1.0), "term_years": c["term"], "next_election": c["next_election"],
         "names": c["lang"], "parties": ps, "government": c["government"], "head_party": c["pm"],
         "support": c.get("support", []), "isolated": c.get("isolated", []), "laws": {}}
  path = os.path.join(out, "countries", cid + ".json")
  if os.path.exists(path):  # vorhandene Gesetzes-Startwerte behalten
    doc["laws"] = json.load(open(path)).get("laws", {})
  json.dump(doc, open(path, "w"), ensure_ascii=False, indent=1)

json.dump({"_info": "Parteifamilien. econ: -1 links bis +1 marktliberal, social: -1 progressiv bis +1 konservativ.",
  "families": families}, open(os.path.join(out, "families.json"), "w"), ensure_ascii=False, indent=1)
json.dump({"_info": "Regierungsformen. capital_rate: wie schnell politisches Kapital wächst.", "types": govtypes},
  open(os.path.join(out, "government_types.json"), "w"), ensure_ascii=False, indent=1)
json.dump({"_info": "Namen für Minister je Sprache.", "names": {k: {"first": v[0], "last": v[1]} for k, v in names.items()}},
  open(os.path.join(out, "names.json"), "w"), ensure_ascii=False, indent=1)
print("ok")
