extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/clouds",
	"category": "weather",
	"theme": "liurnia-twilight-clouds",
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
		"palette": ["#101524", "#2E3C5C", "#7C92B8", "#DCE6F7"],
		"layers": [
			# High drifting twilight cloud bank rolling across the sky
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 44, "seed_off": 11,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 8.4, -1.5], "pos1": [0.0, 8.4, -1.5],
				"scale0": [2.8, 2.8, 2.8], "scale1": [3.4, 3.4, 3.4],
				"c0": 1, "c1": 0, "alpha_in": 0.22, "alpha_out": 0.52,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 11.5, "speed": 1.25, "gravity": 0.0, "drag": 0.15,
				"swirl": 0.35, "turbulence": 0.45, "life_min": 0.55, "life_max": 0.98,
			}),
			# Silver moonlit upper cloud crests glowing along the rims
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 8.9, -1.6], "pos1": [0.0, 8.9, -1.6],
				"scale0": [2.1, 2.1, 2.1], "scale1": [2.6, 2.6, 2.6],
				"c0": 2, "c1": 1, "alpha_in": 0.22, "alpha_out": 0.52,
				"hdr": 0.55, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 10.5, "speed": 1.15, "gravity": 0.0, "drag": 0.15,
				"swirl": 0.35, "turbulence": 0.35, "life_min": 0.55, "life_max": 0.98,
			}),
			# Lower translucent drifting twilight wisps below the main canopy
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 43,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 6.0, 0.4], "pos1": [0.0, 6.0, 0.4],
				"scale0": [1.85, 1.85, 1.85], "scale1": [2.3, 2.3, 2.3],
				"c0": 1, "c1": 0, "alpha_in": 0.22, "alpha_out": 0.52,
				"hdr": 0.35, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 10.0, "speed": 1.8, "gravity": 0.0, "drag": 0.2,
				"swirl": 0.5, "turbulence": 0.5, "life_min": 0.5, "life_max": 0.95,
			}),
			# Pale full moon halo shining through the drifting twilight clouds
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 61,
				"pos0": [3.4, 9.4, -5.2], "pos1": [3.4, 9.4, -5.2],
				"scale0": [1.65, 1.65, 1.65], "scale1": [1.95, 1.95, 1.95],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.6, "turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
			# Soft moonbeam columns breaking between drifting cloud shelves
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 79,
				"pos0": [3.2, 9.0, -4.4], "pos1": [-0.5, 0.0, 0.8],
				"scale0": [0.45, 1.0, 0.45], "scale1": [0.68, 1.0, 0.68],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 0.85, "style": S.BEAM_PILLAR, "spread": 2.8,
				"swirl": 0.25, "ease": S.EASE_PULSE,
			}),
			# Cool silver twilight moonlight across the arena
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [2.0, 7.6, -2.0], "pos1": [2.0, 7.6, -2.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.2, "light_range": 20.0, "turbulence": 0.12,
				"ease": S.EASE_PULSE,
			}),
		],
	}
