extends RefCounted
## Six original fictional cars. Stats feed Vehicle.apply_def(); "style" feeds CarBuilder.

const CARS := [
	{"name": "VX-1 APEX", "tag": "Balanced all-rounder", "color": Color(0.05, 0.55, 1.0),
		"max_speed": 60.0, "accel": 24.0, "turn": 2.2, "grip": 7.0, "nitro": 100.0,
		"style": {"len": 4.5, "wid": 1.9, "hh": 0.42, "cab": 1.9, "wing": 1, "glow": Color(0.1, 0.6, 1.0)}},
	{"name": "HALCYON GT", "tag": "Grip-focused grand tourer", "color": Color(0.85, 0.87, 0.92),
		"max_speed": 57.0, "accel": 22.0, "turn": 2.55, "grip": 8.8, "nitro": 90.0,
		"style": {"len": 4.7, "wid": 1.92, "hh": 0.4, "cab": 2.4, "wing": 3, "glow": Color(0.2, 1.0, 0.8)}},
	{"name": "RAPTOR R9", "tag": "Top-speed hypercar", "color": Color(0.95, 0.25, 0.1),
		"max_speed": 66.0, "accel": 21.0, "turn": 1.95, "grip": 6.3, "nitro": 100.0,
		"style": {"len": 4.95, "wid": 1.95, "hh": 0.38, "cab": 1.6, "wing": 2, "glow": Color(1.0, 0.3, 0.1)}},
	{"name": "NOVA STRIKE", "tag": "Explosive acceleration", "color": Color(0.7, 0.2, 1.0),
		"max_speed": 58.0, "accel": 31.0, "turn": 2.2, "grip": 7.0, "nitro": 140.0,
		"style": {"len": 4.4, "wid": 2.0, "hh": 0.4, "cab": 1.7, "wing": 3, "glow": Color(0.8, 0.3, 1.0)}},
	{"name": "KESTREL LM", "tag": "Lightweight and agile", "color": Color(1.0, 0.8, 0.1),
		"max_speed": 59.0, "accel": 26.0, "turn": 2.7, "grip": 7.6, "nitro": 80.0,
		"style": {"len": 4.1, "wid": 1.8, "hh": 0.36, "cab": 1.6, "wing": 1, "glow": Color(1.0, 0.8, 0.2)}},
	{"name": "TITAN X", "tag": "Heavy-hitting muscle", "color": Color(0.2, 0.9, 0.4),
		"max_speed": 63.0, "accel": 27.0, "turn": 1.85, "grip": 6.0, "nitro": 120.0,
		"style": {"len": 4.8, "wid": 2.1, "hh": 0.5, "cab": 1.8, "wing": 2, "glow": Color(0.2, 1.0, 0.4)}},
]

## Price to unlock each car in the Garage (index-aligned with CARS). Career
## events also hand out some cars for free.
const PRICES := [0, 9000, 30000, 20000, 12000, 25000]

const PAINTS := [
	{"name": "FACTORY", "color": Color(0, 0, 0)},
	{"name": "ARCTIC", "color": Color(0.9, 0.92, 0.96)},
	{"name": "CRIMSON", "color": Color(0.85, 0.08, 0.15)},
	{"name": "COBALT", "color": Color(0.08, 0.25, 0.9)},
	{"name": "VOLT", "color": Color(0.72, 0.95, 0.1)},
	{"name": "MAGENTA", "color": Color(0.9, 0.12, 0.6)},
	{"name": "ONYX", "color": Color(0.05, 0.05, 0.07)},
	{"name": "SUNSET", "color": Color(1.0, 0.45, 0.08)},
]

## Stats with upgrade levels applied. up = {"engine": n, "handling": n, "nitro": n}.
static func effective(d: Dictionary, up: Dictionary) -> Dictionary:
	var e := d.duplicate(true)
	var en := int(up.get("engine", 0))
	var ha := int(up.get("handling", 0))
	var ni := int(up.get("nitro", 0))
	e["max_speed"] = float(d["max_speed"]) + 1.2 * en
	e["accel"] = float(d["accel"]) + 1.6 * en
	e["turn"] = float(d["turn"]) + 0.07 * ha
	e["grip"] = float(d["grip"]) + 0.35 * ha
	e["nitro"] = float(d["nitro"]) + 14.0 * ni
	return e

## 0..1 bar values for the UI.
static func stat_bars(d: Dictionary) -> Dictionary:
	return {
		"SPEED": clampf((float(d["max_speed"]) - 54.0) / 20.0, 0.05, 1.0),
		"ACCEL": clampf((float(d["accel"]) - 18.0) / 22.0, 0.05, 1.0),
		"HANDLING": clampf((float(d["turn"]) * 0.5 + float(d["grip"]) * 0.1 - 1.4) / 1.2, 0.05, 1.0),
		"NITRO": clampf((float(d["nitro"]) - 70.0) / 140.0, 0.05, 1.0),
	}
