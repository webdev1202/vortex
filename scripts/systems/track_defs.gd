extends RefCounted
## Track + theme data for the three circuits. "control" points are (x, z) metres.

const TRACKS := [
	{
		"id": "neon", "name": "NEON METROPOLIS", "sub": "Futuristic city highway", "theme": "city",
		"laps": 3, "width": 18.0, "tunnels": [[0.56, 0.63]], "medals": [90.0, 102.0, 116.0],
		"control": [
			Vector2(0, 0), Vector2(0, -140), Vector2(70, -240), Vector2(190, -270),
			Vector2(300, -210), Vector2(320, -90), Vector2(250, 10), Vector2(270, 120),
			Vector2(170, 210), Vector2(40, 190), Vector2(-70, 120), Vector2(-60, 40),
		],
		"sky_top": Color(0.02, 0.03, 0.12), "sky_horizon": Color(0.3, 0.1, 0.4), "fog": Color(0.12, 0.08, 0.22),
		"fog_density": 0.0035, "sun": Color(0.7, 0.75, 1.0), "sun_energy": 0.9, "sun_rot": Vector3(-38, -30, 0),
		"ambient": 0.9, "glow": 0.8, "ground": Color(0.02, 0.02, 0.035), "road": Color(0.07, 0.07, 0.09),
		"edge_l": Color(0.1, 0.65, 1.0), "edge_r": Color(1.0, 0.2, 0.7), "accent": Color(0.1, 0.65, 1.0),
	},
	{
		"id": "coast", "name": "COASTAL VELOCITY", "sub": "Scenic coastal circuit", "theme": "coast",
		"laps": 3, "width": 20.0, "tunnels": [[0.30, 0.36]], "medals": [155.0, 173.0, 198.0],
		"control": [
			Vector2(0, 0), Vector2(0, -160), Vector2(-50, -300), Vector2(40, -420), Vector2(180, -470),
			Vector2(320, -420), Vector2(380, -300), Vector2(330, -180), Vector2(400, -80), Vector2(520, -40),
			Vector2(600, 60), Vector2(540, 180), Vector2(400, 220), Vector2(280, 160), Vector2(180, 230),
			Vector2(60, 280), Vector2(-60, 220), Vector2(-90, 110), Vector2(-40, 40),
		],
		"sky_top": Color(0.1, 0.35, 0.75), "sky_horizon": Color(1.0, 0.65, 0.45), "fog": Color(0.85, 0.6, 0.5),
		"fog_density": 0.0015, "sun": Color(1.0, 0.85, 0.7), "sun_energy": 1.4, "sun_rot": Vector3(-22, -70, 0),
		"ambient": 1.1, "glow": 0.4, "ground": Color(0.8, 0.72, 0.5), "road": Color(0.16, 0.16, 0.18),
		"edge_l": Color(0.95, 0.95, 1.0), "edge_r": Color(1.0, 0.35, 0.2), "accent": Color(1.0, 0.5, 0.2),
	},
	{
		"id": "desert", "name": "DESERT STORM", "sub": "High-speed desert circuit", "theme": "desert",
		"laps": 2, "width": 22.0, "tunnels": [], "medals": [131.0, 147.0, 168.0],
		"control": [
			Vector2(0, 0), Vector2(0, -300), Vector2(60, -520), Vector2(220, -640), Vector2(460, -660),
			Vector2(640, -560), Vector2(700, -380), Vector2(640, -200), Vector2(480, -80), Vector2(520, 80),
			Vector2(660, 200), Vector2(640, 360), Vector2(480, 440), Vector2(300, 380), Vector2(180, 260),
			Vector2(60, 180), Vector2(-60, 120), Vector2(-60, 40),
		],
		"sky_top": Color(0.2, 0.42, 0.8), "sky_horizon": Color(0.95, 0.72, 0.5), "fog": Color(0.8, 0.6, 0.38),
		"fog_density": 0.0028, "sun": Color(1.0, 0.9, 0.7), "sun_energy": 1.6, "sun_rot": Vector3(-48, -25, 0),
		"ambient": 1.2, "glow": 0.3, "ground": Color(0.78, 0.56, 0.3), "road": Color(0.2, 0.18, 0.16),
		"edge_l": Color(1.0, 0.85, 0.2), "edge_r": Color(1.0, 0.85, 0.2), "accent": Color(1.0, 0.6, 0.1),
	},
]

const DIFFICULTY := ["EASY", "MEDIUM", "HARD"]
const AI_SKILL := [0.86, 0.94, 1.0]
