extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/shatter-death",
	"category": "spawn",
	"theme": "frostbite_crystal_shatter",
	"duration": 3.1,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.44,
	"shake": 0.40,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Phase 1: Rime frost star spreads swiftly across the stone beneath feet
			S.decal({
				"t0": 0.0, "t1": 0.96, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [3.5, 1.0, 3.5],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.35, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.2, "style": S.DECAL_FROST,
				"alpha_in": 0.14, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Frozen crystalline ice shell sealing the body before shattering
			S.shell({
				"t0": 0.04, "t1": 0.44, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.02, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.58, 0.4, 0.58], "scale1": [0.76, 1.24, 0.76],
				"c0": 2, "c1": 3, "hdr": 3.6, "turbulence": 0.38,
				"alpha_in": 0.2, "alpha_out": 0.08, "ease": S.EASE_OUT_QUAD,
			}),
			# Sharp cold glint sweeping across the frozen chest just before shatter
			S.burst({
				"t0": 0.28, "t1": 0.46, "count": 4, "seed_off": 47,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.78, 0.78, 0.78], "scale1": [0.1, 0.1, 0.1],
				"c0": 3, "c1": 2, "hdr": 6.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.18, "speed": 0.5,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Phase 2: Violent dark-rimmed shatter core flash
			S.shell({
				"t0": 0.42, "t1": 0.62, "count": 1, "seed_off": 71,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [2.2, 2.0, 2.2],
				"c0": 3, "c1": 2, "hdr": 6.4, "turbulence": 0.5,
				"alpha_in": 0.05, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Exploding faceted 3D ice crystals & dark-obsidian core shards tumbling out
			S.solid({
				"t0": 0.42, "t1": 0.98, "count": 22, "seed_off": 97,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.20, 0.34, 0.16], "scale1": [0.09, 0.16, 0.08],
				"c0": 2, "c1": 3, "hdr": 3.4, "style": S.SOLID_CRYSTAL,
				"dark_core": 0.6, "emit_mode": S.EMIT_SPHERE, "spread": 0.52,
				"speed": 5.4, "gravity": -9.5, "drag": 0.75,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Burst of glittering crystalline frost stars spraying outward
			S.burst({
				"t0": 0.42, "t1": 0.94, "count": 36, "seed_off": 131,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.3, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.2, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.55, "speed": 6.2,
				"gravity": -4.2, "drag": 1.8, "life_min": 0.4, "life_max": 0.95,
			}),
			# Freezing cold vapour cloud billowing out and sinking toward floor
			S.burst({
				"t0": 0.43, "t1": 1.0, "count": 20, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 0.7, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [1.28, 1.28, 1.28],
				"color": "#7AB4D8", "c1": 0, "hdr": 0.45,
				"style": S.PARTICLE_FROST, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.5, "speed": 2.6, "gravity": -0.65, "drag": 2.4,
				"turbulence": 0.4, "life_min": 0.55, "life_max": 1.0,
			}),
			# Piercing glacial shatter light flash
			S.light({
				"t0": 0.40, "t1": 0.88, "seed_off": 197,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.0, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.2, "light_range": 9.8,
				"alpha_in": 0.05, "alpha_out": 0.68, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
