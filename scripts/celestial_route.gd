extends RefCounted

const CHAPTERS := {
	4: {
		"title": "IV · The Sanctuary of the Sages",
		"length": 2740.0, "music": "vinata", "art": 0,
		"platforms": [Rect2(0, 545, 690, 170), Rect2(800, 545, 490, 170), Rect2(1385, 425, 380, 90), Rect2(1875, 525, 865, 180)],
		"brief": "Follow the lanterns and bring three residents to safety.",
		"hint": "Approach the first resident. Use Act to lift them, then fly to the gold lantern.",
	},
	5: {
		"title": "V · The Burning Forest",
		"length": 2860.0, "music": "mountain", "art": 1,
		"platforms": [Rect2(0, 545, 530, 150), Rect2(620, 545, 360, 135), Rect2(1000, 445, 410, 104),
			Rect2(1500, 543, 410, 140), Rect2(1925, 393, 245, 106), Rect2(2250, 474, 282, 135), Rect2(2630, 515, 230, 172)],
		"brief": "Fill your vessel, then extinguish the first fire.",
		"hint": "Use Act at a pool. Follow the blue current, then use Act above the fire when the water trail turns bright.",
	},
	6: {
		"title": "VI · The Serpent Court",
		"length": 2310.0, "music": "mountain", "art": 2,
		"platforms": [Rect2(0, 555, 585, 160), Rect2(615, 434, 150, 78), Rect2(860, 440, 185, 83),
			Rect2(1080, 315, 194, 67), Rect2(1386, 346, 159, 78), Rect2(1500, 494, 142, 94), Rect2(1758, 475, 552, 194)],
		"brief": "Fold through the arches to reach Nila.",
		"hint": "Hold Fold (C / LB) and fly through the lit violet openings. A red lane warns of a serpent lunge.",
	},
	7: {
		"title": "VII · Threshold of the Sky",
		"length": 2450.0, "music": "flight", "art": 4,
		"platforms": [Rect2(0, 580, 420, 140), Rect2(600, 445, 202, 72), Rect2(995, 313, 220, 70), Rect2(1430, 188, 222, 75), Rect2(1850, 175, 600, 190)],
		"brief": "Follow the flock up the storm column.",
		"hint": "Follow the blue currents to the brass perches. Keep clear of violet lightning columns, or Gust the dust to take cover.",
	},
	8: {
		"title": "VIII · Celestial Resistance",
		"length": 2340.0, "music": "colossus", "art": 3,
		"platforms": [Rect2(0, 545, 490, 150), Rect2(640, 575, 365, 125), Rect2(1100, 500, 330, 155),
			Rect2(1510, 561, 315, 150), Rect2(1950, 525, 390, 170)],
		"brief": "Turn the guardians’ light back on their shields.",
		"hint": "Face the blue bolt and Gust when the cue appears. Then dive through the exposed gold ring.",
	},
	9: {
		"title": "IX · The Legendary Defenses",
		"length": 3270.0, "music": "mountain", "art": 3,
		"platforms": [Rect2(0, 560, 620, 170), Rect2(685, 570, 650, 160), Rect2(1420, 560, 445, 160), Rect2(1980, 558, 325, 160), Rect2(2390, 550, 880, 170)],
		"brief": "Cross the fire, wheel, and twin guardians.",
		"hint": "Carry water from the channel. The wheel’s gaps turn with its blades.",
	},
	10: {
		"title": "X · Homecoming",
		"length": 2560.0, "music": "vinata", "art": 5,
		"platforms": [Rect2(0, 550, 500, 170), Rect2(575, 470, 380, 130), Rect2(1040, 530, 545, 170), Rect2(1670, 540, 890, 170)],
		"brief": "Carry the Amrita home to Vinata.",
		"hint": "Land at each lantern on your way home. F / Y to speak.",
	},
}

const SANCTUARY_RESIDENTS := [Vector2(480, 510), Vector2(1145, 510), Vector2(1650, 390)]
const SANCTUARY_REFUGES := [Vector2(915, 510), Vector2(1450, 390), Vector2(2190, 490)]
const SANCTUARY_NAMES := ["Caretaker", "Sage", "Lookout"]
const SANCTUARY_DRAFT := Rect2(1275, 312, 207, 252)
const FOREST_POOLS := [Vector2(404, 508), Vector2(1245, 407), Vector2(1815, 505)]
const FOREST_FIRES := [Vector2(828, 529), Vector2(1580, 521), Vector2(2370, 451)]
const FOREST_THERMALS := [Rect2(505, 238, 239, 327), Rect2(1337, 132, 236, 376), Rect2(1945, 44, 285, 476)]
const COURT_GATES := [Rect2(776, 286, 84, 145), Rect2(1280, 174, 104, 133), Rect2(1651, 318, 99, 144)]
const COURT_HEADS := [Vector2(1160, 403), Vector2(1570, 215)]
const COURT_PERCHES := [Vector2(985, 405), Vector2(1440, 306), Vector2(1822, 433)]
const SKY_MARKS := [Vector2(694, 396), Vector2(1095, 266), Vector2(1534, 142)]
const SKY_THERMALS := [Rect2(405, 182, 292, 465), Rect2(780, 28, 328, 482), Rect2(1205, -111, 342, 530)]
const SKY_DUST := [Vector2(1095, 281), Vector2(1534, 156)]
const WARDENS := [Vector2(900, 341), Vector2(1345, 255), Vector2(1745, 327)]
const WARDEN_PERCHES := [Vector2(742, 520), Vector2(1150, 446), Vector2(1545, 509)]
const VAULT_POOLS := [Vector2(363, 522), Vector2(930, 530)]
const VAULT_FIRES := [Vector2(750, 544), Vector2(1080, 544)]
const WHEEL := Vector2(1630, 265)
const VAULT_SERPENTS := [Vector2(2170, 320), Vector2(2530, 236)]
const AMRITA := Vector2(3020, 510)
const HOME_LANTERNS := [Vector2(765, 430), Vector2(1330, 490), Vector2(1760, 502), Vector2(2280, 502)]
const HOME_ACTIONS := ["Speak with Vishnu", "Speak with Indra", "Set down Amrita", "Speak with Vinata"]
