class_name CabinetLines
extends RefCounted
## Textbausteine für die Reaktionen der Ministerinnen und Minister auf größere Gesetzesänderungen.
## Eine Meldung besteht aus Einstieg + Sachsatz (zum Gesetz oder zum Bereich) + Reaktion der Menschen + Schluss.
## Jeder Teil hat mehrere Varianten, damit sich Meldungen selten wiederholen.
##
## Richtung: "down" = die Position des Gesetzes sinkt (mehr Staat, mehr Schutz, offener, liberaler, grüner),
## "up" = sie steigt (mehr Markt, strenger, konservativer). Ton: "praise" = Lob, "warn" = Kritik.

## Einstieg; {a} = Anrede, {law} = Gesetz, {lvl} = neue Stufe
const OPEN := {
	"praise": [
		"{a}, ich möchte Ihnen ausdrücklich danken. Dass wir beim Thema {law} jetzt auf „{lvl}“ setzen, war richtig.",
		"{a}, das war eine gute Entscheidung. Beim Thema {law} jetzt „{lvl}“, darauf haben viele lange gewartet.",
		"{a}, ich gratuliere Ihnen zu Ihrem Beschluss zum Thema {law}. Das trägt eine klare Handschrift.",
		"{a}, ich will es nicht kleinreden: „{lvl}“ beim Thema {law} war ein wichtiger Schritt.",
		"{a}, Respekt. Mit Ihrem Beschluss zum Thema {law} haben Sie Mut bewiesen.",
		"{a}, ich bin ehrlich froh, dass Sie sich beim Thema {law} durchgesetzt haben.",
	],
	"warn": [
		"{a}, ich halte Ihre Entscheidung beim Thema {law} für einen Fehler, und das sage ich Ihnen offen.",
		"{a}, ich muss Ihnen widersprechen. „{lvl}“ beim Thema {law} ist der falsche Weg.",
		"{a}, mit Ihrem Beschluss zum Thema {law} haben Sie mich und meine Leute ziemlich vor den Kopf gestoßen.",
		"{a}, ich verstehe nicht, warum Sie beim Thema {law} auf „{lvl}“ gegangen sind.",
		"{a}, ich mache mir große Sorgen wegen Ihres Beschlusses zum Thema {law}.",
		"{a}, ich sage es ganz deutlich: Der Beschluss zum Thema {law} war nicht abgesprochen, und er war falsch.",
	],
}

## Schluss
const CLOSE := {
	"praise": [
		"Bleiben Sie auf diesem Kurs.",
		"So stelle ich mir gute Regierungsarbeit vor.",
		"Darauf können wir im Wahlkampf aufbauen.",
		"Danke, dass Sie hier standhaft geblieben sind.",
		"Wenn wir so weitermachen, wird man sich an diese Regierung erinnern.",
	],
	"warn": [
		"Ich bitte Sie, das noch einmal zu überdenken.",
		"Meine Fraktion wird das nicht einfach so hinnehmen.",
		"Das wird uns noch auf die Füße fallen, glauben Sie mir.",
		"Ich erwarte, dass wir darüber im Kabinett noch einmal reden.",
		"So verspielen wir das Vertrauen der Menschen.",
	],
	"warn_partner": [
		"Ich erinnere Sie daran, dass Sie ohne uns keine Mehrheit haben.",
		"So kann man mit einem Koalitionspartner nicht umgehen.",
		"Noch so ein Alleingang, und wir reden über die Zukunft dieser Koalition.",
	],
}

## Wie die Menschen reagieren; {d} = Gruppe im Dativ, {n} = Gruppe im Nominativ (kleingeschrieben,
## am Satzanfang wird der erste Buchstabe großgeschrieben)
const PEOPLE := {
	"praise": [
		"Bei {d} kommt das richtig gut an.",
		"{n} sind sehr zufrieden, das höre ich überall.",
		"Vor allem {n} freuen sich.",
		"Ich bekomme viele dankbare Zuschriften, gerade von {d}.",
	],
	"warn": [
		"Bei {d} brodelt es.",
		"Ich bekomme wütende Briefe, vor allem von {d}.",
		"{n} fühlen sich im Stich gelassen, und ich kann sie verstehen.",
		"Gerade {n} zahlen dafür die Zeche.",
	],
}

