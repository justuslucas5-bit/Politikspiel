class_name Fmt
extends RefCounted
## Zahlen deutsch formatieren: 1.234,5


static func number(v: float, decimals: int = 0) -> String:
	var neg := v < 0.0
	var s := ("%." + str(decimals) + "f") % absf(v)
	var parts := s.split(".")
	var int_part: String = parts[0]
	var grouped := ""
	var count := 0
	for i in range(int_part.length() - 1, -1, -1):
		grouped = int_part[i] + grouped
		count += 1
		if count % 3 == 0 and i > 0:
			grouped = "." + grouped
	var result := grouped
	if decimals > 0:
		result += "," + parts[1]
	return ("−" if neg and result.strip_edges() != "0" else "") + result


static func pct(v: float, decimals: int = 1) -> String:
	return number(v, decimals) + " %"


static func signed(v: float, decimals: int = 1) -> String:
	return ("+" if v >= 0.0 else "") + number(v, decimals)


static func bn(v: float) -> String:
	## Milliarden Euro, ab 1000 als Billionen
	if absf(v) >= 1000.0:
		return number(v / 1000.0, 2) + " Bio. €"
	return number(v, 0 if absf(v) >= 100.0 else 1) + " Mrd. €"


## Tooltip-Text aus einer Ursachenliste [[Name, Beitrag], ...]
static func causes(title: String, parts: Array, unit: String = "", decimals: int = 1) -> String:
	var lines := [title]
	if parts.is_empty():
		return title
	lines.append("")
	lines.append("Zusammensetzung:")
	for p in parts:
		lines.append("  %s  %s%s" % [signed(float(p[1]), decimals), p[0], ""])
	if unit != "":
		lines.append("")
		lines.append("(Angaben in " + unit + ")")
	return "\n".join(lines)
