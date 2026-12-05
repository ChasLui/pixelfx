extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/ghost",
	"category": "critters",
	"theme": "spirit-ash-phantom",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["spirit_ash"],
		"layers": [
			# Translucent floating phantom shroud column swaying gently
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.36, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.64, 1.0, 0.64], "scale1": [0.50, 1.0, 0.50],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.6, "style": S.BEAM_FLAME, "swirl": 1.4,
				"turbulence": 0.38, "ease": S.EASE_PULSE,
			}),
			# Luminous spectral cowl / crown dome bobbing serenely
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 1.84, 0.0], "pos1": [0.0, 1.96, 0.0],
				"scale0": [0.46, 0.50, 0.46], "scale1": [0.54, 0.58, 0.54],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.5, "turbulence": 0.42, "ease": S.EASE_PULSE,
			}),
			# Hollow obsidian-shadowed spectral torso beneath the translucent veil
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 37,
				"pos0": [0.0, 1.40, 0.0], "pos1": [0.0, 1.50, 0.0],
				"scale0": [0.26, 0.66, 0.26], "scale1": [0.24, 0.64, 0.24],
				"rot0": [0.0, -0.3, 0.0], "rot1": [0.0, 0.3, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.2, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_IN_OUT,
			}),
			# Wispy ectoplasm mist trailing off the ragged phantom hem
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 53,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.52, 0.52, 0.52], "scale1": [0.95, 0.95, 0.95],
				"c0": 1, "c1": 0, "alpha_in": 0.16, "alpha_out": 0.5,
				"hdr": 0.6, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.68, "speed": 1.05, "gravity": 0.45, "drag": 0.65,
				"swirl": 1.2, "turbulence": 0.65, "life_min": 0.45, "life_max": 0.94,
			}),
			# Rising curled glowing Spirit-Ash flakes peeling away into the air
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 71,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.62, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 2.8, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_HELIX,
				"spread": 0.74, "speed": 1.1, "gravity": 1.2, "drag": 0.55,
				"swirl": 1.85, "turbulence": 0.55, "life_min": 0.42, "life_max": 0.92,
			}),
			# Haunting spectral rune motes drifting around the apparition
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 79,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.78, "speed": 1.0, "gravity": 0.4, "drag": 0.6,
				"swirl": 2.0, "turbulence": 0.35, "life_min": 0.45, "life_max": 0.92,
			}),
			# Cold haunting floor glow hovering below the spirit
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.85, 1.0, 1.85], "scale1": [2.15, 1.0, 2.15],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.2, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Pale Spirit-Ash phantom light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.46, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.3, "light_range": 7.8, "turbulence": 0.18,
				"ease": S.EASE_PULSE,
			}),
		],
	}
