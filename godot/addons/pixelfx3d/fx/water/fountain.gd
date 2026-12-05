extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/fountain",
	"category": "water",
	"theme": "Raya Lucaria Moonlit Fountain",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Weathered dark stone basin ring framing the spout
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 17,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.0, 0.0],
				"scale0": [0.34, 0.24, 0.34], "scale1": [0.34, 0.24, 0.34],
				"c0": 0, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 0.6, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_RING, "spread": 1.35, "speed": 0.0,
				"ease": S.EASE_LINEAR,
			}),
			# Central pressurized rising water spout + moonlit teal sheath
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.38, 1.0, 0.38],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.6, "style": S.BEAM_WATER, "speed": 5.5,
				"swirl": 1.4, "turbulence": 0.22, "ease": S.EASE_LINEAR,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 31,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [0.36, 1.0, 0.36], "scale1": [0.58, 1.0, 0.58],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.2, "style": S.BEAM_WATER, "speed": 4.2,
				"swirl": -1.2, "turbulence": 0.32, "ease": S.EASE_LINEAR,
			}),
			# Churning luminous foam bloom at the jet apex
			S.shell({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 2.38, 0.0], "pos1": [0.0, 2.48, 0.0],
				"scale0": [0.34, 0.26, 0.34], "scale1": [0.46, 0.34, 0.46],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 3.4, "turbulence": 0.45, "ease": S.EASE_PULSE,
			}),
			# Parabolic glassy water streaks arcing outward and falling to the basin
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 59,
				"pos0": [0.0, 2.35, 0.0], "pos1": [0.0, 2.95, 0.0],
				"scale0": [0.1, 0.1, 0.1], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.3,
				"hdr": 3.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.52, "speed": 3.2,
				"gravity": -10.2, "drag": 0.35, "stretch": 2.4,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# Sparkling spray beads bouncing off the basin surface
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 97,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 0.75, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 3.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_RING, "spread": 0.95, "speed": 1.8,
				"gravity": -6.5, "drag": 0.9, "life_min": 0.35, "life_max": 0.75,
			}),
			# Soft translucent water mist hovering around the splash basin
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 131,
				"pos0": [0.0, 0.32, 0.0], "pos1": [0.0, 1.0, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [1.0, 1.0, 1.0],
				"c0": 2, "c1": 1, "alpha_in": 0.22, "alpha_out": 0.48,
				"hdr": 0.65, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 0.85, "speed": 0.9,
				"gravity": 0.35, "drag": 1.1, "turbulence": 0.4,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Continuous expanding pool capillary ripples inside the basin
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.65, 1.0, 0.65], "scale1": [2.85, 1.0, 2.85],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 3.2, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Moonlit specular glints sparkling at the basin surface
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 151,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 0.22, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_RING, "spread": 1.05, "speed": 0.6,
				"gravity": 0.0, "drag": 1.2, "life_min": 0.25, "life_max": 0.6,
			}),
			# Serene moonlit fountain glow
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 1.3, 0.0], "pos1": [0.0, 1.3, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.8, "turbulence": 0.18, "light_range": 6.5,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
