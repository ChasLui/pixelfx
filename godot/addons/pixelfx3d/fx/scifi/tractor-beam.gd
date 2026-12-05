extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/tractor-beam",
	"category": "scifi",
	"theme": "gravity_well_abduction",
	"duration": 3.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.06,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#061B1F", "#147A82", "#4AE8CC", "#E2FFF8"],
		"layers": [
			# Hovering dark-iron astral emitter lens suspended overhead
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 4.25, 0.0], "pos1": [0.0, 4.25, 0.0],
				"scale0": [0.75, 0.28, 0.75], "scale1": [0.75, 0.28, 0.75],
				"rot0": [3.1416, 0.0, 0.0], "rot1": [3.1416, 3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.2, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Wide gravity-pull beam cone projecting down to the arena floor
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 4.18, 0.0],
				"scale0": [1.55, 1.0, 1.55], "scale1": [0.42, 1.0, 0.42],
				"c0": 2, "c1": 3, "hdr": 2.9, "style": S.BEAM_TORNADO,
				"speed": 3.5, "swirl": 2.8, "turbulence": 0.22,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Ground hex-grid gravity capture circle pulsing on floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [3.4, 1.0, 3.4], "scale1": [3.6, 1.0, 3.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.4, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Ascending levitation rings climbing up the narrowing cone
			S.ribbon({
				"t0": 0.0, "t1": 0.95, "count": 2, "seed_off": 71,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 4.05, 0.0],
				"scale0": [1.52, 0.18, 1.52], "scale1": [0.46, 0.12, 0.46],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.4, "stretch": 0.55, "turbulence": 0.16,
				"alpha_in": 0.12, "alpha_out": 0.3, "ease": S.EASE_IN_QUAD,
			}),
			# Torn basalt rocks spiraling upward into the overhead gravity lens
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 97,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 3.8, 0.0],
				"scale0": [0.22, 0.24, 0.22], "scale1": [0.12, 0.14, 0.12],
				"c0": 1, "c1": 2, "hdr": 1.8, "style": S.SOLID_ROCK,
				"dark_core": 1.0, "emit_mode": S.EMIT_HELIX, "spread": 1.15,
				"speed": 2.2, "gravity": 1.6, "drag": 0.4, "swirl": 3.6,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Ground dust torn loose and swirling up from the capture zone
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.30, 0.30, 0.30], "scale1": [0.85, 0.85, 0.85],
				"color": "#2A363C", "c1": 0, "hdr": 0.4,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.25, "speed": 1.4, "gravity": 1.4, "drag": 1.2,
				"swirl": 3.2, "turbulence": 0.4, "life_min": 0.45, "life_max": 0.95,
			}),
			# Rising teal-white energy wisps spiraling up the beam axis
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 163,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 4.1, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_HELIX, "spread": 0.95, "speed": 3.4,
				"gravity": 2.2, "drag": 0.3, "swirl": 3.8, "stretch": 2.8,
				"life_min": 0.4, "life_max": 0.85,
			}),
			# Eerie teal abduction beam illumination
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 2.2, 0.0], "pos1": [0.0, 2.2, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.6, "light_range": 9.0,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