## Gruppen der Bevölkerung: [Dativ, Nominativ]
const GROUPS := {
	"entrepreneurs": ["den Unternehmen", "die Unternehmen"], "workers": ["den Arbeitnehmern", "die Arbeitnehmer"],
	"pensioners": ["den Rentnerinnen und Rentnern", "die Rentnerinnen und Rentner"],
	"students": ["den Studierenden", "die Studierenden"], "low_income": ["den Menschen mit kleinem Einkommen", "die Menschen mit kleinem Einkommen"],
	"wealthy": ["den Gutverdienern", "die Gutverdiener"], "civil_servants": ["den Beamten", "die Beamten"],
	"farmers": ["den Landwirten", "die Landwirte"], "unemployed": ["den Arbeitslosen", "die Arbeitslosen"],
}

## Sachsatz je Bereich, Richtung und Ton
const AREA := {
	"Arbeit": {
		"down": {
			"praise": ["Wer hart arbeitet, muss davon auch gut leben können. Genau dafür sorgen wir jetzt.",
				"Die Beschäftigten bekommen endlich mehr Schutz und mehr Sicherheit.",
				"Die Gewerkschaften sind begeistert, und die Menschen in den Betrieben merken den Unterschied."],
			"warn": ["Die Betriebe ächzen jetzt schon unter den Kosten. Das kostet am Ende Arbeitsplätze.",
				"Der Mittelstand sagt mir klar: Noch mehr Auflagen, und es wird nicht mehr eingestellt.",
				"Gut gemeint ist nicht gut gemacht. Am Ende zahlen das die Jobs von morgen."],
		},
		"up": {
			"praise": ["Unsere Betriebe bekommen endlich wieder Luft zum Atmen. Das schafft Arbeitsplätze.",
				"Mehr Flexibilität heißt mehr Einstellungen. Die Unternehmen haben darauf gewartet.",
				"Wir machen den Arbeitsmarkt beweglicher, und das wird sich bei den Jobs zeigen."],
			"warn": ["Die Beschäftigten verlieren Schutz, den sie sich über Jahrzehnte erkämpft haben.",
				"Die Gewerkschaften drohen schon mit Streiks, und ehrlich gesagt verstehe ich sie.",
				"Wir lassen die Menschen in den Betrieben allein. Das ist nicht gerecht."],
		},
	},
	"Soziales": {
		"down": {
			"praise": ["Wir lassen niemanden zurück. Das ist ein starkes Zeichen für den Zusammenhalt.",
				"Familien mit wenig Geld werden spürbar entlastet.",
				"Das ist gelebte Solidarität, und die Menschen merken das."],
			"warn": ["Das ist teuer, und niemand hat mir gesagt, wie wir das bezahlen sollen.",
				"Wir bauen einen Sozialstaat, den wir uns auf Dauer nicht leisten können.",
				"Wer arbeitet, fragt sich langsam, warum er das eigentlich noch tut."],
		},
		"up": {
			"praise": ["Wir setzen wieder auf Eigenverantwortung, und das entlastet die Steuerzahler.",
				"Leistung muss sich lohnen. Genau das ist jetzt wieder so.",
				"Wir räumen auf, ohne die wirklich Bedürftigen allein zu lassen."],
			"warn": ["Wir sparen bei den Schwächsten. Das ist kalt, und das werden die Menschen nicht vergessen.",
				"Die Sozialverbände laufen Sturm, und sie haben recht.",
				"Viele Familien wissen jetzt nicht mehr, wie sie über den Monat kommen."],
		},
	},
	"Rente": {
		"down": {
			"praise": ["Wer ein Leben lang gearbeitet hat, verdient eine sichere Rente. Das garantieren wir jetzt.",
				"Die älteren Menschen in diesem Land können wieder ruhiger schlafen.",
				"Das ist ein Versprechen an die Generation, die dieses Land aufgebaut hat."],
			"warn": ["Die Rentenkasse ist jetzt schon knapp. Die Rechnung zahlen die Jungen.",
				"Das ist ein teures Wahlgeschenk, und es geht auf Kosten der nächsten Generation.",
				"Die Rentenversicherung warnt bereits, dass die Beiträge steigen müssen."],
		},
		"up": {
			"praise": ["Wir machen die Rente endlich zukunftsfest. Das war überfällig.",
				"Die junge Generation wird es Ihnen danken. Die Rente bleibt bezahlbar.",
				"Das ist ehrlich gegenüber den Beitragszahlern."],
			"warn": ["Die Rentnerinnen und Rentner fühlen sich betrogen, und ich kann es ihnen nicht verdenken.",
				"Wer jahrzehntelang eingezahlt hat, bekommt jetzt weniger. Das ist bitter.",
				"Die Sozialverbände sprechen schon von Altersarmut."],
		},
	},
	"Wohnen": {
		"down": {
			"praise": ["Wohnen ist ein Grundrecht und keine Ware. Die Mieter atmen auf.",
				"Endlich tun wir etwas gegen die Mietexplosion in den Städten.",
				"Gerade junge Familien in den Städten werden das sofort merken."],
			"warn": ["Damit baut kein Investor mehr eine einzige Wohnung. Das wird den Mangel verschärfen.",
				"Die Wohnungswirtschaft stoppt schon die ersten Projekte.",
				"Mit Regeln allein entsteht keine neue Wohnung."],
		},
		"up": {
			"praise": ["Jetzt wird wieder gebaut, und mehr Wohnungen sind der beste Mieterschutz.",
				"Die Bauwirtschaft hat darauf gewartet. Die Kräne werden sich wieder drehen.",
				"Weniger Vorschriften, mehr Wohnungen. So einfach ist das."],
			"warn": ["Die Mieter sind jetzt den Vermietern ausgeliefert. Die Mieten werden steigen.",
				"In den Städten können sich normale Familien bald keine Wohnung mehr leisten.",
				"Der Mieterbund spricht von einem schwarzen Tag."],
		},
	},
	"Gesundheit": {
		"down": {
			"praise": ["Gute Versorgung darf keine Frage des Geldbeutels sein. Das setzen wir jetzt um.",
				"Patienten und Pflegekräfte werden das ganz konkret spüren.",
				"Das ist moderne Gesundheitspolitik, und die Fachleute stehen hinter uns."],
			"warn": ["Die Krankenkassen rechnen schon mit höheren Beiträgen.",
				"Die Ärzteverbände sind empört. Das geht an der Praxis vorbei.",
				"Das kostet viel Geld, und das fehlt uns dann an anderer Stelle im Gesundheitswesen."],
		},
		"up": {
			"praise": ["Wir bringen Ordnung in die Kosten, ohne die Versorgung zu gefährden.",
				"Mehr Eigenverantwortung tut unserem Gesundheitswesen gut.",
				"Die Beiträge bleiben stabil. Das ist ein gutes Signal."],
			"warn": ["Am Ende zahlen die Kranken und die Alten die Zeche.",
				"Die Patientenverbände sind entsetzt. Wer wenig Geld hat, geht jetzt seltener zum Arzt.",
				"Das ist ein Rückschritt für die Versorgung im ganzen Land."],
		},
	},
	"Bildung": {
		"down": {
			"praise": ["Bildung ist die beste Investition in unsere Zukunft. Danke, dass Sie das so sehen.",
				"Endlich hängt der Bildungserfolg weniger vom Geldbeutel der Eltern ab.",
				"Die Lehrkräfte und die Eltern sind begeistert."],
			"warn": ["Das ist teuer, und die Länder wissen nicht, wie sie das umsetzen sollen.",
				"Gut gemeint, aber an den Schulen fehlt jetzt schon das Personal dafür.",
				"Die Kultusminister fühlen sich übergangen."],
		},
		"up": {
			"praise": ["Wir setzen auf Leistung und Qualität. Das stärkt unsere Schulen und Hochschulen.",
				"Das ist solide und bezahlbar, und es bringt Ordnung ins System.",
				"Die Hochschulen bekommen endlich mehr Spielraum."],
			"warn": ["Damit hängt die Bildung wieder am Geldbeutel der Eltern. Das ist ungerecht.",
				"Die Studierenden gehen schon auf die Straße.",
				"Wer hier spart, zahlt in zwanzig Jahren doppelt."],
		},
	},
	"Migration": {
		"down": {
			"praise": ["Die Menschen freuen sich, dass sie jetzt leichter zu uns kommen können. Und unsere Betriebe suchen händeringend Leute.",
				"Das ist ein Land, das offen ist und Talente anzieht. Die Wirtschaft jubelt.",
				"Die Menschen, die zu uns kommen, sind dankbar. Und wir brauchen sie, in der Pflege, im Handwerk, überall."],
			"warn": ["Die Kommunen sind jetzt schon am Limit. Wo sollen die Menschen wohnen, wer soll das bezahlen?",
				"Die Bürgermeister rufen mich an und fragen, wie sie das schaffen sollen.",
				"Viele Menschen haben das Gefühl, dass wir die Kontrolle verlieren. Das treibt sie den Radikalen in die Arme."],
		},
		"up": {
			"praise": ["Die Bürger erwarten, dass wir Zuwanderung steuern und begrenzen. Genau das tun wir jetzt.",
				"Die Kommunen bekommen endlich eine Atempause.",
				"Ordnung und Humanität gehören zusammen. Dieser Beschluss zeigt das."],
			"warn": ["Unsere Betriebe finden schon heute kaum Fachkräfte. Mit dieser Abschottung schaden wir uns selbst.",
				"Die Menschen, die hier schon leben, fühlen sich nicht mehr willkommen.",
				"Die Kirchen und die Wirtschaft protestieren gemeinsam. Das sollte uns zu denken geben."],
		},
	},
	"Umwelt": {
		"down": {
			"praise": ["Das ist echter Klimaschutz, und unsere Kinder werden es uns danken.",
				"Die Umweltverbände sind begeistert, und wir kommen unseren Klimazielen näher.",
				"Wir machen uns unabhängiger von Öl und Gas. Das ist gut für das Klima und für die Sicherheit."],
			"warn": ["Die Menschen auf dem Land fühlen sich bevormundet. Das wird teuer für sie.",
				"Die Industrie warnt schon vor Abwanderung. Klimaschutz darf keine Jobs kosten.",
				"Viele Familien wissen jetzt nicht, wie sie das bezahlen sollen."],
		},
		"up": {
			"praise": ["Wir machen Politik mit Augenmaß und ohne Verbote. Die Menschen danken es uns.",
				"Energie bleibt bezahlbar, und die Industrie bleibt im Land.",
				"Die Pendler und die Betriebe werden entlastet."],
			"warn": ["Damit verfehlen wir unsere Klimaziele, und das wird am Ende viel teurer.",
				"Die Umweltverbände laufen Sturm, und ehrlich gesagt haben sie recht.",
				"Wir verspielen die Zukunft unserer Kinder für ein paar Stimmen heute."],
		},
	},
	"Wirtschaft": {
		"down": {
			"praise": ["Der Staat nimmt endlich wieder Verantwortung für unsere Wirtschaft wahr.",
				"Das sichert Arbeitsplätze in den Regionen, die es schwer haben.",
				"Wir lassen die großen Konzerne nicht mehr machen, was sie wollen. Gut so."],
			"warn": ["Die Unternehmen verlieren das Vertrauen in den Standort. Investitionen gehen ins Ausland.",
				"Der Staat ist nicht der bessere Unternehmer. Das wird uns teuer zu stehen kommen.",
				"Die Wirtschaftsverbände sprechen von einem fatalen Signal."],
		},
		"up": {
			"praise": ["Die Wirtschaft bekommt Luft zum Atmen. Das wird man an Investitionen und Jobs merken.",
				"Der Mittelstand ist begeistert. Endlich weniger Bürokratie.",
				"Das ist ein starkes Signal an alle, die hier investieren wollen."],
			"warn": ["Damit machen wir den großen Konzernen ein Geschenk, und die kleinen Leute zahlen.",
				"Wir ziehen uns zurück, genau dann, wenn die Wirtschaft Halt braucht.",
				"Die Gewerkschaften warnen vor einem Ausverkauf."],
		},
	},
	"Steuern": {
		"down": {
			"praise": ["Starke Schultern tragen mehr. Das ist gerecht.",
				"Endlich leisten auch die ihren Beitrag, die bisher kaum etwas gezahlt haben.",
				"Das bringt Geld in die Kasse, und es ist fair verteilt."],
			"warn": ["Die Leistungsträger werden bestraft. Manche packen schon die Koffer.",
				"Das schreckt Investoren ab, und am Ende nehmen wir weniger ein.",
				"Die Wirtschaft spricht von einer Steuererhöhung durch die Hintertür."],
		},
		"up": {
			"praise": ["Wer investiert und arbeitet, wird endlich entlastet.",
				"Das ist ein Wachstumsimpuls, den unsere Wirtschaft dringend gebraucht hat.",
				"Ein einfacheres Steuerrecht ist gut für alle."],
			"warn": ["Das ist ein Geschenk an die Reichen, und die Lücke im Haushalt zahlen alle anderen.",
				"Mir fehlt jeder Plan, wie wir das gegenfinanzieren.",
				"Gerecht ist das nicht."],
		},
	},
	"Sicherheit": {
		"down": {
			"praise": ["Wir schützen die Freiheitsrechte der Bürger. Das ist ein Zeichen von Stärke.",
				"Sicherheit entsteht durch Vorbeugung, nicht durch Härte. Gut, dass Sie das so sehen.",
				"Die Bürgerrechtler loben uns, und das zu Recht."],
			"warn": ["Die Polizei fühlt sich im Stich gelassen. Das ist ein gefährliches Signal.",
				"Die Menschen wollen sich sicher fühlen, und wir nehmen ihnen das jetzt weg.",
				"Die Sicherheitsbehörden warnen eindringlich vor diesem Schritt."],
		},
		"up": {
			"praise": ["Die Menschen wollen sich sicher fühlen. Wir zeigen jetzt: Der Staat ist handlungsfähig.",
				"Die Polizei bekommt endlich die Mittel, die sie braucht.",
				"Recht und Ordnung, das erwarten die Bürger von uns. Gut so."],
			"warn": ["Wir opfern Freiheitsrechte für ein Gefühl von Sicherheit.",
				"Die Bürgerrechtler kündigen schon Verfassungsklagen an.",
				"Mehr Härte heißt nicht mehr Sicherheit. Das zeigen alle Studien."],
		},
	},
	"Staat": {
		"down": {
			"praise": ["Das ist ein moderner, offener Staat. Darauf können wir stolz sein.",
				"Wir stärken die Demokratie und die Rechte der Bürger.",
				"Das ist ein gesellschaftlicher Fortschritt, auf den viele lange gewartet haben."],
			"warn": ["Das geht vielen Menschen zu schnell. Sie fühlen sich übergangen.",
				"Die Kirchen und viele Verbände sind empört.",
				"Das war nicht abgesprochen, und es spaltet das Land."],
		},
		"up": {
			"praise": ["Das stärkt die Ordnung und die Handlungsfähigkeit unseres Staates.",
				"Viele Bürger sehen darin eine Rückkehr zu Werten, die ihnen wichtig sind.",
				"Ein starker Staat, der klare Regeln setzt. Das erwarten die Menschen."],
			"warn": ["Das ist ein Rückschritt für die Freiheit in diesem Land.",
				"Viele Menschen fühlen sich jetzt ausgeschlossen. Das ist nicht unser Land.",
				"Die Opposition spricht schon von einem Angriff auf die Demokratie."],
		},
	},
	"Gesellschaft": {
		"down": {
			"praise": ["Das ist eine offene, moderne Gesellschaft. Gut so.",
				"Mehr Transparenz und mehr Mitbestimmung stärken das Vertrauen in die Politik."],
			"warn": ["Das geht an der Lebenswirklichkeit vieler Menschen vorbei.",
				"Viele Bürger verstehen nicht, warum das jetzt Vorrang hat."],
		},
		"up": {
			"praise": ["Klare Regeln schützen die Menschen. Das war richtig.",
				"Viele Bürger haben genau darauf gewartet."],
			"warn": ["Das ist ein Rückschritt, und die Jungen werden es uns übel nehmen.",
				"Mit Verboten lösen wir keine Probleme."],
		},
	},
}

