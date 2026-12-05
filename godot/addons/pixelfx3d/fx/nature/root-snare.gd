extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/root-snare",
	"category": "nature",
	"theme": "Briar Deathroot Entangling Snare",
	"duration": 2.7,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.55,
	"shake": 0.24,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			# Phase 1: crimson-cracked floor seam beneath target
			S.decal({
				"t0": 0.0, "t1": 0.9,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [2.8, 1.0, 2.8],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 3.4, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 2: ring of obsidian-crimson Briars of Sin stakes bursting up & canting inward
			S.solid({
				"t0": 0.08, "t1": 0.82, "count": 9, "seed_off": 29,
				"pos0": [0.0, -0.2, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.12, 0.2, 0.12], "scale1": [0.22, 1.48, 0.22],
				"rot0": [-0.15, 0.0, 0.0], "rot1": [-0.36, 0.0, 0.0],
				"c0": 1, "c1": 2, "dark_core": 1.0, "alpha_in": 0.08, "alpha_out": 0.14,
				"hdr": 3.4, "style": S.SOLID_BLADE,
				"emit_mode": S.EMIT_RING, "spread": 0.82, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Spiralling dark-core crimson briars cinching tight around the character
			S.ribbon({
				"t0": 0.12, "t1": 0.82, "count": 3, "seed_off": 59,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [1.18, 0.26, 1.18], "scale1": [0.68, 0.30, 0.68],
				"rot0": [0.16, 0.0, 0.12], "rot1": [0.16, 4.8, 0.12],
				"c0": 2, "c1": 3, "dark_core": 1.0, "alpha_in": 0.08, "alpha_out": 0.18,
				"hdr": 3.8, "arc_span": 0.95, "stretch": 0.5,
				"turbulence": 0.28, "ease": S.EASE_OUT_CUBIC,
			}),
			# Snap-lock crimson bloodflame flash when the briars cinch tight
			S.shell({
				"t0": 0.18, "t1": 0.34,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [1.1, 0.85, 1.1], "scale1": [0.62, 1.05, 0.62],
				"c0": 3, "c1": 2,
				"alpha_in": 0.06, "alpha_out": 0.65,
				"hdr": 4.4, "turbulence": 0.28, "ease": S.EASE_OUT_CUBIC,
			}),
			# Arterial crimson briar spray when the thorns bite in
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.16, "t1": 0.74, "count": 22, "seed_off": 79,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.07, 0.07, 0.07],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 1.8, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_RING, "spread": 0.75, "speed": 3.6,
				"gravity": -9.5, "drag": 1.0, "life_min": 0.4, "life_max": 0.9,
			}),
			# Phase 3: crumbling bark chips & splintered roots breaking apart
			S.solid({
				"t0": 0.76, "t1": 1.0, "count": 16, "seed_off": 97,
				"pos0": [0.0, 0.68, 0.0], "pos1": [0.0, 0.3, 0.0],
				"scale0": [0.14, 0.26, 0.14], "scale1": [0.05, 0.1, 0.05],
				"rot0": [0.0, 0.0, 0.0], "rot1": [4.5, 3.8, 4.9],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.38,
				"hdr": 1.0, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_RING, "spread": 0.65, "speed": 3.4,
				"gravity": -11.0, "drag": 1.2, "life_min": 0.5, "life_max": 1.0,
			}),
			# Soil dust & decaying dry leaf flecks puffing from the ground breach
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.08, "t1": 0.94, "count": 24, "seed_off": 131,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 0.75, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [1.25, 1.25, 1.25],
				"c0": 1, "c1": 0, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 0.75, "speed": 2.2,
				"gravity": -0.35, "drag": 1.8, "turbulence": 0.45,
				"life_min": 0.45, "life_max": 1.0,
			}),
			# Crimson briar binding light pulsing on snap
			S.light({
				"t0": 0.08, "t1": 0.78,
				"pos0": [0.0, 0.75, 0.0], "pos1": [0.0, 0.75, 0.0],
				"c0": 2, "c1": 1,
				"alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 3.8, "turbulence": 0.22, "light_range": 6.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
