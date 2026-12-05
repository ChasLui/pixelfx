extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/egg-hatch",
	"category": "spawn",
	"theme": "Ancient Dragon Relic Egg Hatch",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.62,
	"shake": 0.36,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Phase 1: Trembling obsidian-gold dragon egg warming from within
			S.solid({
				"t0": 0.0, "t1": 0.54, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.62, 0.0], "pos1": [0.0, 0.68, 0.0],
				"scale0": [0.56, 0.78, 0.56], "scale1": [0.64, 0.86, 0.64],
				"rot0": [0.0, 0.0, -0.06], "rot1": [0.0, 0.4, 0.08],
				"c0": 1, "c1": 2, "hdr": 2.4, "style": S.SOLID_DARK_CORE,
				"dark_core": 0.9, "alpha_in": 0.08, "alpha_out": 0.06, "ease": S.EASE_PULSE,
			}),
			# Internal radiant pressure swelling through egg hairline seams
			S.shell({
				"t0": 0.14, "t1": 0.55, "count": 1, "seed_off": 23,
				"pos0": [0.0, 0.64, 0.0], "pos1": [0.0, 0.66, 0.0],
				"scale0": [0.52, 0.72, 0.52], "scale1": [0.76, 0.98, 0.76],
				"c0": 2, "c1": 3, "hdr": 4.4, "turbulence": 0.48,
				"alpha_in": 0.2, "alpha_out": 0.08, "ease": S.EASE_IN_QUAD,
			}),
			# Glowing fissure cracks spidering across the shell before rupture
			S.bolts({
				"t0": 0.24, "t1": 0.56, "count": 8, "seed_off": 37,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.04, 1.0, 0.04], "scale1": [0.075, 1.0, 0.075],
				"c0": 3, "c1": 2, "hdr": 5.8, "spread": 0.42, "speed": 18.0,
				"turbulence": 0.68, "alpha_in": 0.12, "alpha_out": 0.1, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2 Hero Hatch: Blinding golden birthlight shock dome
			S.shell({
				"t0": 0.51, "t1": 0.76, "count": 1, "seed_off": 53,
				"pos0": [0.0, 0.68, 0.0], "pos1": [0.0, 0.78, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [2.55, 2.35, 2.55],
				"c0": 3, "c1": 2, "hdr": 6.4, "turbulence": 0.42,
				"alpha_in": 0.04, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			# Anamorphic hero hatch flare star
			S.burst({
				"t0": 0.51, "t1": 0.78, "count": 4, "seed_off": 67,
				"pos0": [0.0, 0.75, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [2.4, 0.55, 1.0], "scale1": [3.4, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.15,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Ascending golden Erdtree blessing pillar erupting from broken shell
			S.beam({
				"t0": 0.52, "t1": 0.90, "count": 1, "seed_off": 83,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 4.6, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.8, 0.0],
				"scale0": [0.75, 1.0, 0.75], "scale1": [0.22, 1.0, 0.22],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.BEAM_PILLAR,
				"speed": 4.2, "swirl": 2.0, "turbulence": 0.22,
				"alpha_in": 0.06, "alpha_out": 0.58, "ease": S.EASE_OUT_CUBIC,
			}),
			# Exploding cracked dragon-egg shell shards tumbling outward
			S.solid({
				"t0": 0.52, "t1": 0.98, "count": 16, "seed_off": 101,
				"pos0": [0.0, 0.68, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.22, 0.26, 0.08], "scale1": [0.14, 0.16, 0.06],
				"c0": 1, "c1": 2, "hdr": 2.6, "style": S.SOLID_SHARD,
				"dark_core": 0.65, "emit_mode": S.EMIT_SPHERE, "spread": 0.35,
				"speed": 5.8, "gravity": -10.5, "drag": 0.55,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Radial burst of warm golden hatching sparks
			S.burst({
				"t0": 0.52, "t1": 0.94, "count": 32, "seed_off": 131,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.45, "speed": 6.4,
				"gravity": -3.2, "drag": 1.7, "stretch": 3.0,
				"life_min": 0.38, "life_max": 0.9,
			}),
			# Billowing warm calcified shell dust cloud
			S.burst({
				"t0": 0.53, "t1": 1.0, "count": 20, "seed_off": 157,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [1.26, 1.26, 1.26],
				"color": "#382C20", "alpha_in": 0.08, "alpha_out": 0.60,
				"hdr": 0.50, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.52, "speed": 2.8, "gravity": 0.95, "drag": 2.0,
				"turbulence": 0.42, "stretch": 1.0,
				"life_min": 0.52, "life_max": 1.0,
			}),
			# Cracked floor rune nest beneath the hatched egg
			S.decal({
				"t0": 0.52, "t1": 0.98, "count": 1, "seed_off": 173,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.9, 1.0, 0.9], "scale1": [3.6, 1.0, 3.6],
				"c0": 2, "c1": 1, "hdr": 3.8, "style": S.DECAL_CRACKS,
				"alpha_in": 0.05, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Radiant golden hatch light
			S.light({
				"t0": 0.25, "t1": 0.92, "seed_off": 197,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "light_range": 11.0,
				"alpha_in": 0.25, "alpha_out": 0.58, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
