import json, sys
S = {
"DEU": dict(cannabis=1, nuclear=0, speed_limit=0, same_sex_marriage=2, federalism=2, debt_brake=2, school_system=0, gun_law=0),
"FRA": dict(work_hours=2, dismissal=2, retirement_age=1, health_system=2, nuclear=2, coal_exit=2, school_system=2, federalism=0,
            transaction_tax=1, abortion=2, gun_law=0, debt_brake=0),
"GBR": dict(dismissal=0, unions=0, retirement_age=1, health_system=2, tuition=2, school_system=2, coal_exit=2, nuclear=2, speed_limit=2,
            conscription=0, gun_law=0, state_companies=0, civil_service=1, abortion=2, surveillance=2, short_time=0, debt_brake=1),
"ITA": dict(min_wage=0, health_system=2, tuition=1, nuclear=0, speed_limit=1, conscription=0, gun_law=0, same_sex_marriage=1,
            referendums=2, civil_service=1, immigration=1, asylum=0, debt_brake=1),
"ESP": dict(health_system=2, tuition=1, cannabis=1, nuclear=0, coal_exit=2, speed_limit=2, conscription=0, gun_law=0, abortion=2,
            federalism=2, referendums=0, debt_brake=1),
"POL": dict(retirement_age=0, health_system=2, nuclear=2, coal_exit=0, conscription=1, gun_law=0, same_sex_marriage=0, abortion=0,
            federalism=0, debt_brake=2, immigration=1, asylum=0, civil_service=1, speed_limit=0),
"NLD": dict(min_wage=3, health_system=1, tuition=1, cannabis=1, nuclear=2, coal_exit=1, speed_limit=2, conscription=0, gun_law=0,
            abortion=2, federalism=0, referendums=0, immigration=1, civil_service=0),
"BEL": dict(unions=2, retirement_age=1, tuition=0, nuclear=1, coal_exit=2, speed_limit=2, conscription=0, gun_law=0, abortion=2,
            federalism=2, referendums=0, debt_brake=0),
"CHE": dict(min_wage=0, dismissal=0, unions=0, retirement_age=1, tuition=1, nuclear=1, coal_exit=2, speed_limit=2, conscription=2,
            gun_law=2, abortion=2, federalism=2, referendums=2, debt_brake=2, civil_service=0, state_companies=1, health_system=1),
"AUT": dict(min_wage=0, retirement_age=1, health_system=2, nuclear=0, coal_exit=2, conscription=2, gun_law=1, federalism=2,
            debt_brake=1),
"CZE": dict(min_wage=1, retirement_age=1, health_system=2, cannabis=1, nuclear=2, conscription=0, gun_law=2, same_sex_marriage=1,
            abortion=2, federalism=0, referendums=0, civil_service=1),
"DNK": dict(min_wage=0, dismissal=0, unemployment_benefit=2, health_system=2, nuclear=0, coal_exit=2, co2_price=2, conscription=2,
            gun_law=0, abortion=2, federalism=0, immigration=1, asylum=0, civil_service=1, debt_brake=2),
}
laws = {l["id"]: l for l in json.load(open("data/politics/laws.json"))["laws"]}
for cid, d in S.items():
    for k, v in d.items():
        assert k in laws and 0 <= v < len(laws[k]["levels"]), (cid, k, v)
    p = f"data/politics/countries/{cid}.json"
    doc = json.load(open(p)); doc["laws"] = d
    json.dump(doc, open(p, "w"), ensure_ascii=False, indent=1)
print("ok")
