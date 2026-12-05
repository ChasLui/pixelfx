extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/shatter-death",
	"category": "spawn",
	"theme": "Rune Shatter & Frostbite Disintegration",
	"duration": 3.1,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.44,
	"shake": 0.44,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Phase 1: Rime frost star spreading swiftly beneath the doomed silhouette
			S.decal({
				"t0": 0.0, "t1": 0.96, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.65, 1.0, 0.65], "scale1": [3.9, 1.0, 3.9],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.45, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.6, "style": S.DECAL_FROST,
				"alpha_in": 0.12, "alpha_out": 0.52, "ease": S.EASE_OUT_CUBIC,
			}),
			# Secondary floor impact fractures cracking on detonation
			S.decal({
				"t0": 0.42, "t1": 0.96, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.85, 1.0, 0.85], "scale1": [3.8, 1.0, 3.8],
				"c0": 3, "c1": 1, "hdr": 3.8, "style": S.DECAL_CRACKS,
				"alpha_in": 0.05, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Crystallizing glacial shell encasing the body prior to rupture
			S.shell({
				"t0": 0.04, "t1": 0.45, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.02, 0.0], "pos1": [0.0, 1.06, 0.0],
				"scale0": [0.58, 0.42, 0.58], "scale1": [0.80, 1.28, 0.80],
				"c0": 2, "c1": 3, "hdr": 3.8, "style": 1, "turbulence": 0.38,
				"alpha_in": 0.18, "alpha_out": 0.06, "ease": S.EASE_OUT_QUAD,
			}),
			# Stress-fracture frost-lightning racing up the frozen torso
			S.bolts({
				"t0": 0.24, "t1": 0.46, "count": 8, "seed_off": 43,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.04, 1.0, 0.04], "scale1": [0.07, 1.0, 0.07],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.36, "speed": 20.0,
				"turbulence": 0.65, "alpha_in": 0.12, "alpha_out": 0.1, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2 Hero Shatter: Translucent refractive shockwave shell + anamorphic core flash
			S.shell({
				"t0": 0.42, "t1": 0.66, "count": 1, "seed_off": 59,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [2.35, 2.15, 2.35],
				"c0": 3, "c1": 2, "hdr": 3.2, "turbulence": 0.48,
				"alpha_in": 0.04, "alpha_out": 0.64, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.42, "t1": 0.68, "count": 4, "seed_off": 71,
				"pos0": [0.0, 1.12, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [2.5, 0.56, 1.0], "scale1": [3.6, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.10, "speed": 0.18,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Exploding faceted 3D glacial crystals & dark-obsidian shards tumbling out
			S.solid({
				"t0": 0.40, "t1": 0.98, "count": 26, "seed_off": 97,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.24, 0.44, 0.18], "scale1": [0.10, 0.20, 0.09],
				"c0": 2, "c1": 3, "hdr": 4.4, "style": S.SOLID_CRYSTAL,
				"dark_core": 0.72, "emit_mode": S.EMIT_SPHERE, "spread": 0.68,
				"speed": 7.2, "gravity": -9.6, "drag": 0.65,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Glittering crystalline frost-star spray bursting radially
			S.burst({
				"t0": 0.42, "t1": 0.92, "count": 32, "seed_off": 131,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.32, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.4, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.55, "speed": 6.4,
				"gravity": -4.0, "drag": 1.8, "stretch": 1.0,
				"life_min": 0.4, "life_max": 0.94,
			}),
			# Rising pale souls & shattered rune remnants drifting skyward from the corpse
			S.stream({
				"t0": 0.46, "t1": 1.0, "count": 20, "seed_off": 151,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 3.6, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.85, "speed": 1.5,
				"gravity": 1.6, "drag": 0.7, "swirl": 2.0, "turbulence": 0.35,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.95,
			}),
			# Freezing rime vapour cloud billowing out and sinking to the arena floor
			S.burst({
				"t0": 0.43, "t1": 1.0, "count": 22, "seed_off": 173,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 0.65, 0.0],
				"scale0": [0.40, 0.40, 0.40], "scale1": [1.38, 1.38, 1.38],
				"color": "#588CB0", "alpha_in": 0.08, "alpha_out": 0.60,
				"hdr": 0.48, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.55, "speed": 2.8, "gravity": -0.55, "drag": 2.3,
				"turbulence": 0.42, "stretch": 1.0,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Piercing glacial shatter flash light
			S.light({
				"t0": 0.40, "t1": 0.90, "seed_off": 197,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 1.0, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "light_range": 11.5,
				"alpha_in": 0.04, "alpha_out": 0.66, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
