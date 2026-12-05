extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/fog",
	"category": "weather",
	"theme": "limgrave-twilight-mist",
	"duration": 12.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#12171F", "#384759", "#8298AD", "#D6E4F0"],
		"layers": [
			# Dense low-lying Limgrave ground mist rolling slowly over stone
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 50, "seed_off": 11,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [1.85, 1.85, 1.85], "scale1": [2.45, 2.45, 2.45],
				"c0": 1, "c1": 0, "alpha_in": 0.25, "alpha_out": 0.55,
				"hdr": 0.32, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 10.5, "speed": 0.95, "gravity": 0.02, "drag": 0.2,
				"swirl": 0.42, "turbulence": 0.48, "life_min": 0.55, "life_max": 0.98,
			}),
			# Mid-altitude counter-drifting twilight fog bank
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.95, 0.0], "pos1": [0.0, 2.05, 0.0],
				"scale0": [2.1, 2.1, 2.1], "scale1": [2.75, 2.75, 2.75],
				"c0": 1, "c1": 0, "alpha_in": 0.25, "alpha_out": 0.55,
				"hdr": 0.28, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 11.5, "speed": 1.25, "gravity": 0.0, "drag": 0.2,
				"swirl": -0.35, "turbulence": 0.55, "life_min": 0.55, "life_max": 0.98,
			}),
			# Pale moon-lit mist crests skimming the top of the fog layer
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 43,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [1.55, 1.55, 1.55], "scale1": [2.05, 2.05, 2.05],
				"c0": 2, "c1": 1, "alpha_in": 0.25, "alpha_out": 0.55,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 9.2, "speed": 0.85, "gravity": 0.02, "drag": 0.25,
				"swirl": 0.35, "turbulence": 0.4, "life_min": 0.52, "life_max": 0.96,
			}),
			# Suspended damp twilight moisture specks hanging in the haze
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 61,
				"pos0": [0.0, 2.6, 0.0], "pos1": [0.0, 1.2, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.16, "alpha_out": 0.45,
				"hdr": 1.85, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 8.8, "speed": 0.45, "gravity": -0.05, "drag": 0.7,
				"swirl": 0.3, "turbulence": 0.65, "life_min": 0.45, "life_max": 0.94,
			}),
			# Wide pale twilight haze blanket across the arena floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [9.5, 1.0, 9.5], "scale1": [10.4, 1.0, 10.4],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.15, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Muted overcast twilight ambient light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 2.6, 0.0], "pos1": [0.0, 2.6, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.85, "light_range": 18.0, "turbulence": 0.1,
				"ease": S.EASE_PULSE,
			}),
		],
	}
