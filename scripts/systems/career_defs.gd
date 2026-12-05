extends RefCounted
## Career campaign: 12 events in three tiers. "race" events are scored by
## finishing position (1st = 3 stars, 2nd = 2, 3rd = 1); "tt" events are scored
## by medal time on the track. "unlock" is a CARS index handed out on completion.

const EVENTS := [
	{"name": "ROOKIE CUP", "track": 0, "laps": 2, "type": "race", "skill": 0.80, "ai_level": 0, "reward": 1000, "unlock": -1},
	{"name": "CITY SPRINT", "track": 0, "laps": 3, "type": "race", "skill": 0.84, "ai_level": 0, "reward": 1300, "unlock": -1},
	{"name": "NEON TIME ATTACK", "track": 0, "laps": 3, "type": "tt", "skill": 0.0, "ai_level": 0, "reward": 1500, "unlock": 1},
	{"name": "COASTAL OPEN", "track": 1, "laps": 2, "type": "race", "skill": 0.86, "ai_level": 1, "reward": 1800, "unlock": -1},
	{"name": "SEASIDE DASH", "track": 1, "laps": 3, "type": "race", "skill": 0.89, "ai_level": 1, "reward": 2100, "unlock": -1},
	{"name": "COAST TIME ATTACK", "track": 1, "laps": 3, "type": "tt", "skill": 0.0, "ai_level": 0, "reward": 2200, "unlock": 4},
	{"name": "DESERT RALLY", "track": 2, "laps": 2, "type": "race", "skill": 0.91, "ai_level": 1, "reward": 2600, "unlock": -1},
	{"name": "STORM RUN", "track": 2, "laps": 2, "type": "race", "skill": 0.94, "ai_level": 2, "reward": 3000, "unlock": 3},
	{"name": "NEON GRAND PRIX", "track": 0, "laps": 3, "type": "race", "skill": 0.96, "ai_level": 2, "reward": 3400, "unlock": -1},
	{"name": "COAST CHAMPIONSHIP", "track": 1, "laps": 3, "type": "race", "skill": 0.98, "ai_level": 2, "reward": 3800, "unlock": 5},
	{"name": "DESERT TIME ATTACK", "track": 2, "laps": 2, "type": "tt", "skill": 0.0, "ai_level": 0, "reward": 4200, "unlock": -1},
	{"name": "VORTEX FINAL", "track": 0, "laps": 3, "type": "race", "skill": 1.02, "ai_level": 3, "reward": 6000, "unlock": 2},
]