## Eigene Sätze für besonders bekannte Gesetze (ersetzen den Sachsatz des Bereichs)
const LAW := {
	"immigration": {
		"down": {"praise": ["Die Menschen freuen sich, dass sie endlich kommen können. Und unsere Betriebe bekommen die Leute, die sie seit Jahren suchen."],
			"warn": ["Die Städte und Gemeinden wissen nicht, wo sie all die Menschen unterbringen sollen. Das überfordert uns."]},
		"up": {"praise": ["Wir bestimmen wieder selbst, wer zu uns kommt. Das haben die Bürger von uns erwartet."],
			"warn": ["In den Krankenhäusern, auf dem Bau und in der Pflege fehlen uns jetzt die Hände. Die Betriebe sind entsetzt."]},
	},
	"asylum": {
		"down": {"praise": ["Wer vor Krieg und Verfolgung flieht, findet bei uns Schutz. Das ist unsere Verantwortung."],
			"warn": ["Die Erstaufnahmen sind voll, und die Kommunen schlagen Alarm. So schaffen wir das nicht."]},
		"up": {"praise": ["Wir schützen das Asylrecht, indem wir es auf die wirklich Verfolgten konzentrieren."],
			"warn": ["Wir schicken Menschen zurück in Not und Gefahr. Damit kann ich nur schwer leben."]},
	},
	"citizenship": {
		"down": {"praise": ["Wer hier lebt, arbeitet und Steuern zahlt, soll auch dazugehören. Die Einbürgerungsfeiern werden schöner."],
			"warn": ["Der deutsche Pass darf kein Schnäppchen sein. Viele Bürger sehen das genauso."]},
		"up": {"praise": ["Die Staatsbürgerschaft steht am Ende einer gelungenen Integration, nicht am Anfang."],
			"warn": ["Wir sagen Menschen, die seit Jahren hier leben: Ihr gehört nicht dazu. Das ist bitter."]},
	},
	"family_reunion": {
		"down": {"praise": ["Familien gehören zusammen. Wer seine Kinder bei sich hat, integriert sich auch besser."],
			"warn": ["Die Kommunen rechnen mit vielen Tausend zusätzlichen Menschen. Wo sollen die Kinder zur Schule gehen?"]},
		"up": {"praise": ["Wir entlasten die Kommunen, und das war dringend nötig."],
			"warn": ["Wir reißen Familien auseinander. Die Kirchen sind entsetzt."]},
	},
	"min_wage": {
		"down": {"praise": ["Millionen Menschen haben ab jetzt mehr Geld in der Tasche. Das ist Respekt vor ihrer Arbeit."],
			"warn": ["Viele kleine Betriebe, Bäcker, Friseure, Gastwirte, sagen mir: Das können wir nicht mehr zahlen."]},
		"up": {"praise": ["Einfache Jobs werden wieder bezahlbar, und gerade Geringqualifizierte finden leichter Arbeit."],
			"warn": ["Wer den ganzen Tag arbeitet, muss davon leben können. Das ist jetzt für viele nicht mehr so."]},
	},
	"basic_income": {
		"down": {"praise": ["Das ist ein mutiges Experiment. Die ganze Welt schaut jetzt auf uns."],
			"warn": ["Niemand kann mir sagen, wie wir das bezahlen sollen. Das sind Hunderte Milliarden."]},
		"up": {"praise": ["Wir bleiben bei einem Sozialstaat, der hilft, wo Hilfe nötig ist. Das ist vernünftig."],
			"warn": ["Wir hätten Geschichte schreiben können. Diese Chance ist jetzt vertan."]},
	},
	"conscription": {
		"down": {"praise": ["Die jungen Menschen können wieder frei über ihre Zukunft entscheiden."],
			"warn": ["Unsere Streitkräfte finden schon heute kaum Personal. Das ist ein Risiko für unsere Sicherheit."]},
		"up": {"praise": ["Unsere Streitkräfte bekommen endlich das Personal, das sie brauchen. In diesen Zeiten ist das überlebenswichtig."],
			"warn": ["Die jungen Leute sind wütend. Sie fragen mich, warum ausgerechnet sie das ausbaden sollen."]},
	},
	"speed_limit": {
		"down": {"praise": ["Weniger Unfälle, weniger Abgase. Fast alle Nachbarländer machen das längst so."],
			"warn": ["Für viele Autofahrer ist das ein rotes Tuch. Der Automobilclub hat schon Protest angekündigt."]},
		"up": {"praise": ["Freie Fahrt für freie Bürger. Die Pendler freuen sich."],
			"warn": ["Mehr Tote auf den Autobahnen und mehr Abgase. Das kann niemand ernsthaft wollen."]},
	},
	"cannabis": {
		"down": {"praise": ["Wir entziehen dem Schwarzmarkt das Geschäft und schützen die Konsumenten."],
			"warn": ["Die Kinderärzte und die Polizei warnen eindringlich. Das ist ein Risiko für die Jugend."]},
		"up": {"praise": ["Wir schützen unsere Jugend. Die Ärzte haben uns darum gebeten."],
			"warn": ["Wir treiben die Menschen zurück zu den Dealern. Damit ist niemandem geholfen."]},
	},
	"death_penalty": {
		"down": {"praise": ["Kein Staat darf töten. Damit stehen wir wieder auf der Seite der Menschenrechte."],
			"warn": ["Viele Opferfamilien verstehen diese Entscheidung nicht."]},
		"up": {"praise": ["Viele Menschen wollten ein hartes Zeichen gegen schwerste Verbrechen."],
			"warn": ["Das ist ein Bruch mit allem, wofür dieses Land steht. Die Partner in Europa sind fassungslos."]},
	},
	"co2_price": {
		"down": {"praise": ["Der Markt regelt den Klimaschutz jetzt dort, wo er am günstigsten ist. Das ist kluge Klimapolitik."],
			"warn": ["Sprit, Heizöl, Gas, alles wird teurer. Gerade auf dem Land trifft das die Menschen hart."]},
		"up": {"praise": ["Tanken und Heizen werden günstiger. Die Familien merken das sofort."],
			"warn": ["Wir nehmen den wichtigsten Hebel für den Klimaschutz aus der Hand."]},
	},
	"debt_brake": {
		"down": {"praise": ["Jetzt können wir endlich investieren, in Schulen, Brücken und Bahn."],
			"warn": ["Die Märkte schauen sehr genau hin. Ohne Schuldenbremse verlieren wir Vertrauen, und das wird teuer."]},
		"up": {"praise": ["Solide Finanzen sind die Grundlage für alles andere. Damit schützen wir unsere Kinder vor einem Schuldenberg."],
			"warn": ["Jetzt fehlt uns das Geld für Investitionen, und unsere Brücken und Schulen verfallen weiter."]},
	},
	"housing": {
		"down": {"praise": ["Die Mieterinnen und Mieter atmen auf. Endlich schützen wir sie wirksam."],
			"warn": ["Die Investoren ziehen sich zurück. Neue Wohnungen entstehen so nicht."]},
		"up": {"praise": ["Wir setzen auf Bauen statt Verbieten. Das schafft neue Wohnungen."],
			"warn": ["Die Mieter sind jetzt schutzlos. In den Städten wird es richtig teuer."]},
	},
	"coal_exit": {
		"down": {"praise": ["Der Kohleausstieg ist ein historischer Schritt für das Klima."],
			"warn": ["In den Kohleregionen haben die Menschen Angst um ihre Arbeit. Wir dürfen sie nicht allein lassen."]},
		"up": {"praise": ["Wir sichern die Stromversorgung und die Jobs in den Revieren."],
			"warn": ["Das ist ein Rückschritt beim Klimaschutz, den uns die ganze Welt übel nehmen wird."]},
	},
	"nuclear": {
		"down": {"praise": ["Der Atomausstieg schützt kommende Generationen vor dem Risiko und dem Müll."],
			"warn": ["Wir schalten sichere, saubere Kraftwerke ab und importieren dann Strom aus dem Ausland."]},
		"up": {"praise": ["Wir sichern bezahlbaren und klimafreundlichen Strom. Das ist vernünftig."],
			"warn": ["Wo soll der Atommüll hin? Darauf hat bis heute niemand eine Antwort."]},
	},
	"same_sex_marriage": {
		"down": {"praise": ["Liebe ist Liebe. Viele Paare feiern heute einen der schönsten Tage ihres Lebens."],
			"warn": ["Für viele gläubige Menschen ist das schwer zu verstehen."]},
		"up": {"praise": ["Viele Bürger sehen darin den Schutz der klassischen Familie."],
			"warn": ["Wir nehmen Menschen Rechte weg, die sie schon hatten. Das ist beschämend."]},
	},
	"tuition": {
		"down": {"praise": ["Studieren hängt wieder nicht vom Geldbeutel der Eltern ab."],
			"warn": ["Den Hochschulen fehlt jetzt das Geld für gute Lehre."]},
		"up": {"praise": ["Die Hochschulen bekommen mehr Geld für bessere Lehre."],
			"warn": ["Kinder aus Arbeiterfamilien werden sich ein Studium zweimal überlegen. Das ist ungerecht."]},
	},
	"early_retirement": {
		"down": {"praise": ["Wer fünfundvierzig Jahre geschuftet hat, hat sich die Rente redlich verdient."],
			"warn": ["Uns fehlen jetzt erfahrene Fachkräfte, und die Rentenkasse wird noch knapper."]},
		"up": {"praise": ["Wir brauchen jede erfahrene Fachkraft. Das stabilisiert die Rente."],
			"warn": ["Der Dachdecker und die Pflegekraft können nicht bis siebzig arbeiten. Das wissen Sie auch."]},
	},
	"min_pension": {
		"down": {"praise": ["Niemand muss im Alter mehr Flaschen sammeln. Das ist ein großer Tag für den Sozialstaat."],
			"warn": ["Wer nie eingezahlt hat, bekommt fast so viel wie jemand, der ein Leben lang gearbeitet hat. Das versteht niemand."]},
		"up": {"praise": ["Die Rente bleibt an Leistung gekoppelt. Das ist fair gegenüber den Beitragszahlern."],
			"warn": ["Die Altersarmut wird steigen. Das sind die Menschen, die dieses Land aufgebaut haben."]},
	},
	"progression": {
		"down": {"praise": ["Wer viel verdient, trägt jetzt auch mehr. Das empfinden die Menschen als gerecht."],
			"warn": ["Die Fachkräfte und Unternehmer, die wir dringend brauchen, werden abwandern."]},
		"up": {"praise": ["Ein einfaches, faires Steuersystem. Das ist ein echter Standortvorteil."],
			"warn": ["Die Krankenschwester zahlt jetzt so viel wie der Millionär. Das ist nicht gerecht."]},
	},
	"health_system": {
		"down": {"praise": ["Gute Medizin für alle, unabhängig vom Einkommen. Das ist ein Meilenstein."],
			"warn": ["Die Ärzte warnen vor Wartelisten wie in anderen Ländern."]},
		"up": {"praise": ["Mehr Wettbewerb bringt bessere Leistungen und kürzere Wartezeiten."],
			"warn": ["Wer krank und arm ist, steht jetzt hinten an. Das ist eine Zweiklassenmedizin."]},
	},
	"combustion_ban": {
		"down": {"praise": ["Die Zukunft fährt elektrisch, und wir geben jetzt eine klare Richtung vor."],
			"warn": ["Die Autoindustrie und ihre Zulieferer fürchten um Hunderttausende Jobs."]},
		"up": {"praise": ["Wir lassen den Menschen die Wahl, welches Auto sie fahren. Die Autobranche ist erleichtert."],
			"warn": ["Wir verschlafen den Wandel. China und Amerika ziehen an uns vorbei."]},
	},
	"refugee_work": {
		"down": {"praise": ["Wer arbeiten will, soll arbeiten dürfen. Das ist die beste Integration."],
			"warn": ["Das zieht noch mehr Menschen an. Die Kommunen sind jetzt schon überfordert."]},
		"up": {"praise": ["Wir setzen klare Regeln. Arbeit gibt es nach der Anerkennung."],
			"warn": ["Die Menschen sitzen jetzt monatelang untätig herum, obwohl die Betriebe sie dringend bräuchten."]},
	},
	"skilled_migration": {
		"down": {"praise": ["Die Fachkräfte aus aller Welt freuen sich, dass sie leichter zu uns kommen können. Die Wirtschaft jubelt."],
			"warn": ["Wir holen Fachkräfte, aber für Wohnungen und Integration haben wir keinen Plan."]},
		"up": {"praise": ["Wir holen gezielt die Fachkräfte, die wir wirklich brauchen."],
			"warn": ["Die Ingenieure und Pflegekräfte gehen jetzt nach Kanada und Australien statt zu uns."]},
	},
}
