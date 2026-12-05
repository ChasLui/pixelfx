extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/petrified",
	"category": "status",
	"theme": "Gargoyle Basalt Stone-Crust Petrification",
	"duration": 3.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.92,
	"shake": 0.32,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#18171C", "#4E4B57", "#9C97A8", "#EAE6F0"],
		"layers": [
			# Phase 1: Spreading basalt fracture network locking feet to the stone
			S.decal({
				"t0": 0.0, "t1": 0.96, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.7, 1.0, 0.7], "scale1": [3.5, 1.0, 3.5],
				"c0": 2, "c1": 1, "hdr": 3.2, "style": S.DECAL_CRACKS,
				"alpha_in": 0.10, "alpha_out": 0.46, "ease": S.EASE_OUT_CUBIC,
			}),
			# Dark death-blight abyssal shadow creeping beneath the petrified form
			S.decal({
				"t0": 0.06, "t1": 0.92, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [2.8, 1.0, 2.8],
				"c0": 1, "c1": 0, "hdr": 2.4, "style": S.DECAL_ABYSS,
				"alpha_in": 0.12, "alpha_out": 0.50, "ease": S.EASE_OUT_QUAD,
			}),
			# Creeping gargoyle stone-crust carapace climbing ankles-to-crown
			S.shell({
				"t0": 0.04, "t1": 0.88, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 1.06, 0.0],
				"scale0": [0.64, 0.38, 0.64], "scale1": [0.84, 1.32, 0.84],
				"c0": 2, "c1": 1, "hdr": 2.8, "style": 1, "turbulence": 0.52,
				"alpha_in": 0.18, "alpha_out": 0.36, "ease": S.EASE_OUT_CUBIC,
			}),
			# Crawling basilisk petrification ash-blight smoke coiling upward
			S.stream({
				"t0": 0.02, "t1": 0.88, "count": 26, "seed_off": 43,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [1.18, 1.18, 1.18],
				"color": "#2E2C36", "alpha_in": 0.14, "alpha_out": 0.56,
				"hdr": 0.48, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.72, "speed": 1.1, "gravity": 0.72, "drag": 1.3,
				"swirl": 1.2, "turbulence": 0.48, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Phase 2 Hero Calcification Lock: Pale stone fissure veins racing up body
			S.bolts({
				"t0": 0.42, "t1": 0.72, "count": 9, "seed_off": 59,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.05, 0.0],
				"scale0": [0.055, 1.0, 0.055], "scale1": [0.025, 1.0, 0.025],
				"c0": 3, "c1": 2, "hdr": 4.8, "spread": 0.42, "speed": 16.0,
				"turbulence": 0.72, "alpha_in": 0.06, "alpha_out": 0.52,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Hardening calcification flash dome & anamorphic stone glint
			S.shell({
				"t0": 0.45, "t1": 0.70, "count": 1, "seed_off": 71,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.65, 1.05, 0.65], "scale1": [1.85, 1.95, 1.85],
				"c0": 3, "c1": 2, "hdr": 4.6, "turbulence": 0.45,
				"alpha_in": 0.05, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.45, "t1": 0.70, "count": 4, "seed_off": 83,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [2.0, 0.44, 1.0], "scale1": [2.8, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.14,
				"stretch": 1.0, "alpha_in": 0.05, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Jagged basalt crust chunks erupting and crumbling off the hardened form
			S.solid({
				"t0": 0.44, "t1": 0.98, "count": 18, "seed_off": 101,
				"pos0": [0.0, 1.02, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.22, 0.28, 0.18], "scale1": [0.11, 0.14, 0.09],
				"c0": 2, "c1": 1, "hdr": 2.4, "style": S.SOLID_ROCK,
				"dark_core": 0.75, "emit_mode": S.EMIT_CYLINDER, "spread": 0.58,
				"speed": 3.8, "gravity": -10.5, "drag": 0.65,
				"life_min": 0.6, "life_max": 1.0,
			}),
			# Falling stone-ash chips & flint sparks snapping off fissures
			S.burst({
				"t0": 0.46, "t1": 0.96, "count": 28, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 0.55, 0.0],
				"scale0": [0.19, 0.19, 0.19], "scale1": [0.07, 0.07, 0.07],
				"c0": 3, "c1": 1, "hdr": 1.8, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.62, "speed": 3.4,
				"gravity": -4.6, "drag": 1.4, "turbulence": 0.45, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Cold pale ash petrification light
			S.light({
				"t0": 0.10, "t1": 0.90, "seed_off": 197,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "light_range": 8.6,
				"alpha_in": 0.25, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
