class_name NumberWords
extends RefCounted
## Zahlen in deutschen Wörtern, damit die Stimmen sie sicher richtig vorlesen (Ministerstimmen, Supertonic).
## "4,8 Prozent" -> "vier Komma acht Prozent", "1.250" -> "eintausendzweihundertfünfzig".

const ONES := ["null", "eins", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn",
	"elf", "zwölf", "dreizehn", "vierzehn", "fünfzehn", "sechzehn", "siebzehn", "achtzehn", "neunzehn"]
const TENS := ["", "", "zwanzig", "dreißig", "vierzig", "fünfzig", "sechzig", "siebzig", "achtzig", "neunzig"]


## Ganze Zahl in Worten (bis unter eine Billion)
static func integer(n: int) -> String:
	if n < 0:
		return "minus " + integer(-n)
	if n == 0:
		return "null"
	return _below_billion(n)


static func _below_billion(n: int) -> String:
	var out := ""
	var mrd := n / 1000000000
	n %= 1000000000
	if mrd > 0:
		out += ("eine Milliarde " if mrd == 1 else _below_thousand(mrd, false) + " Milliarden ")
	var mio := n / 1000000
	n %= 1000000
	if mio > 0:
		out += ("eine Million " if mio == 1 else _below_thousand(mio, false) + " Millionen ")
	var th := n / 1000
	n %= 1000
	if th > 0:
		out += ("ein" if th == 1 else _below_thousand(th, false)) + "tausend"
	if n > 0:
		out += _below_thousand(n, true)
	return out.strip_edges()


## final = steht die Zahl am Ende (dann "eins" statt "ein")
static func _below_thousand(n: int, final: bool) -> String:
	var out := ""
	var h := n / 100
	n %= 100
	if h > 0:
		out += ("ein" if h == 1 else String(ONES[h])) + "hundert"
	if n == 0:
		return out
	if n == 1:
		return out + ("eins" if final else "ein")
	if n < 20:
		return out + String(ONES[n])
	var t := n / 10
	var o := n % 10
	if o == 0:
		return out + String(TENS[t])
	return out + ("ein" if o == 1 else String(ONES[o])) + "und" + String(TENS[t])


## Alle Zahlen im Text ausschreiben. Erkennt deutsche Schreibweise: Tausenderpunkte, Komma, Minuszeichen.
static func spell_out(text: String) -> String:
	var re := RegEx.new()
	re.compile("([−-])?(\\d{1,3}(?:\\.\\d{3})+|\\d+)(?:,(\\d+))?")
	var out := ""
	var pos := 0
	for m in re.search_all(text):
		out += text.substr(pos, m.get_start() - pos)
		var whole := m.get_string(2).replace(".", "")
		var s := integer(whole.to_int()) if whole.length() <= 12 else whole
		if m.get_string(3) != "":
			var dec := m.get_string(3)
			var words := []
			for ch in dec:
				words.append(String(ONES[ch.to_int()]))
			s += " Komma " + " ".join(words)
		if m.get_string(1) != "":
			s = "minus " + s
		out += s
		pos = m.get_end()
	out += text.substr(pos)
	return out
